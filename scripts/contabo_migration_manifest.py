#!/usr/bin/env python3
"""Create and verify an offline manifest for the tracked Supabase bundle.

This tool deliberately covers only tracked migration SQL, Edge Function files, and
``supabase/config.toml``.  It does not export, restore, or inspect a database.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import stat
import subprocess
import sys
from typing import Any, Sequence


MANIFEST_FORMAT = "daily-checklists-contabo-supabase-manifest/v1"
CONFIG_PATH = "supabase/config.toml"
FUNCTIONS_PREFIX = "supabase/functions/"
MIGRATIONS_PREFIX = "supabase/migrations/"
MAX_MANIFEST_BYTES = 4 * 1024 * 1024
SHA256_RE = re.compile(r"^[0-9a-f]{64}$")
MIGRATION_RE = re.compile(
    r"^(?P<version>(?:[0-9]{3}|[0-9]{14}))_[A-Za-z0-9][A-Za-z0-9._-]*\.sql$"
)
FUNCTION_NAME_RE = re.compile(r"^[a-z0-9][a-z0-9_-]*$")

# These entries describe transfer responsibility; they do not claim that a live
# service is compatible with or equal to the tracked bundle.
REQUIRED_SERVICE_INVENTORY = (
    {
        "component": "auth_provider_config",
        "bundle_verification": "not_covered",
        "transfer": "separate_required",
    },
    {
        "component": "edge_functions",
        "bundle_verification": "tracked_files_sha256",
        "transfer": "separate_required",
    },
    {
        "component": "postgres_data_sql_export",
        "bundle_verification": "not_covered",
        "transfer": "separate_required",
    },
    {
        "component": "postgres_roles_sql_export",
        "bundle_verification": "not_covered",
        "transfer": "separate_required",
    },
    {
        "component": "postgres_schema_sql_export",
        "bundle_verification": "not_covered",
        "transfer": "separate_required",
    },
    {
        "component": "storage_objects",
        "bundle_verification": "not_covered",
        "transfer": "separate_required",
    },
    {
        "component": "supabase_config_metadata",
        "bundle_verification": "tracked_file_sha256",
        "transfer": "bundle_metadata_only",
    },
    {
        "component": "supabase_migration_sql",
        "bundle_verification": "filename_version_sha256",
        "transfer": "tracked_bundle",
    },
)


class ManifestError(ValueError):
    """A safe, user-facing manifest validation error."""


def _require_exact_keys(value: Any, keys: set[str], label: str) -> dict[str, Any]:
    if not isinstance(value, dict) or set(value) != keys:
        raise ManifestError(f"{label} has missing or unexpected fields")
    return value


def _safe_relative_path(value: Any) -> str:
    if not isinstance(value, str) or not value or "\\" in value:
        raise ManifestError("manifest contains an unsafe relative path")
    if any(ord(character) < 32 or ord(character) == 127 for character in value):
        raise ManifestError("manifest contains an unsafe relative path")
    relative = PurePosixPath(value)
    if (
        relative.is_absolute()
        or not relative.parts
        or any(part in {"", ".", ".."} for part in relative.parts)
        or relative.as_posix() != value
        or relative.parts[0].endswith(":")
    ):
        raise ManifestError("manifest contains an unsafe relative path")
    return value


def _normalise_root(project_root: os.PathLike[str] | str) -> Path:
    root = Path(os.path.abspath(os.fspath(project_root)))
    try:
        mode = root.lstat().st_mode
    except FileNotFoundError as error:
        raise ManifestError("selected project root is absent") from error
    if stat.S_ISLNK(mode):
        raise ManifestError("selected project root must not be a symlink")
    if not stat.S_ISDIR(mode):
        raise ManifestError("selected project root is not a directory")
    return root


def _checked_file(root: Path, relative_value: str) -> Path:
    relative = _safe_relative_path(relative_value)
    current = root
    parts = PurePosixPath(relative).parts
    for index, part in enumerate(parts):
        current = current / part
        try:
            mode = current.lstat().st_mode
        except FileNotFoundError as error:
            raise ManifestError(f"required bundle file is absent: {relative}") from error
        if stat.S_ISLNK(mode):
            raise ManifestError(f"symlink is not permitted in bundle path: {relative}")
        if index < len(parts) - 1 and not stat.S_ISDIR(mode):
            raise ManifestError(f"bundle path parent is not a directory: {relative}")
    if not stat.S_ISREG(mode):
        raise ManifestError(f"bundle path is not a regular file: {relative}")
    return current


def _is_sensitive_function_path(relative: str) -> bool:
    for part in PurePosixPath(relative).parts:
        lowered = part.lower()
        if lowered == ".env" or lowered.startswith(".env."):
            return True
        if lowered in {
            "credentials.json",
            "service-account.json",
            "service_account.json",
        }:
            return True
        if PurePosixPath(lowered).suffix in {".key", ".p12", ".pem", ".pfx"}:
            return True
    return False


def _sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def _git_environment() -> dict[str, str]:
    return {
        "GIT_CONFIG_GLOBAL": os.devnull,
        "GIT_CONFIG_NOSYSTEM": "1",
        "GIT_OPTIONAL_LOCKS": "0",
        "LANG": "C",
        "LC_ALL": "C",
        "PATH": os.defpath,
    }


def _run_git(root: Path, arguments: Sequence[str]) -> bytes:
    try:
        result = subprocess.run(
            ["git", "-C", os.fspath(root), *arguments],
            check=False,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            env=_git_environment(),
        )
    except FileNotFoundError as error:
        raise ManifestError("Git is required to enumerate tracked source files") from error
    if result.returncode != 0:
        raise ManifestError("Git could not enumerate the selected project")
    return result.stdout


def _tracked_supabase_paths(root: Path) -> list[str]:
    top_level_bytes = _run_git(root, ("rev-parse", "--show-toplevel"))
    try:
        top_level = Path(os.path.abspath(top_level_bytes.decode("utf-8").strip()))
    except UnicodeDecodeError as error:
        raise ManifestError("Git project root is not valid UTF-8") from error
    try:
        same_root = os.path.samefile(root, top_level)
    except OSError as error:
        raise ManifestError("Git project root could not be validated") from error
    if not same_root:
        raise ManifestError("selected project root must be the Git worktree root")

    output = _run_git(
        root,
        (
            "ls-files",
            "-z",
            "--",
            CONFIG_PATH,
            "supabase/functions",
            "supabase/migrations",
        ),
    )
    try:
        paths = [item.decode("utf-8") for item in output.split(b"\0") if item]
    except UnicodeDecodeError as error:
        raise ManifestError("tracked Supabase path is not valid UTF-8") from error
    if len(paths) != len(set(paths)):
        raise ManifestError("Git returned duplicate tracked paths")
    return sorted(paths)


def _migration_identity(filename: str) -> tuple[str, str]:
    if not isinstance(filename, str):
        raise ManifestError("migration filename is invalid")
    match = MIGRATION_RE.fullmatch(filename)
    if match is None:
        raise ManifestError(
            "migration filenames must use a 3-digit legacy or 14-digit timestamp version"
        )
    return filename, match.group("version")


def _inventory() -> list[dict[str, str]]:
    return [dict(item) for item in REQUIRED_SERVICE_INVENTORY]


def build_manifest(project_root: os.PathLike[str] | str) -> dict[str, Any]:
    """Build a manifest from only the selected Git worktree's tracked scopes."""

    root = _normalise_root(project_root)
    tracked_paths = _tracked_supabase_paths(root)
    config_paths: list[str] = []
    migration_paths: list[str] = []
    function_paths: dict[str, list[str]] = {}

    for relative in tracked_paths:
        _safe_relative_path(relative)
        if relative == CONFIG_PATH:
            config_paths.append(relative)
            continue
        if relative.startswith(MIGRATIONS_PREFIX):
            suffix = relative[len(MIGRATIONS_PREFIX) :]
            if "/" in suffix or not suffix.endswith(".sql"):
                raise ManifestError("unsupported tracked path in migrations scope")
            _migration_identity(suffix)
            migration_paths.append(relative)
            continue
        if relative.startswith(FUNCTIONS_PREFIX):
            suffix = relative[len(FUNCTIONS_PREFIX) :]
            parts = PurePosixPath(suffix).parts
            if len(parts) < 2 or not FUNCTION_NAME_RE.fullmatch(parts[0]):
                raise ManifestError("tracked Edge Function path has an unsupported layout")
            if _is_sensitive_function_path(relative):
                raise ManifestError("sensitive tracked Edge Function file is not permitted")
            function_paths.setdefault(parts[0], []).append(relative)
            continue
        raise ManifestError("Git returned a path outside the permitted Supabase scopes")

    if config_paths != [CONFIG_PATH]:
        raise ManifestError("tracked supabase/config.toml is required")
    if not migration_paths:
        raise ManifestError("at least one tracked Supabase migration SQL file is required")
    if not function_paths:
        raise ManifestError("at least one tracked Supabase Edge Function is required")

    versions: set[str] = set()
    migrations: list[dict[str, str]] = []
    for relative in sorted(migration_paths):
        filename, version = _migration_identity(PurePosixPath(relative).name)
        if version in versions:
            raise ManifestError(f"duplicate migration version: {version}")
        versions.add(version)
        migrations.append(
            {
                "filename": filename,
                "path": relative,
                "sha256": _sha256(_checked_file(root, relative)),
                "version": version,
            }
        )

    functions: list[dict[str, Any]] = []
    for name in sorted(function_paths):
        paths = sorted(function_paths[name])
        required_entrypoint = f"{FUNCTIONS_PREFIX}{name}/index.ts"
        if required_entrypoint not in paths:
            raise ManifestError(f"tracked Edge Function is missing index.ts: {name}")
        functions.append(
            {
                "name": name,
                "files": [
                    {
                        "path": relative,
                        "sha256": _sha256(_checked_file(root, relative)),
                    }
                    for relative in paths
                ],
            }
        )

    manifest: dict[str, Any] = {
        "config": {
            "path": CONFIG_PATH,
            "sha256": _sha256(_checked_file(root, CONFIG_PATH)),
        },
        "format": MANIFEST_FORMAT,
        "functions": functions,
        "migrations": migrations,
        "required_service_inventory": _inventory(),
    }
    validate_manifest(manifest)
    return manifest


def validate_manifest(value: Any) -> dict[str, Any]:
    """Validate the exact, canonical manifest schema without reading bundle files."""

    manifest = _require_exact_keys(
        value,
        {"config", "format", "functions", "migrations", "required_service_inventory"},
        "manifest",
    )
    if manifest["format"] != MANIFEST_FORMAT:
        raise ManifestError("manifest format is unsupported")

    config = _require_exact_keys(manifest["config"], {"path", "sha256"}, "config")
    if _safe_relative_path(config["path"]) != CONFIG_PATH:
        raise ManifestError("manifest config path is not permitted")
    if not isinstance(config["sha256"], str) or not SHA256_RE.fullmatch(
        config["sha256"]
    ):
        raise ManifestError("manifest config SHA256 is invalid")

    migrations = manifest["migrations"]
    if not isinstance(migrations, list) or not migrations:
        raise ManifestError("manifest must contain at least one migration")
    migration_names: list[str] = []
    migration_versions: set[str] = set()
    all_paths = {CONFIG_PATH}
    for item in migrations:
        migration = _require_exact_keys(
            item, {"filename", "path", "sha256", "version"}, "migration"
        )
        filename, version = _migration_identity(migration["filename"])
        path = _safe_relative_path(migration["path"])
        if path != f"{MIGRATIONS_PREFIX}{filename}":
            raise ManifestError("migration path and filename do not match")
        if not isinstance(migration["version"], str) or migration["version"] != version:
            raise ManifestError("migration version and filename do not match")
        if version in migration_versions:
            raise ManifestError(f"duplicate migration version: {version}")
        if not isinstance(migration["sha256"], str) or not SHA256_RE.fullmatch(
            migration["sha256"]
        ):
            raise ManifestError("migration SHA256 is invalid")
        if path in all_paths:
            raise ManifestError("manifest contains a duplicate file path")
        all_paths.add(path)
        migration_versions.add(version)
        migration_names.append(filename)
    if migration_names != sorted(migration_names):
        raise ManifestError("migrations are not in canonical filename order")

    functions = manifest["functions"]
    if not isinstance(functions, list) or not functions:
        raise ManifestError("manifest must contain at least one Edge Function")
    function_names: list[str] = []
    for item in functions:
        function = _require_exact_keys(item, {"files", "name"}, "Edge Function")
        name = function["name"]
        if not isinstance(name, str) or not FUNCTION_NAME_RE.fullmatch(name):
            raise ManifestError("Edge Function name is invalid")
        files = function["files"]
        if not isinstance(files, list) or not files:
            raise ManifestError("Edge Function must contain tracked files")
        file_paths: list[str] = []
        for file_value in files:
            file_entry = _require_exact_keys(
                file_value, {"path", "sha256"}, "Edge Function file"
            )
            path = _safe_relative_path(file_entry["path"])
            if not path.startswith(f"{FUNCTIONS_PREFIX}{name}/"):
                raise ManifestError("Edge Function file path is outside its function")
            if _is_sensitive_function_path(path):
                raise ManifestError("sensitive Edge Function file is not permitted")
            if not isinstance(file_entry["sha256"], str) or not SHA256_RE.fullmatch(
                file_entry["sha256"]
            ):
                raise ManifestError("Edge Function file SHA256 is invalid")
            if path in all_paths:
                raise ManifestError("manifest contains a duplicate file path")
            all_paths.add(path)
            file_paths.append(path)
        if file_paths != sorted(file_paths):
            raise ManifestError("Edge Function files are not in canonical path order")
        if f"{FUNCTIONS_PREFIX}{name}/index.ts" not in file_paths:
            raise ManifestError(f"Edge Function is missing index.ts: {name}")
        function_names.append(name)
    if function_names != sorted(function_names) or len(function_names) != len(
        set(function_names)
    ):
        raise ManifestError("Edge Functions are duplicated or not in canonical order")

    if manifest["required_service_inventory"] != _inventory():
        raise ManifestError("required service inventory is missing or changed")
    return manifest


def _reject_duplicate_json_keys(pairs: list[tuple[str, Any]]) -> dict[str, Any]:
    result: dict[str, Any] = {}
    for key, value in pairs:
        if key in result:
            raise ManifestError("manifest JSON contains a duplicate object key")
        result[key] = value
    return result


def load_manifest(path_value: os.PathLike[str] | str) -> dict[str, Any]:
    path = Path(os.path.abspath(os.fspath(path_value)))
    try:
        metadata = path.lstat()
    except FileNotFoundError as error:
        raise ManifestError("expected source manifest is absent") from error
    if stat.S_ISLNK(metadata.st_mode):
        raise ManifestError("expected source manifest must not be a symlink")
    if not stat.S_ISREG(metadata.st_mode):
        raise ManifestError("expected source manifest is not a regular file")
    if metadata.st_size > MAX_MANIFEST_BYTES:
        raise ManifestError("expected source manifest is too large")
    try:
        raw = path.read_bytes().decode("utf-8")
    except UnicodeDecodeError as error:
        raise ManifestError("expected source manifest is not valid UTF-8") from error
    try:
        value = json.loads(raw, object_pairs_hook=_reject_duplicate_json_keys)
    except json.JSONDecodeError as error:
        raise ManifestError("expected source manifest is not valid JSON") from error
    return validate_manifest(value)


# Entries permitted directly under the destination ``supabase/`` directory.  The
# bundle contract covers only these; anything else (for example ``seed.sql``)
# could be executed by later tooling and is rejected rather than ignored.
DESTINATION_SUPABASE_ENTRIES = frozenset({"config.toml", "functions", "migrations"})


def _scan_no_follow(directory: Path) -> list[os.DirEntry[str]]:
    """List one directory level without following links or reading file contents."""

    try:
        with os.scandir(directory) as iterator:
            return sorted(iterator, key=lambda entry: entry.name)
    except OSError as error:
        raise ManifestError("destination bundle scope could not be enumerated") from error


def _require_real_directory(path: Path, label: str) -> None:
    try:
        mode = path.lstat().st_mode
    except FileNotFoundError as error:
        raise ManifestError(f"{label} is absent") from error
    if stat.S_ISLNK(mode):
        raise ManifestError(f"symlink is not permitted in {label}")
    if not stat.S_ISDIR(mode):
        raise ManifestError(f"{label} is not a directory")


def _verify_destination_supabase_scope(root: Path) -> None:
    _require_real_directory(root / "supabase", "destination supabase scope")
    for entry in _scan_no_follow(root / "supabase"):
        if entry.name not in DESTINATION_SUPABASE_ENTRIES:
            raise ManifestError("destination supabase scope contains an unexpected entry")


def _verify_destination_migrations(root: Path, expected_paths: set[str]) -> None:
    """Enumerate the actual migrations directory and require the exact expected set."""

    directory = root / "supabase" / "migrations"
    _require_real_directory(directory, "destination migrations scope")
    found: set[str] = set()
    versions: set[str] = set()
    for entry in _scan_no_follow(directory):
        if entry.is_symlink():
            raise ManifestError("symlink is not permitted in destination migrations scope")
        if not entry.is_file(follow_symlinks=False):
            raise ManifestError("destination migrations scope contains a non-file entry")
        match = MIGRATION_RE.fullmatch(entry.name)
        if match is None:
            raise ManifestError("destination migrations scope contains an unexpected file")
        version = match.group("version")
        if version in versions:
            # The version is validated to be digits only, so it is safe to report.
            raise ManifestError(f"duplicate migration version in destination: {version}")
        versions.add(version)
        found.add(f"{MIGRATIONS_PREFIX}{entry.name}")
    if found != expected_paths:
        unexpected = len(found - expected_paths)
        missing = len(expected_paths - found)
        raise ManifestError(
            "destination migration set does not match expected manifest "
            f"({unexpected} unexpected, {missing} missing)"
        )


def _verify_destination_functions(root: Path, expected_files: set[str]) -> None:
    """Recursively enumerate the actual functions tree and require the exact set."""

    functions_root = FUNCTIONS_PREFIX.rstrip("/")
    expected_dirs: set[str] = set()
    for relative in expected_files:
        parent = PurePosixPath(relative).parent
        while parent.as_posix() != functions_root and parent.parts:
            expected_dirs.add(parent.as_posix())
            parent = parent.parent

    directory = root / functions_root
    try:
        mode = directory.lstat().st_mode
    except FileNotFoundError as error:
        if not expected_files:
            return
        raise ManifestError("destination Edge Functions scope is absent") from error
    if stat.S_ISLNK(mode):
        raise ManifestError("symlink is not permitted in destination Edge Functions scope")
    if not stat.S_ISDIR(mode):
        raise ManifestError("destination Edge Functions scope is not a directory")

    found: set[str] = set()
    pending: list[tuple[Path, str]] = [(directory, functions_root)]
    while pending:
        current, relative_dir = pending.pop()
        for entry in _scan_no_follow(current):
            relative = f"{relative_dir}/{entry.name}"
            if entry.is_symlink():
                raise ManifestError(
                    "symlink is not permitted in destination Edge Functions scope"
                )
            if _is_sensitive_function_path(relative):
                raise ManifestError(
                    "destination Edge Functions scope contains a sensitive file name"
                )
            if entry.is_dir(follow_symlinks=False):
                if relative not in expected_dirs:
                    raise ManifestError(
                        "destination Edge Functions scope contains an unexpected directory"
                    )
                pending.append((Path(entry.path), relative))
            elif entry.is_file(follow_symlinks=False):
                if relative not in expected_files:
                    raise ManifestError(
                        "destination Edge Functions scope contains an unexpected file"
                    )
                found.add(relative)
            else:
                raise ManifestError(
                    "destination Edge Functions scope contains an unsupported entry"
                )
    if found != expected_files:
        raise ManifestError("destination Edge Function file set does not match expected manifest")


def verify_destination(
    expected_manifest: dict[str, Any], destination_root: os.PathLike[str] | str
) -> None:
    """Reject any source/destination mismatch in the copied bundle.

    Expected paths are hashed first; the destination's ``supabase/`` scope is then
    enumerated independently (without following links or reading unexpected
    files) and its migration and Edge Function file sets must equal the manifest.
    """

    expected = validate_manifest(expected_manifest)
    root = _normalise_root(destination_root)

    config = expected["config"]
    if _sha256(_checked_file(root, config["path"])) != config["sha256"]:
        raise ManifestError(f"destination file SHA256 mismatch: {config['path']}")

    for migration in expected["migrations"]:
        if _sha256(_checked_file(root, migration["path"])) != migration["sha256"]:
            raise ManifestError(
                f"destination file SHA256 mismatch: {migration['path']}"
            )

    for function in expected["functions"]:
        for file_entry in function["files"]:
            if _sha256(_checked_file(root, file_entry["path"])) != file_entry["sha256"]:
                raise ManifestError(
                    f"destination file SHA256 mismatch: {file_entry['path']}"
                )

    _verify_destination_supabase_scope(root)
    _verify_destination_migrations(
        root, {migration["path"] for migration in expected["migrations"]}
    )
    _verify_destination_functions(
        root,
        {
            file_entry["path"]
            for function in expected["functions"]
            for file_entry in function["files"]
        },
    )


def _parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)

    manifest_parser = commands.add_parser(
        "manifest", help="emit a deterministic manifest for a tracked source worktree"
    )
    manifest_parser.add_argument("--project-root", required=True, type=Path)

    verify_parser = commands.add_parser(
        "verify", help="verify a copied destination bundle against a source manifest"
    )
    verify_parser.add_argument("--expected-manifest", required=True, type=Path)
    verify_parser.add_argument("--destination-root", required=True, type=Path)
    return parser


def main(argv: Sequence[str] | None = None) -> int:
    arguments = _parser().parse_args(argv)
    try:
        if arguments.command == "manifest":
            manifest = build_manifest(arguments.project_root)
            sys.stdout.write(json.dumps(manifest, indent=2, sort_keys=True) + "\n")
            return 0
        expected = load_manifest(arguments.expected_manifest)
        verify_destination(expected, arguments.destination_root)
        sys.stdout.write("verified: destination bundle matches expected source manifest\n")
        return 0
    except (ManifestError, OSError) as error:
        sys.stderr.write(f"error: {error}\n")
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
