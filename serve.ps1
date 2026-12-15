# Serveur local pour ouvrir Koolab sur le téléphone (même Wi-Fi que le PC).
# Lancer :  powershell -ExecutionPolicy Bypass -File serve.ps1
param([int]$Port = 8080, [string]$Page = 'index.html')

$root = $PSScriptRoot
$ip = (Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.InterfaceAlias -like 'Wi-Fi*' -and $_.IPAddress -notlike '169.254*' } | Select-Object -First 1).IPAddress
$listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Any, $Port)
$listener.Start()
Write-Host "Koolab est servi. Sur le telephone, ouvre : http://${ip}:$Port/"
Write-Host "Ctrl+C pour arreter."

$types = @{ '.html'='text/html; charset=utf-8'; '.js'='application/javascript'; '.css'='text/css'; '.json'='application/json'; '.png'='image/png'; '.jpg'='image/jpeg'; '.svg'='image/svg+xml'; '.webmanifest'='application/manifest+json' }

while ($true) {
  $client = $listener.AcceptTcpClient()
  try {
    $stream = $client.GetStream()
    $reader = [System.IO.StreamReader]::new($stream)
    $line = $reader.ReadLine()
    while (($h = $reader.ReadLine()) -ne '' -and $h -ne $null) {}
    $path = '/'
    if ($line -match '^\w+ (\S+)') { $path = [Uri]::UnescapeDataString(($Matches[1] -split '\?')[0]) }
    if ($path -eq '/') { $path = '/' + $Page }
    $file = Join-Path $root ($path.TrimStart('/'))
    $full = [System.IO.Path]::GetFullPath($file)
    if ($full.StartsWith($root) -and (Test-Path $full -PathType Leaf) -and $full -notlike '*.sql' -and $full -notlike '*.pdf' -and $full -notlike '*.ps1') {
      $body = [System.IO.File]::ReadAllBytes($full)
      $ct = $types[[System.IO.Path]::GetExtension($full).ToLower()]; if (-not $ct) { $ct = 'application/octet-stream' }
      $status = '200 OK'
    } else {
      $body = [System.Text.Encoding]::UTF8.GetBytes('Introuvable'); $ct = 'text/plain; charset=utf-8'; $status = '404 Not Found'
    }
    $head = [System.Text.Encoding]::ASCII.GetBytes("HTTP/1.1 $status`r`nContent-Type: $ct`r`nContent-Length: $($body.Length)`r`nCache-Control: no-store`r`nConnection: close`r`n`r`n")
    $stream.Write($head, 0, $head.Length); $stream.Write($body, 0, $body.Length); $stream.Flush()
    Write-Host "$status $path"
  } catch { } finally { $client.Close() }
}
