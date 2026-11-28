<#
  28/11 — Đếm quy mô mã nguồn (cách đếm của báo cáo 27/11): tệp .dart/.java/.sql/.ps1/.py theo thư mục,
  số dòng KHÔNG rỗng (Get-Content | Measure-Object -Line bỏ dòng trống). Chỉ đếm tệp Git đang theo dõi hoặc
  chưa theo dõi nhưng không bị .gitignore (không tính build/, .dart_tool/, target/).
#>
param([string]$Root = (Split-Path $PSScriptRoot))
$dirs = 'frontend/lib', 'frontend/test', 'backend/src/main', 'backend/src/test', 'database', 'tools'
$ext = '\.(dart|java|sql|ps1|py)$'
Push-Location $Root
try {
    $files = @(git ls-files --cached --others --exclude-standard) | Where-Object { $_ -match $ext -and (Test-Path -LiteralPath $_) }
    foreach ($d in $dirs) {
        $f = @($files | Where-Object { $_.StartsWith("$d/") })
        $lines = 0
        foreach ($x in $f) { $lines += (Get-Content -LiteralPath $x -Encoding utf8 | Measure-Object -Line).Lines }
        [pscustomobject]@{ ThuMuc = $d; Tep = $f.Count; Dong = $lines }
    }
} finally { Pop-Location }
