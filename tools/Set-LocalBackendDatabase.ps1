[CmdletBinding()]
param([Parameter(Mandatory)][ValidateSet('dev', 'demo', 'real', 'real_v2', 'real_v3', 'real_v4')][string]$Target)
$ErrorActionPreference = 'Stop'
# Switches DB_URL in the git-ignored .local\backend.json between the untouched dev copy and the
# date-shifted demo copy (DOI_NGAY_DEMO). Other values are kept and never printed. Restart the backend after.
$path = Join-Path (Split-Path $PSScriptRoot) '.local\backend.json'
if (-not (Test-Path -LiteralPath $path)) { throw 'LOCAL_DATABASE_CONFIGURATION_REQUIRED (run New-LocalBackendConfig.ps1).' }
$config = [IO.File]::ReadAllText($path) | ConvertFrom-Json
# real_v3 (21/11) is on the separate test cluster 55499 (tools\Build-RealV3.ps1).
$port = if ($Target -in 'real_v3', 'real_v4') { 55499 } else { 55432 }
$config.DB_URL = "jdbc:postgresql://127.0.0.1:$port/lms_mobile_group_$Target"
# 55499: the runtime role lms_group_app is NOLOGIN there; lms_group_app_test is its login member (inherits exactly
# its grants, no superuser, no DELETE). 55432 keeps lms_group_app.
$config.DB_USERNAME = if ($port -eq 55499) { 'lms_group_app_test' } else { 'lms_group_app' }
# WriteAllText keeps the existing file and therefore its restricted ACL. -Depth 10: the PORTAL block is nested.
[IO.File]::WriteAllText($path, ($config | ConvertTo-Json -Depth 10), [Text.UTF8Encoding]::new($false))
$config = $null
Write-Output "Backend database set to lms_mobile_group_$Target (other values unchanged, not shown). Restart the backend."
