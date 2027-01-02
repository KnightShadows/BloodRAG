param(
    [string]$Exe = ".\blood_rag.exe",
    [string]$TargetDir = ".\.blood-src\pkg\mcp",
    [string]$Questions = ".\eval\questions_unseen.json"
)
$ErrorActionPreference = "Stop"
if (-not (Test-Path $TargetDir)) {
    Write-Error "Target directory not found: $TargetDir"
    exit 1
}
$idx = Join-Path $env:TEMP "blood_rag_eval_unseen.json"
Remove-Item -Force $idx, "$idx.lock", "$idx.tasks.json" -ErrorAction SilentlyContinue

$dir = (Resolve-Path $TargetDir).Path -replace '\\', '/'
$indexMsgs = @(
    '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-11-25","capabilities":{},"clientInfo":{"name":"eval","version":"0.3.0"}}}'
    '{"jsonrpc":"2.0","method":"notifications/initialized"}'
    ('{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"rag_index_path","arguments":{"path":"' + $dir + '","max_files":500}}}')
) -join "`n"
$idxOut = $indexMsgs | & $Exe --index $idx
$idxResp = ($idxOut | Select-Object -Last 1 | ConvertFrom-Json).result.content[0].text | ConvertFrom-Json
Write-Host "Indexed $($idxResp.files_indexed) files ($($idxResp.chunks_indexed) chunks) from $TargetDir"

$qs = Get-Content $Questions -Raw | ConvertFrom-Json
$lines = @(
    '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-11-25","capabilities":{},"clientInfo":{"name":"eval","version":"0.3.0"}}}'
    '{"jsonrpc":"2.0","method":"notifications/initialized"}'
)
$id = 2
foreach ($item in $qs) {
    $qJson = $item.q | ConvertTo-Json -Compress
    $lines += '{"jsonrpc":"2.0","id":' + $id + ',"method":"tools/call","params":{"name":"rag_search","arguments":{"query":' + $qJson + ',"top_k":5}}}'
    $id++
}
$outLines = ($lines -join "`n") | & $Exe --index $idx

$top1 = 0
$top5 = 0
$misses = @()
for ($i = 0; $i -lt $qs.Count; $i++) {
    $expected = $qs[$i].expected -replace '\\', '/'
    $respLine = $outLines[$i + 1]
    $resp = $respLine | ConvertFrom-Json
    $payload = $resp.result.content[0].text | ConvertFrom-Json
    $sources = @($payload.hits | ForEach-Object { ($_.source -replace '\\', '/') })
    $foundTop1 = ($sources.Count -gt 0 -and $sources[0].EndsWith($expected))
    $foundTop5 = ($sources | Where-Object { $_.EndsWith($expected) }).Count -gt 0
    if ($foundTop1) { $top1++ }
    if ($foundTop5) { $top5++ } else { $misses += "$($qs[$i].q) -> expected $expected, got $($sources -join ', ')" }
}

$p1 = [Math]::Round(100.0 * $top1 / $qs.Count, 1)
$p5 = [Math]::Round(100.0 * $top5 / $qs.Count, 1)
Write-Host "Evaluated $($qs.Count) unseen questions:"
Write-Host "  Top-1: $top1 / $($qs.Count) ($p1%)"
Write-Host "  Top-5: $top5 / $($qs.Count) ($p5%)"
if ($misses.Count -gt 0) {
    Write-Host "Misses:"
    $misses | ForEach-Object { Write-Host "  - $_" }
}
Remove-Item -Force $idx, "$idx.lock", "$idx.tasks.json" -ErrorAction SilentlyContinue
