$ErrorActionPreference = "Stop"
& daomai run --path . tests\test_real_android_import_windows.tg
if ($LASTEXITCODE -ne 0) { throw "real Android import test failed: $LASTEXITCODE" }
Write-Output "real_android_import: PASS"
