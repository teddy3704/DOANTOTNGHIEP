<#
  25/11 — Proxy gây lỗi CÓ KIỂM SOÁT cho kiểm thử giao diện trên emulator (mục D). Chỉ chạy trên máy thử, ngoài ứng dụng:
  APK và backend không đổi gì. Emulator gọi 127.0.0.1:8081 → adb reverse tcp:8081 tcp:<Port> → proxy → backend 127.0.0.1:8081.
  Quy tắc đọc lại từ $RulesFile ở MỖI yêu cầu: [{ "method": "GET", "path": "regex", "status": 500 }] — khớp thì trả lỗi, không
  chuyển tiếp (máy chủ không nhận được yêu cầu, tức là chưa xác nhận gì). Tệp rỗng/không có = chuyển tiếp mọi yêu cầu.
  Chỉ nghe trên 127.0.0.1. Không ghi nội dung yêu cầu/phản hồi hay token; nhật ký chỉ có giờ, phương thức, đường dẫn (bỏ query), mã.
  Dừng: Ctrl+C hoặc đóng cửa sổ; rồi `adb reverse tcp:8081 tcp:8081` để nối thẳng lại.
#>
param(
    [int]$Port = 8091,
    [string]$Upstream = 'http://127.0.0.1:8081',
    [string]$RulesFile = 'D:\DLU-LMS\Temp\fault-rules.json',
    [string]$Log = 'D:\DLU-LMS\Logs\fault-proxy.log'
)
$ErrorActionPreference = 'Stop'
$listener = [Net.HttpListener]::new()
$listener.Prefixes.Add("http://127.0.0.1:$Port/")
$listener.Start()
$client = [Net.Http.HttpClient]::new([Net.Http.HttpClientHandler]@{ AllowAutoRedirect = $false })
$client.Timeout = [TimeSpan]::FromSeconds(120)
$skip = 'Host', 'Content-Length', 'Connection', 'Transfer-Encoding', 'Keep-Alive', 'Expect'
"$(Get-Date -Format s) proxy :$Port → $Upstream" | Add-Content $Log
while ($listener.IsListening) {
    $ctx = $listener.GetContext()
    $req = $ctx.Request; $res = $ctx.Response
    $path = $req.Url.AbsolutePath
    try {
        $rules = @()
        if (Test-Path -LiteralPath $RulesFile) { $raw = Get-Content -LiteralPath $RulesFile -Raw; if ($raw.Trim()) { $rules = @($raw | ConvertFrom-Json) } }
        $hit = @($rules | Where-Object { ($_.method -eq $null -or $_.method -eq $req.HttpMethod) -and $path -match $_.path })[0]
        if ($hit) {
            $res.StatusCode = [int]$hit.status
            $bytes = [Text.Encoding]::UTF8.GetBytes('{"status":' + [int]$hit.status + ',"error":"fault-proxy"}')
            $res.ContentType = 'application/json'; $res.OutputStream.Write($bytes, 0, $bytes.Length)
            "$(Get-Date -Format s) FAULT $($req.HttpMethod) $path $($hit.status)" | Add-Content $Log
        } else {
            $msg = [Net.Http.HttpRequestMessage]::new([Net.Http.HttpMethod]::new($req.HttpMethod), "$Upstream$($req.Url.PathAndQuery)")
            if ($req.HasEntityBody) {
                $ms = [IO.MemoryStream]::new(); $req.InputStream.CopyTo($ms)
                $msg.Content = [Net.Http.ByteArrayContent]::new($ms.ToArray())
                if ($req.ContentType) { $msg.Content.Headers.TryAddWithoutValidation('Content-Type', $req.ContentType) | Out-Null }
            }
            foreach ($k in $req.Headers.AllKeys) { if ($k -notin $skip -and $k -ne 'Content-Type') { $msg.Headers.TryAddWithoutValidation($k, $req.Headers[$k]) | Out-Null } }
            $up = $client.SendAsync($msg).GetAwaiter().GetResult()
            $res.StatusCode = [int]$up.StatusCode
            $ct = $up.Content.Headers.ContentType; if ($ct) { $res.ContentType = $ct.ToString() }
            $body = $up.Content.ReadAsByteArrayAsync().GetAwaiter().GetResult()
            $res.OutputStream.Write($body, 0, $body.Length)
            "$(Get-Date -Format s) $($req.HttpMethod) $path $([int]$up.StatusCode)" | Add-Content $Log
        }
    } catch {
        try { $res.StatusCode = 502 } catch { }
        "$(Get-Date -Format s) ERROR $($req.HttpMethod) $path $($_.Exception.GetType().Name)" | Add-Content $Log
    } finally { try { $res.Close() } catch { } }
}
