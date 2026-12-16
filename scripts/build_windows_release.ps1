param(
  [Parameter(Mandatory=$true)]
  [ValidateSet("checklist_entry","checklist_viewer","checklist_admin")]
  [string]$App
)

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
$AppRoot = Join-Path $Root "apps/$App"

if (-not $env:SUPABASE_URL -or -not $env:SUPABASE_ANON_KEY) {
  throw "SUPABASE_URL and SUPABASE_ANON_KEY are required."
}
if ($env:SUPABASE_URL -like "*iqcxgtpcfhoapnklxdyl*") {
  throw "Refusing to build against the unrelated smart-meters Supabase project."
}

$Names = @{
  checklist_entry  = "CheckIn"
  checklist_viewer = "CheckView"
  checklist_admin  = "CheckAdmin"
}
$Name = $Names[$App]

Push-Location $AppRoot
try {
  flutter config --enable-windows-desktop | Out-Null
  flutter pub get
  $BuildArgs = @(
    "build", "windows", "--release",
    "--dart-define=SUPABASE_URL=$env:SUPABASE_URL",
    "--dart-define=SUPABASE_ANON_KEY=$env:SUPABASE_ANON_KEY",
    "--dart-define=APP_ENV=production",
    "--dart-define=DEMO_LOGIN=false"
  )
  & flutter @BuildArgs
  if ($LASTEXITCODE -ne 0) { throw "flutter build windows failed with exit code $LASTEXITCODE" }
} finally {
  Pop-Location
}

$ReleaseDir = Join-Path $AppRoot "build/windows/x64/runner/Release"
if (-not (Test-Path $ReleaseDir)) {
  throw "Windows release directory not found: $ReleaseDir"
}

$Dist = Join-Path $Root "dist/windows/$App"
New-Item -ItemType Directory -Force -Path $Dist | Out-Null
$Zip = Join-Path $Dist "$Name-Windows-x64.zip"
if (Test-Path $Zip) { Remove-Item $Zip -Force }
Compress-Archive -Path (Join-Path $ReleaseDir "*") -DestinationPath $Zip -CompressionLevel Optimal

Write-Host "Windows release package: $Zip"
