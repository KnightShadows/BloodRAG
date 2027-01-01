param(
    [string]$Exe = ".\blood_rag.exe",
    [int[]]$Sizes = @(100, 1000, 10000)
)
$ErrorActionPreference = "Stop"
$root = Join-Path $env:TEMP "blood_rag_bench"
Write-Host "Build: blood build blood_rag.main -o blood_rag.exe --offline"
Write-Host "Machine: $env:NUMBER_OF_PROCESSORS logical CPUs | OS: $([System.Environment]::OSVersion.VersionString)"
Write-Host "File template: ~150 bytes synthetic Markdown (1 chunk per file)"
Write-Host ""

foreach ($n in $Sizes) {
    $dir = Join-Path $root "n$n"
    $idx = Join-Path $root "idx_$n.json"
    Remove-Item -Recurse -Force $dir, $idx, "$idx.tasks.json" -ErrorAction SilentlyContinue
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    1..$n | ForEach-Object {
        [System.IO.File]::WriteAllText(
            (Join-Path $dir "doc_$_.md"),
            "# Document $_`nBenchmark file $_ covering Blood algebraic effects, BM25 ranking, incremental updates, and MCP stdio servers.`nUnique key: key_$_."
        )
    }
    $dp = $dir -replace '\\', '/'
    $mIndex = @(
        '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-11-25","capabilities":{},"clientInfo":{"name":"bench","version":"0.2.0"}}}'
        '{"jsonrpc":"2.0","method":"notifications/initialized"}'
        ('{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"rag_index_path","arguments":{"path":"' + $dp + '","max_files":' + $n + '}}}')
    ) -join "`n"
    $mSearch = @(
        '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-11-25","capabilities":{},"clientInfo":{"name":"bench","version":"0.2.0"}}}'
        '{"jsonrpc":"2.0","method":"notifications/initialized"}'
        ('{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"rag_search","arguments":{"query":"algebraic effects key_' + [int]($n/2) + '","top_k":5}}}')
    ) -join "`n"

    $sw1 = [System.Diagnostics.Stopwatch]::StartNew()
    $null = $mIndex | & $Exe --index $idx
    $sw1.Stop()

    $sw2 = [System.Diagnostics.Stopwatch]::StartNew()
    $null = $mIndex | & $Exe --index $idx
    $sw2.Stop()

    $sw3 = [System.Diagnostics.Stopwatch]::StartNew()
    $null = $mSearch | & $Exe --index $idx
    $sw3.Stop()

    $sizeMb = [Math]::Round((Get-Item $idx).Length / 1MB, 2)
    Write-Host "N=$n | cold=$($sw1.ElapsedMilliseconds)ms | unchanged=$($sw2.ElapsedMilliseconds)ms | load+search=$($sw3.ElapsedMilliseconds)ms | index=${sizeMb}MB"
    Remove-Item -Recurse -Force $dir, $idx, "$idx.tasks.json" -ErrorAction SilentlyContinue
}
