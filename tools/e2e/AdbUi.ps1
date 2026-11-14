# Dot-source. Small ADB UI helpers for the emulator E2E runner (tools\Run-E2E.ps1).
# Reads the screen through `uiautomator dump` (Flutter semantics show up as content-desc / text) and acts with
# `input tap/text/keyevent`. Never prints node text: callers decide what to assert. Screenshots and dumps contain
# real data and are written only under D:\DLU-LMS\RealData\ (outside Git).
$script:AdbExe = 'D:\DLU-LMS\Android\Sdk\platform-tools\adb.exe'
if (-not $script:Serial) { $script:Serial = 'emulator-5554' }

function Adb { & $script:AdbExe -s $script:Serial @args }

function Get-UiNodes {
    # Dump to the device, read back as UTF-8 text (binary-safe: no PowerShell redirection of raw bytes).
    Adb shell uiautomator dump /sdcard/ui.xml 2>$null | Out-Null
    $xml = (Adb shell cat /sdcard/ui.xml 2>$null) -join "`n"
    if (-not $xml -or $xml -notmatch '<hierarchy') { return @() }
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
            Editable = $n.class -match 'EditText'; Checked = $n.checked -eq 'true'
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

function Tap-Node($node) { Adb shell input tap $node.X $node.Y | Out-Null }
function Tap-Xy([int]$x, [int]$y) { Adb shell input tap $x $y | Out-Null }
function Tap-Ui([string]$Pattern, [int]$TimeoutSec = 30, [switch]$Clickable) {
    $n = Wait-Ui $Pattern $TimeoutSec -Clickable:$Clickable
    if (-not $n) { throw "UI_NOT_FOUND: $Pattern" }
    Tap-Node $n
    return $n
}

# Types text into the focused field. Text goes through `input text` (spaces as %s); never logged by this helper.
function Send-Text([string]$Text) {
    $escaped = ($Text -replace ' ', '%s') -replace '([&|<>;()$`\\"''])', '\$1'
    Adb shell input text $escaped | Out-Null
}
function Clear-Field { Adb shell input keyevent KEYCODE_MOVE_END | Out-Null; Adb shell input keyevent (@(67) * 40) | Out-Null }
function Hide-Keyboard { Adb shell input keyevent 111 | Out-Null }   # ESC closes the IME without leaving the screen
function Back { Adb shell input keyevent 4 | Out-Null }
function Swipe-Up([int]$Distance = 900) { Adb shell input swipe 540 1700 540 (1700 - $Distance) 350 | Out-Null }
function Swipe-Down([int]$Distance = 900) { Adb shell input swipe 540 700 540 (700 + $Distance) 350 | Out-Null }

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
    Adb shell screencap -p /sdcard/shot.png | Out-Null
    Adb pull /sdcard/shot.png $Path 2>&1 | Out-Null
    Adb shell rm /sdcard/shot.png | Out-Null
}
