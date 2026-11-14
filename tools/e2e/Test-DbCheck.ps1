[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
# Tests of tools\e2e\DbCheck.ps1 with a fake psql (tools\e2e\fake-psql.ps1): no database is touched.
# Exit 0 only when every case passes. Run: pwsh -NoProfile -File tools\e2e\Test-DbCheck.ps1
. (Join-Path $PSScriptRoot 'DbCheck.ps1')
$pwshExe = (Get-Process -Id $PID).Path
$fake = @('-NoProfile', '-File', (Join-Path $PSScriptRoot 'fake-psql.ps1'))
$target = [pscustomobject]@{ Host = '127.0.0.1'; Port = 55432; Database = 'lms_mobile_group_real'; User = 'u'; Password = 'not-a-real-secret' }
$results = [ordered]@{}

function Fake([string]$out, [int]$exit = 0, [int]$sleep = 0) {
    $env:FAKE_PSQL_OUT = $out; $env:FAKE_PSQL_EXIT = "$exit"; $env:FAKE_PSQL_SLEEP = $(if ($sleep) { "$sleep" } else { '' })
    $env:FAKE_PSQL_ECHO_PW = ''
}
function Case([string]$name, [scriptblock]$body) {
    try { & $body; $results[$name] = 'PASS' } catch { $results[$name] = "FAIL: $($_.Exception.Message)" }
}
function Throws([scriptblock]$body, [string]$code) {
    try { & $body } catch { if ($_.Exception.Message -like "$code*") { return } ; throw "expected $code, got: $($_.Exception.Message)" }
    throw "expected $code, got no error"
}
function Run([string]$expect = '\d+/\d+', [int]$timeout = 20) {
    Invoke-DbScalar -Sql 'SELECT 1' -Expect $expect -Target $target -Exe $pwshExe -PrefixArgs $fake -TimeoutSec $timeout
}

Case 'truy vấn thành công trả đúng giá trị' { Fake '12/3'; $v = Run; if ($v -ne '12/3') { throw "got $v" } }
Case 'mã thoát khác 0 -> DB_EXIT' { Fake '12/3' 3; Throws { Run } 'DB_EXIT_3' }
Case 'kết quả rỗng -> DB_EMPTY (không coi là 0)' { Fake ''; Throws { Run } 'DB_EMPTY' }
Case 'kết quả sai định dạng -> DB_BAD_OUTPUT' { Fake 'ERROR: relation does not exist'; Throws { Run } 'DB_BAD_OUTPUT' }
Case 'chỉ khớp một phần cũng là sai định dạng' { Fake '12/3 extra'; Throws { Run } 'DB_BAD_OUTPUT' }
Case 'quá thời gian -> DB_TIMEOUT' { Fake '1/1' 0 5; Throws { Run '\d+/\d+' 2 } 'DB_TIMEOUT' }
Case 'kiểm đích: kết nối nhầm database -> DB_TARGET_MISMATCH' {
    Fake 'lms_mobile_group_demo@55432'
    Throws { Assert-DbTarget $target $pwshExe $fake } 'DB_TARGET_MISMATCH'
}
Case 'kiểm đích: đúng database và cổng' { Fake 'lms_mobile_group_real@55432'; $g = Assert-DbTarget $target $pwshExe $fake; if ($g -ne 'lms_mobile_group_real@55432') { throw $g } }
Case 'mật khẩu chỉ ở tiến trình con; môi trường của tiến trình gọi giữ nguyên' {
    $env:PGPASSWORD = 'caller-value-x'
    Fake ''; $env:FAKE_PSQL_ECHO_PW = '1'
    $v = Invoke-DbScalar -Sql 'SELECT 1' -Expect 'yes|no' -Target $target -Exe $pwshExe -PrefixArgs $fake
    if ($v -ne 'yes') { throw 'child did not receive the password' }
    if ($env:PGPASSWORD -ne 'caller-value-x') { throw 'caller PGPASSWORD changed' }
    Remove-Item Env:PGPASSWORD
}
Case 'cấu hình trỏ database demo -> DB_TARGET_INVALID' {
    $tmp = Join-Path ([IO.Path]::GetTempPath()) ("dbcheck-" + [guid]::NewGuid().ToString('N') + '.json')
    try {
        '{"DB_URL":"jdbc:postgresql://127.0.0.1:55432/lms_mobile_group_demo","DB_USERNAME":"u","DB_PASSWORD":"p"}' | Set-Content -LiteralPath $tmp
        Throws { Get-DbTarget $tmp } 'DB_TARGET_INVALID'
        '{"DB_URL":"jdbc:postgresql://10.0.0.5:55432/lms_mobile_group_real","DB_USERNAME":"u","DB_PASSWORD":"p"}' | Set-Content -LiteralPath $tmp
        Throws { Get-DbTarget $tmp } 'DB_TARGET_INVALID'
    } finally { Remove-Item -LiteralPath $tmp -ErrorAction SilentlyContinue }
}
Remove-Item Env:FAKE_PSQL_OUT, Env:FAKE_PSQL_EXIT, Env:FAKE_PSQL_SLEEP, Env:FAKE_PSQL_ECHO_PW -ErrorAction SilentlyContinue
$results.GetEnumerator() | ForEach-Object { Write-Output ("{0,-60} {1}" -f $_.Key, $_.Value) }
$bad = @($results.Values | Where-Object { $_ -ne 'PASS' }).Count
Write-Output ("Test-DbCheck: {0} PASS, {1} FAIL" -f ($results.Count - $bad), $bad)
exit $(if ($bad) { 1 } else { 0 })
