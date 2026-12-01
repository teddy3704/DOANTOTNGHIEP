# Dot-source. Small ADB UI helpers for the emulator E2E runner (tools\Run-E2E.ps1).
# Reads the screen through `uiautomator dump` (Flutter semantics show up as content-desc / text) and acts with
# `input tap/text/keyevent`. Never prints node text: callers decide what to assert. Screenshots and dumps contain
# real data and are written only under D:\DLU-LMS\RealData\ (outside Git).
$script:AdbExe = 'D:\DLU-LMS\Android\Sdk\platform-tools\adb.exe'
if (-not $script:Serial) { $script:Serial = 'emulator-5554' }

function Adb { & $script:AdbExe -s $script:Serial @args }
# Same, but a non-zero exit code throws ADB_EXIT_n (taps, typing, screenshots, installs: an action that silently failed
# must not let a scenario pass).
function Adb-Ok {
    $out = & $script:AdbExe -s $script:Serial @args 2>&1
    if ($LASTEXITCODE -ne 0) { throw "ADB_EXIT_$($LASTEXITCODE): adb $($args[0]) $($args[1]) failed" }
    return $out
}

# 25/11: counters so a run can tell "app did not show X" from "the dump itself failed" (environment/runner).
$script:DumpStats = @{ ok = 0; timeout = 0; failed = 0 }
function Get-UiNodes {
    # Dump to the device, read back as UTF-8 text (binary-safe: no PowerShell redirection of raw bytes).
    # 24/11: `uiautomator dump` waits for the UI to be idle and can hang for minutes; cap it at 20 s (empty result → callers retry).
    # 25/11: the previous /sdcard/ui.xml is deleted FIRST and the dump must exit 0 and report "dumped": a failed or
    # timed-out dump can never be answered with an older screen's XML.
    Adb shell rm -f /sdcard/ui.xml 2>$null | Out-Null
    $outFile = 'D:\DLU-LMS\Temp\adbui-dump.out'
    $p = Start-Process -FilePath $script:AdbExe -ArgumentList @('-s', $script:Serial, 'shell', 'uiautomator', 'dump', '/sdcard/ui.xml') `
        -NoNewWindow -PassThru -RedirectStandardOutput $outFile -RedirectStandardError 'D:\DLU-LMS\Temp\adbui-dump.err'
    if (-not $p.WaitForExit(20000)) { try { $p.Kill() } catch { }; $script:DumpStats.timeout++; return @() }
    $p.WaitForExit()
    $said = (Get-Content -LiteralPath $outFile -Raw -ErrorAction SilentlyContinue) ?? ''
    if ($p.ExitCode -ne 0 -or $said -notmatch 'dumped to') { $script:DumpStats.failed++; return @() }
    $xml = (Adb shell cat /sdcard/ui.xml 2>$null) -join "`n"
    if (-not $xml -or $xml -notmatch '<hierarchy') { $script:DumpStats.failed++; return @() }
    $script:DumpStats.ok++
    $doc = [xml]$xml
    $out = foreach ($n in $doc.SelectNodes('//node')) {
        $b = [regex]::Match($n.bounds, '\[(\d+),(\d+)\]\[(\d+),(\d+)\]')
        if (-not $b.Success) { continue }
        $x1 = [int]$b.Groups[1].Value; $y1 = [int]$b.Groups[2].Value; $x2 = [int]$b.Groups[3].Value; $y2 = [int]$b.Groups[4].Value
        [pscustomobject]@{
            # Multi-line semantics labels are joined with spaces so patterns match across lines.
            Label = ((($n.'content-desc', $n.text) | Where-Object { $_ }) -join ' | ') -replace '\s*\r?\n\s*', ' '
            Class = $n.class; Clickable = $n.clickable -eq 'true'; Focused = $n.focused -eq 'true'
            X = [int](($x1 + $x2) / 2); Y = [int](($y1 + $y2) / 2); W = $x2 - $x1; H = $y2 - $y1
            Editable = $n.class -match 'EditText'; Checked = $n.checked -eq 'true'; Selected = $n.selected -eq 'true'
        }
    }
    return @($out)
}

function Find-Ui([string]$Pattern, [switch]$Clickable) {
    $nodes = Get-UiNodes | Where-Object { $_.Label -match $Pattern -and $_.W -gt 0 -and $_.H -gt 0 }
    if ($Clickable) { $nodes = $nodes | Where-Object Clickable }
    return @($nodes)
}

# Waits until a node matching $Pattern exists; returns it (or $null after $TimeoutSec).
function Wait-Ui([string]$Pattern, [int]$TimeoutSec = 30, [switch]$Clickable) {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    while ($sw.Elapsed.TotalSeconds -lt $TimeoutSec) {
        $n = Find-Ui $Pattern -Clickable:$Clickable | Select-Object -First 1
        if ($n) { return $n }
        Start-Sleep -Milliseconds 400
    }
    return $null
}

function Tap-Node($node) {
    if (-not $node) { throw 'UI_NOT_FOUND: nothing to tap' }
    Adb-Ok shell input tap $node.X $node.Y | Out-Null
}
function Tap-Xy([int]$x, [int]$y) { Adb-Ok shell input tap $x $y | Out-Null }
function Tap-Ui([string]$Pattern, [int]$TimeoutSec = 30, [switch]$Clickable) {
    $n = Wait-Ui $Pattern $TimeoutSec -Clickable:$Clickable
    if (-not $n) { throw "UI_NOT_FOUND: $Pattern" }
    Tap-Node $n
    return $n
}

# Types text into the focused field. Text goes through `input text` (spaces as %s); never logged by this helper.
function Send-Text([string]$Text) {
    $escaped = ($Text -replace ' ', '%s') -replace '([&|<>;()$`\\"''])', '\$1'
    Adb-Ok shell input text $escaped | Out-Null
}
function Clear-Field { Adb-Ok shell input keyevent KEYCODE_MOVE_END | Out-Null; Adb-Ok shell input keyevent (@(67) * 40) | Out-Null }
# ESC đóng bàn phím trên emulator; bàn phím Samsung (điện thoại thật, 01/12) bỏ qua ESC → còn hiện thì dùng Back
# (Back khi bàn phím đang hiện chỉ đóng bàn phím). Không dùng trong hộp thoại/bảng nhập (xem ghi chú bên dưới).
function Hide-Keyboard {
    Adb-Ok shell input keyevent 111 | Out-Null
    Start-Sleep -Milliseconds 300
    if ((Adb-Ok shell dumpsys input_method | Out-String) -match 'mInputShown=true') { Adb-Ok shell input keyevent 4 | Out-Null; Start-Sleep -Milliseconds 400 }
}
function Back { Adb-Ok shell input keyevent 4 | Out-Null }
# 29/11: KHÔNG ẩn bàn phím trong hộp thoại/bảng nhập của Flutter: cả ESC lẫn Back đều đóng luôn hộp thoại/bảng
# (đã kiểm trên emulator API 34). Hộp thoại vẫn hiện đủ nút khi bàn phím mở → bấm thẳng nút.
# Ô nhập của hộp thoại/bảng đang mở = ô thấp nhất trên màn (ô tìm kiếm phía sau nằm cao hơn; chạm vào nó sẽ đóng hộp thoại).
# Chẩn đoán (chỉ khi DLU_E2E_DEBUG): in các nút có nhãn/ô nhập, che MSSV.
function Dump-Ui([string]$tag) {
    Write-Host "--- $tag ime=$((Adb-Ok shell dumpsys input_method | Out-String) -match 'mInputShown=true')"
    Get-UiNodes | Where-Object { $_.Label -or $_.Editable } | Select-Object -First 25 | ForEach-Object {
        $l = ($_.Label -replace '\d{7}', '#######' -replace '\s+', ' '); if ($l.Length -gt 60) { $l = $l.Substring(0, 60) }
        Write-Host ("{0,5} {1,5} c={2} e={3} | {4}" -f $_.X, $_.Y, [int]$_.Clickable, [int]$_.Editable, $l) }
}
function Dialog-Field { @(Get-UiNodes | Where-Object Editable | Sort-Object Y)[-1] }
function Swipe-Up([int]$Distance = 900) { Adb-Ok shell input swipe 540 1700 540 (1700 - $Distance) 350 | Out-Null }
function Swipe-Down([int]$Distance = 900) { Adb-Ok shell input swipe 540 700 540 (700 + $Distance) 350 | Out-Null }

# Scrolls up to $Max times until $Pattern is visible.
function Scroll-To([string]$Pattern, [int]$Max = 8) {
    for ($i = 0; $i -le $Max; $i++) {
        $n = Find-Ui $Pattern | Select-Object -First 1
        if ($n -and $n.Y -gt 250 -and $n.Y -lt 2150) { return $n }
        Swipe-Up 700; Start-Sleep -Milliseconds 600
    }
    return $null
}

function Save-Screen([string]$Path) {
    Adb-Ok shell screencap -p /sdcard/shot.png | Out-Null
    Adb-Ok pull /sdcard/shot.png $Path | Out-Null
    Adb shell rm /sdcard/shot.png | Out-Null
    if (-not (Test-Path -LiteralPath $Path) -or (Get-Item -LiteralPath $Path).Length -lt 1000) { throw "SCREENSHOT_MISSING: $Path" }
}

# 14/11: a screenshot that is (almost) one colour - white, black or the Flutter splash background - means the display
# did not draw the app. Samples a 24x48 grid; fewer than $MinColours distinct colours fails. This proves "something
# varied was drawn", NOT that the right screen was drawn: callers still look at the image and check the UI dump.
function Test-ScreenDrawn([string]$Path, [int]$MinColours = 12) {
    Add-Type -AssemblyName System.Drawing
    $bmp = [Drawing.Bitmap]::FromFile($Path)
    try {
        $seen = [Collections.Generic.HashSet[int]]::new()
        for ($i = 1; $i -le 24; $i++) {
            for ($j = 1; $j -le 48; $j++) {
                $c = $bmp.GetPixel([int]($bmp.Width * $i / 25), [int]($bmp.Height * $j / 49))
                # Quantise so anti-aliasing noise does not count as content.
                [void]$seen.Add((($c.R -shr 4) -shl 8) -bor (($c.G -shr 4) -shl 4) -bor ($c.B -shr 4))
            }
        }
        return $seen.Count -ge $MinColours
    } finally { $bmp.Dispose() }
}
