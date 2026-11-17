# Dot-source: . (Join-Path $PSScriptRoot 'PgAdminCredential.ps1')
# Credential of the PostgreSQL admin role for owner-run tools, in this order (never printed, never written):
#   1. $env:PGPASSFILE (an existing file)            -> psql/pg_dump read it themselves
#   2. %APPDATA%\postgresql\pgpass.conf (exists)     -> libpq default location, read by psql itself
#   3. $env:PGPASSWORD already set by the caller     -> used as is
#   4. interactive console                           -> hidden Read-Host, kept only in this process
#   5. automation (-NonInteractive, no console)      -> clear error, never waits for input
# Enter-PgAdminCredential returns a state object; always call Exit-PgAdminCredential $state in a finally block:
# it restores the caller's PGPASSWORD exactly as it was.
function Test-PgNonInteractive {
    if (-not [Environment]::UserInteractive) { return $true }
    $args0 = [Environment]::GetCommandLineArgs()
    return [bool]($args0 | Where-Object { $_ -match '^-(NonI|noni)' })
}

function Enter-PgAdminCredential([string]$Prompt, [switch]$NonInteractive) {
    $state = [pscustomobject]@{ Source = $null; HadPassword = Test-Path Env:PGPASSWORD; Previous = $env:PGPASSWORD; Prompted = $false }
    $defaultPass = Join-Path $env:APPDATA 'postgresql\pgpass.conf'
    if ($env:PGPASSFILE -and (Test-Path -LiteralPath $env:PGPASSFILE)) { $state.Source = 'PGPASSFILE'; return $state }
    if (Test-Path -LiteralPath $defaultPass) { $state.Source = 'pgpass.conf'; return $state }
    if ($state.HadPassword -and $env:PGPASSWORD) { $state.Source = 'PGPASSWORD'; return $state }
    if ($NonInteractive -or (Test-PgNonInteractive)) {
        throw 'PG_ADMIN_CREDENTIAL_MISSING: không có PGPASSFILE, %APPDATA%\postgresql\pgpass.conf hay PGPASSWORD; chế độ tự động không hỏi mật khẩu. Owner chạy lại trong cửa sổ PowerShell thường.'
    }
    $secure = Read-Host -AsSecureString $Prompt
    $env:PGPASSWORD = [Net.NetworkCredential]::new('', $secure).Password
    $secure.Dispose()
    $state.Source = 'prompt'
    $state.Prompted = $true
    return $state
}

function Exit-PgAdminCredential($state) {
    if (-not $state) { return }
    if ($state.Prompted) {
        if ($state.HadPassword) { $env:PGPASSWORD = $state.Previous } else { Remove-Item Env:PGPASSWORD -ErrorAction SilentlyContinue }
    }
}
