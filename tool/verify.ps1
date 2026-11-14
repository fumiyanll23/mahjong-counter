$ErrorActionPreference = 'Stop'
Push-Location (Split-Path $PSScriptRoot -Parent)
try {
    flutter pub get
    if ($LASTEXITCODE -ne 0) { throw 'flutter pub get failed' }
    flutter analyze
    if ($LASTEXITCODE -ne 0) { throw 'flutter analyze failed' }
    flutter test
    if ($LASTEXITCODE -ne 0) { throw 'flutter test failed' }
    flutter build apk --debug
    if ($LASTEXITCODE -ne 0) { throw 'flutter build failed' }
    Write-Host 'Checks passed. APK: build/app/outputs/flutter-apk/app-debug.apk'
} finally {
    Pop-Location
}
