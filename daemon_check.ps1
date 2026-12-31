# daemon_check.ps1 - find the voice daemon + brain, and read the log's tail.
$ErrorActionPreference = 'SilentlyContinue'

Write-Host '=== 1. Processes matching python / vess / voice_daemon ==='
Get-CimInstance Win32_Process | Where-Object { $_.CommandLine -match 'vess_voice_daemon|vess_console|faster_whisper|memory_store' -or $_.Name -eq 'python.exe' } |
  ForEach-Object { Write-Host ("PID {0} :: {1} :: {2}" -f $_.ProcessId, $_.Name, ($_.CommandLine -replace '\s+',' ')) }

Write-Host ''
Write-Host '=== 2. Anything listening on 8080 (the brain) ==='
Get-NetTCPConnection -LocalPort 8080 -State Listen | ForEach-Object { Write-Host ("{0}:{1} PID {2}" -f $_.LocalAddress, $_.LocalPort, $_.OwningProcess) }

Write-Host ''
Write-Host '=== 3. Strata processes ==='
Get-CimInstance Win32_Process | Where-Object { $_.CommandLine -match 'strata' } |
  ForEach-Object { Write-Host ("PID {0} :: {1} :: RAM_MB {2}" -f $_.ProcessId, $_.Name, [math]::Round($_.WorkingSet64/1MB)) }

Write-Host ''
Write-Host '=== 4. voice-log.jsonl - last 6 lines + mtime ==='
$log = './vess-space\voice-log.jsonl'
if (Test-Path $log) {
  Write-Host ("lastwrite: " + (Get-Item $log).LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss'))
  Get-Content $log -Tail 6 | ForEach-Object { Write-Host $_ }
} else {
  Write-Host 'MISSING: ./vess-space\voice-log.jsonl'
}

Write-Host ''
Write-Host '=== 5. conversation-memory.json mtime ==='
$mem = './vess-space\conversation-memory.json'
if (Test-Path $mem) { Write-Host ("lastwrite: " + (Get-Item $mem).LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss')) } else { Write-Host 'MISSING' }

Write-Host ''
Write-Host '=== 6. Daemon files present? ==='
foreach ($p in @('./vess-space\vess_voice_daemon.py','./vess-space\memory_store.py','./vess-space\vess_console.py','.\CONTINUITY.json')) {
  if (Test-Path $p) { Write-Host ("EXISTS  $p  (" + (Get-Item $p).LastWriteTime.ToString('MM-dd HH:mm') + ")") } else { Write-Host "MISSING $p" }
}

Write-Host ''
Write-Host '=== 7. Wave Link mic-out device visible? (quick sounddevice probe skipped; just note services) ==='
Get-Process | Where-Object { $_.ProcessName -match 'WaveLink|Elgato' } | ForEach-Object { Write-Host ("{0} PID {1}" -f $_.ProcessName, $_.Id) }
