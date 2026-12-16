#!/usr/bin/env python3
"""Focused synthetic fixture tests for contabo_migration_manifest.py."""

from __future__ import annotations

import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest


SCRIPT = Path(__file__).resolve().parents[1] / "contabo_migration_manifest.py"
SECRET_MARKER = "fixture-secret-content-must-never-be-emitted"


def _sha256(content: str) -> str:
    return hashlib.sha256(content.encode("utf-8")).hexdigest()


def _clean_environment() -> dict[str, str]:
    return {
        "GIT_CONFIG_GLOBAL": os.devnull,
        "GIT_CONFIG_NOSYSTEM": "1",
        "LANG": "C",
        "LC_ALL": "C",
        "PATH": os.defpath,
        "PYTHONDONTWRITEBYTECODE": "1",
    }


class ContaboMigrationManifestTest(unittest.TestCase):
    def setUp(self) -> None:
        self.temporary_directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary_directory.cleanup)
        self.base = Path(self.temporary_directory.name)

    def _write(self, root: Path, relative: str, content: str) -> None:
        path = root / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(content, encoding="utf-8")

    def _git(self, root: Path, *arguments: str) -> None:
        subprocess.run(
            ["git", "-C", os.fspath(root), *arguments],
            check=True,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            env=_clean_environment(),
        )

    def _make_source(self, name: str = "source", include_config: bool = True) -> Path:
        root = self.base / name
        root.mkdir()
        self._write(
            root,
            "supabase/migrations/001_foundation.sql",
            f"select 1; -- {SECRET_MARKER}\n",
        )
        self._write(
            root,
            "supabase/migrations/20260102030405_add_widget.sql",
            "select 2;\n",
        )
        self._write(
            root,
            "supabase/functions/hello-world/index.ts",
            f"export default {{ marker: '{SECRET_MARKER}' }};\n",
        )
        if include_config:
            self._write(
                root,
                "supabase/config.toml",
                f"project_id = 'fixture' # {SECRET_MARKER}\n",
            )
        # This untracked file proves source discovery is index-scoped and that its
        # name and contents never enter the manifest.
        self._write(
            root,
            "supabase/functions/hello-world/.env",
            f"PRIVATE_VALUE={SECRET_MARKER}\n",
        )
        self._git(root, "init", "-q")
        tracked = [
            "supabase/functions/hello-world/index.ts",
            "supabase/migrations",
        ]
        if include_config:
            tracked.append("supabase/config.toml")
        self._git(root, "add", "--", *tracked)
        return root

    def _run(self, *arguments: str) -> subprocess.CompletedProcess[str]:
        return subprocess.run(
            [sys.executable, os.fspath(SCRIPT), *arguments],
            check=False,
            text=True,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            env=_clean_environment(),
        )

    def _manifest_result(self, source: Path) -> subprocess.CompletedProcess[str]:
        return self._run("manifest", "--project-root", os.fspath(source))

    def _write_manifest(self, name: str, value: dict[str, object]) -> Path:
        path = self.base / name
        path.write_text(json.dumps(value, indent=2, sort_keys=True) + "\n", encoding="utf-8")
        return path

    def _copy_bundle(self, source: Path, name: str = "destination") -> Path:
        destination = self.base / name
        shutil.copytree(source, destination, ignore=shutil.ignore_patterns(".git"))
        return destination

    def test_manifest_is_deterministic_exact_and_contains_no_content(self) -> None:
        source = self._make_source()
        first = self._manifest_result(source)
        second = self._manifest_result(source)
        self.assertEqual(first.returncode, 0, first.stderr)
        self.assertEqual(second.returncode, 0, second.stderr)
        self.assertEqual(first.stdout, second.stdout)

        expected = {
            "config": {
                "path": "supabase/config.toml",
                "sha256": _sha256(f"project_id = 'fixture' # {SECRET_MARKER}\n"),
            },
            "format": "daily-checklists-contabo-supabase-manifest/v1",
            "functions": [
                {
                    "files": [
                        {
                            "path": "supabase/functions/hello-world/index.ts",
                            "sha256": _sha256(
                                f"export default {{ marker: '{SECRET_MARKER}' }};\n"
                            ),
                        }
                    ],
                    "name": "hello-world",
                }
            ],
            "migrations": [
                {
                    "filename": "001_foundation.sql",
                    "path": "supabase/migrations/001_foundation.sql",
                    "sha256": _sha256(f"select 1; -- {SECRET_MARKER}\n"),
                    "version": "001",
                },
                {
                    "filename": "20260102030405_add_widget.sql",
                    "path": "supabase/migrations/20260102030405_add_widget.sql",
                    "sha256": _sha256("select 2;\n"),
                    "version": "20260102030405",
                },
            ],
            "required_service_inventory": [
                {
                    "bundle_verification": "not_covered",
                    "component": "auth_provider_config",
                    "transfer": "separate_required",
                },
                {
                    "bundle_verification": "tracked_files_sha256",
                    "component": "edge_functions",
                    "transfer": "separate_required",
                },
                {
                    "bundle_verification": "not_covered",
                    "component": "postgres_data_sql_export",
                    "transfer": "separate_required",
                },
                {
                    "bundle_verification": "not_covered",
                    "component": "postgres_roles_sql_export",
                    "transfer": "separate_required",
                },
                {
                    "bundle_verification": "not_covered",
                    "component": "postgres_schema_sql_export",
                    "transfer": "separate_required",
                },
                {
                    "bundle_verification": "not_covered",
                    "component": "storage_objects",
                    "transfer": "separate_required",
                },
                {
                    "bundle_verification": "tracked_file_sha256",
                    "component": "supabase_config_metadata",
                    "transfer": "bundle_metadata_only",
                },
                {
                    "bundle_verification": "filename_version_sha256",
                    "component": "supabase_migration_sql",
                    "transfer": "tracked_bundle",
                },
            ],
        }
        self.assertEqual(
            first.stdout, json.dumps(expected, indent=2, sort_keys=True) + "\n"
        )
        self.assertNotIn(SECRET_MARKER, first.stdout + first.stderr)
        self.assertNotIn(".env", first.stdout + first.stderr)
        self.assertNotIn("select 1", first.stdout + first.stderr)

    def test_duplicate_version_is_rejected(self) -> None:
        source = self._make_source()
        self._write(source, "supabase/migrations/001_duplicate.sql", "select 3;\n")
        self._git(source, "add", "--", "supabase/migrations/001_duplicate.sql")
        result = self._manifest_result(source)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("duplicate migration version", result.stderr)

    def test_missing_required_component_and_destination_file_are_rejected(self) -> None:
        missing_config = self._make_source("missing-config", include_config=False)
        source_result = self._manifest_result(missing_config)
        self.assertNotEqual(source_result.returncode, 0)
        self.assertIn("tracked supabase/config.toml is required", source_result.stderr)

        source = self._make_source("complete-source")
        manifest_result = self._manifest_result(source)
        self.assertEqual(manifest_result.returncode, 0, manifest_result.stderr)
        expected_path = self._write_manifest("expected.json", json.loads(manifest_result.stdout))
        destination = self.base / "incomplete-destination"
        shutil.copytree(
            source,
            destination,
            ignore=lambda directory, names: {
                name
                for name in names
                if name == ".git"
                or (
                    Path(directory).name == "migrations"
                    and name == "20260102030405_add_widget.sql"
                )
            },
        )
        verify_result = self._run(
            "verify",
            "--expected-manifest",
            os.fspath(expected_path),
            "--destination-root",
            os.fspath(destination),
        )
        self.assertNotEqual(verify_result.returncode, 0)
        self.assertIn("required bundle file is absent", verify_result.stderr)

    def test_changed_destination_file_is_rejected(self) -> None:
        source = self._make_source()
        manifest_result = self._manifest_result(source)
        self.assertEqual(manifest_result.returncode, 0, manifest_result.stderr)
        expected_path = self._write_manifest("expected.json", json.loads(manifest_result.stdout))
        destination = self._copy_bundle(source)
        self._write(
            destination,
            "supabase/migrations/001_foundation.sql",
            "select 999;\n",
        )
        result = self._run(
            "verify",
            "--expected-manifest",
            os.fspath(expected_path),
            "--destination-root",
            os.fspath(destination),
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("destination file SHA256 mismatch", result.stderr)
        self.assertNotIn("select 999", result.stdout + result.stderr)

    def test_traversal_and_symlink_are_rejected(self) -> None:
        source = self._make_source()
        manifest_result = self._manifest_result(source)
        self.assertEqual(manifest_result.returncode, 0, manifest_result.stderr)
        manifest = json.loads(manifest_result.stdout)
        destination = self._copy_bundle(source)

        traversal_manifest = json.loads(json.dumps(manifest))
        traversal_manifest["migrations"][0]["path"] = "../escape.sql"
        traversal_path = self._write_manifest("traversal.json", traversal_manifest)
        traversal_result = self._run(
            "verify",
            "--expected-manifest",
            os.fspath(traversal_path),
            "--destination-root",
            os.fspath(destination),
        )
        self.assertNotEqual(traversal_result.returncode, 0)
        self.assertIn("unsafe relative path", traversal_result.stderr)

        expected_path = self._write_manifest("expected.json", manifest)
        config = destination / "supabase/config.toml"
        config.unlink()
        real_config = destination / "supabase/real-config.toml"
        real_config.write_text("project_id = 'fixture'\n", encoding="utf-8")
        config.symlink_to(real_config.name)
        symlink_result = self._run(
            "verify",
            "--expected-manifest",
            os.fspath(expected_path),
            "--destination-root",
            os.fspath(destination),
        )
        self.assertNotEqual(symlink_result.returncode, 0)
        self.assertIn("symlink is not permitted", symlink_result.stderr)

    # --- Destination enumeration regressions -------------------------------
    # The original verifier only hashed manifest-listed paths, so every
    # "rejected" case below was falsely reported as verified.

    def _exact_destination(self, label: str) -> tuple[Path, Path]:
        """Return (expected manifest path, destination holding only tracked files)."""

        source = self._make_source(f"source-{label}")
        manifest_result = self._manifest_result(source)
        self.assertEqual(manifest_result.returncode, 0, manifest_result.stderr)
        expected_path = self._write_manifest(
            f"expected-{label}.json", json.loads(manifest_result.stdout)
        )
        destination = self._copy_bundle(source, f"destination-{label}")
        # The untracked .env is not part of the transferred bundle.
        (destination / "supabase/functions/hello-world/.env").unlink()
        return expected_path, destination

    def _verify(self, expected_path: Path, destination: Path) -> subprocess.CompletedProcess[str]:
        return self._run(
            "verify",
            "--expected-manifest",
            os.fspath(expected_path),
            "--destination-root",
            os.fspath(destination),
        )

    def _assert_rejected(
        self, result: subprocess.CompletedProcess[str], message: str, *hidden: str
    ) -> None:
        self.assertNotEqual(result.returncode, 0, result.stdout)
        self.assertNotIn("verified", result.stdout)
        self.assertIn(message, result.stderr)
        for value in (SECRET_MARKER, "injected-payload", *hidden):
            self.assertNotIn(value, result.stdout + result.stderr)

    def test_exact_destination_passes(self) -> None:
        expected_path, destination = self._exact_destination("exact")
        result = self._verify(expected_path, destination)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(
            result.stdout, "verified: destination bundle matches expected source manifest\n"
        )

    def test_extra_distinct_migration_is_rejected(self) -> None:
        for index, name in enumerate(("29990101000000_x.sql", "002_injected.sql")):
            with self.subTest(name=name):
                expected_path, destination = self._exact_destination(f"extra-mig-{index}")
                self._write(destination, f"supabase/migrations/{name}", "-- injected-payload\n")
                self._assert_rejected(
                    self._verify(expected_path, destination),
                    "destination migration set does not match expected manifest",
                    name,
                )

    def test_destination_duplicate_migration_version_is_rejected(self) -> None:
        expected_path, destination = self._exact_destination("dup")
        self._write(destination, "supabase/migrations/001_injected.sql", "-- injected-payload\n")
        self._assert_rejected(
            self._verify(expected_path, destination),
            "duplicate migration version in destination: 001",
            "001_injected",
        )

    def test_unexpected_non_migration_entries_are_rejected(self) -> None:
        cases = {
            "badname": ("supabase/migrations/notes.txt", "unexpected file"),
            "seed": ("supabase/seed.sql", "destination supabase scope contains an unexpected entry"),
        }
        for label, (relative, message) in cases.items():
            with self.subTest(label=label):
                expected_path, destination = self._exact_destination(f"other-{label}")
                self._write(destination, relative, "-- injected-payload\n")
                self._assert_rejected(self._verify(expected_path, destination), message)
        expected_path, destination = self._exact_destination("mig-subdir")
        self._write(destination, "supabase/migrations/nested/003_x.sql", "-- injected-payload\n")
        self._assert_rejected(
            self._verify(expected_path, destination), "non-file entry", "nested"
        )

    def test_extra_new_function_is_rejected(self) -> None:
        expected_path, destination = self._exact_destination("extra-fn")
        self._write(destination, "supabase/functions/evil-fn/index.ts", "// injected-payload\n")
        self._assert_rejected(
            self._verify(expected_path, destination),
            "unexpected directory",
            "evil-fn",
        )
        expected_path, destination = self._exact_destination("empty-fn")
        (destination / "supabase/functions/empty-fn").mkdir()
        self._assert_rejected(self._verify(expected_path, destination), "unexpected directory")
        expected_path, destination = self._exact_destination("top-file")
        self._write(destination, "supabase/functions/import_map.json", "{}\n")
        self._assert_rejected(self._verify(expected_path, destination), "unexpected file")

    def test_extra_file_under_known_function_is_rejected(self) -> None:
        cases = {
            "sibling": ("supabase/functions/hello-world/helper.ts", "unexpected file"),
            "nested": ("supabase/functions/hello-world/lib/deep/x.ts", "unexpected directory"),
        }
        for label, (relative, message) in cases.items():
            with self.subTest(label=label):
                expected_path, destination = self._exact_destination(f"known-{label}")
                self._write(destination, relative, "// injected-payload\n")
                self._assert_rejected(
                    self._verify(expected_path, destination), message, "helper.ts", "deep"
                )

    def test_sensitive_destination_file_is_rejected_without_disclosure(self) -> None:
        source = self._make_source()
        manifest_result = self._manifest_result(source)
        self.assertEqual(manifest_result.returncode, 0, manifest_result.stderr)
        expected_path = self._write_manifest("expected.json", json.loads(manifest_result.stdout))
        # A full copy carries the untracked .env along; it must not be accepted.
        destination = self._copy_bundle(source)
        self._assert_rejected(
            self._verify(expected_path, destination), "sensitive file name", ".env"
        )

    def test_unexpected_destination_symlinks_are_rejected(self) -> None:
        def migration_file_link(destination: Path) -> None:
            (destination / "supabase/migrations/002_link.sql").symlink_to("001_foundation.sql")

        def function_dir_link(destination: Path) -> None:
            (destination / "supabase/functions/linked-fn").symlink_to("hello-world")

        def nested_dir_link(destination: Path) -> None:
            outside = destination / "outside"
            outside.mkdir()
            (outside / "x.ts").write_text("// injected-payload\n", encoding="utf-8")
            (destination / "supabase/functions/hello-world/lib").symlink_to(
                outside, target_is_directory=True
            )

        def dangling_link(destination: Path) -> None:
            (destination / "supabase/functions/hello-world/gone.ts").symlink_to(
                "does-not-exist.ts"
            )

        def migrations_dir_link(destination: Path) -> None:
            migrations = destination / "supabase/migrations"
            migrations.rename(destination / "real-migrations")
            migrations.symlink_to(destination / "real-migrations", target_is_directory=True)

        for mutate in (
            migration_file_link,
            function_dir_link,
            nested_dir_link,
            dangling_link,
            migrations_dir_link,
        ):
            with self.subTest(case=mutate.__name__):
                expected_path, destination = self._exact_destination(mutate.__name__)
                mutate(destination)
                self._assert_rejected(
                    self._verify(expected_path, destination), "symlink is not permitted"
                )

    def test_function_enumeration_with_no_expected_functions(self) -> None:
        # The manifest schema requires >= 1 function, so this exercises the
        # enumeration helper directly to prove an empty expected set is exact.
        import importlib.util

        spec = importlib.util.spec_from_file_location("_manifest_under_test", SCRIPT)
        assert spec is not None and spec.loader is not None
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)

        empty_root = self.base / "no-functions"
        (empty_root / "supabase").mkdir(parents=True)
        module._verify_destination_functions(empty_root, set())
        (empty_root / "supabase/functions").mkdir()
        module._verify_destination_functions(empty_root, set())
        self._write(empty_root, "supabase/functions/evil-fn/index.ts", "// injected-payload\n")
        with self.assertRaisesRegex(module.ManifestError, "unexpected directory"):
            module._verify_destination_functions(empty_root, set())


if __name__ == "__main__":
    unittest.main()
