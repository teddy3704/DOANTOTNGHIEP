# Dot-source. Strict read-only database checks for tools\Run-E2E.ps1.
# - Target comes from .local\backend.json (the database the backend really uses) and must be loopback +
#   lms_mobile_group_real or _real_v2/_v3/_v4; the connected server is re-checked with current_database()/inet_server_port().
# - psql runs as a child process with ON_ERROR_STOP, -w (never prompts) and a timeout; the password is put only into the
#   CHILD's environment, so the caller's environment (PGPASSWORD etc.) is never changed.
# - Non-zero exit, timeout, empty output or output that does not match the expected pattern throws (DB_EXIT_n,
#   DB_TIMEOUT, DB_EMPTY, DB_BAD_OUTPUT). An error is never turned into "0" or "unchanged".
# - Nothing from stderr or the result is printed by this file (could carry data); callers decide what to show.
$script:PsqlExe = 'D:\DLU-LMS\Toolchains\pgsql-18-verified\bin\psql.exe'

function Get-DbTarget([string]$ConfigPath = (Join-Path (Split-Path (Split-Path $PSScriptRoot)) '.local\backend.json')) {
    if (-not (Test-Path -LiteralPath $ConfigPath)) { throw 'DB_TARGET_MISSING: .local\backend.json not found' }
    $c = [IO.File]::ReadAllText($ConfigPath) | ConvertFrom-Json
    $m = [regex]::Match([string]$c.DB_URL, '^jdbc:postgresql://(127\.0\.0\.1|localhost):(\d+)/(lms_mobile_group_real(?:_v2|_v3|_v4)?)(?:\?.*)?$')
    if (-not $m.Success) { throw 'DB_TARGET_INVALID: backend.json DB_URL is not a loopback lms_mobile_group_real(_v2|_v3|_v4) database' }
    return [pscustomobject]@{
        Host = '127.0.0.1'; Port = [int]$m.Groups[2].Value; Database = $m.Groups[3].Value
        User = [string]$c.DB_USERNAME; Password = [string]$c.DB_PASSWORD
    }
}

function Invoke-DbScalar {
    param(
        [Parameter(Mandatory)][string]$Sql,
        # Anchored regex the whole trimmed output must match, e.g. '\d+' or '\d+/\d+'.
        [Parameter(Mandatory)][string]$Expect,
        [Parameter(Mandatory)]$Target,
        [int]$TimeoutSec = 20,
        [string]$Exe = $script:PsqlExe,
        # Test hook: arguments placed before the psql arguments (e.g. a fake psql script).
        [string[]]$PrefixArgs = @()
    )
    $psi = [Diagnostics.ProcessStartInfo]::new($Exe)
    foreach ($a in $PrefixArgs) { $psi.ArgumentList.Add($a) }
    foreach ($a in @('-X', '-w', '-q', '-tA', '-v', 'ON_ERROR_STOP=1', '-h', $Target.Host, '-p', [string]$Target.Port,
            '-U', $Target.User, '-d', $Target.Database, '-c', $Sql)) { $psi.ArgumentList.Add($a) }
    $psi.Environment['PGPASSWORD'] = $Target.Password
    $psi.Environment['PGCONNECT_TIMEOUT'] = '5'
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.UseShellExecute = $false
    $psi.StandardOutputEncoding = [Text.Encoding]::UTF8
    $p = [Diagnostics.Process]::Start($psi)
    $outTask = $p.StandardOutput.ReadToEndAsync()
    $errTask = $p.StandardError.ReadToEndAsync()
    if (-not $p.WaitForExit($TimeoutSec * 1000)) {
        try { $p.Kill($true) } catch { }
        throw "DB_TIMEOUT: no answer within $TimeoutSec s"
    }
    $p.WaitForExit()
    $out = $outTask.Result.Trim()
    $null = $errTask.Result
    if ($p.ExitCode -ne 0) { throw "DB_EXIT_$($p.ExitCode): query failed (details withheld)" }
    if ($out -eq '') { throw 'DB_EMPTY: query returned nothing' }
    if ($out -notmatch "^(?:$Expect)$") { throw 'DB_BAD_OUTPUT: result does not have the expected form' }
    return $out
}

# Proves the connection reaches the database named in backend.json on the expected port.
function Assert-DbTarget($Target, [string]$Exe = $script:PsqlExe, [string[]]$PrefixArgs = @()) {
    $got = Invoke-DbScalar -Sql "SELECT current_database() || '@' || inet_server_port()" -Expect '[a-z0-9_]+@\d+' `
        -Target $Target -Exe $Exe -PrefixArgs $PrefixArgs
    if ($got -ne "$($Target.Database)@$($Target.Port)") { throw "DB_TARGET_MISMATCH: connected to $got" }
    return $got
}
