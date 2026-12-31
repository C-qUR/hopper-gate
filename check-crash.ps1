$ErrorActionPreference = 'SilentlyContinue'

Write-Host "=== UNEXPECTED SHUTDOWNS (Kernel-Power 41) ==="
Get-WinEvent -FilterHashtable @{LogName='System'; Id=41} -MaxEvents 5 |
  ForEach-Object {
    Write-Host ("" + $_.TimeCreated + " | ID " + $_.Id)
    Write-Host $_.Message.Substring(0, [Math]::Min(200, $_.Message.Length))
    Write-Host ""
  }

Write-Host "=== DIRTY SHUTDOWNS (Event 6008) ==="
Get-WinEvent -FilterHashtable @{LogName='System'; Id=6008} -MaxEvents 5 |
  ForEach-Object { Write-Host ("" + $_.TimeCreated + " | ID " + $_.Id) }

Write-Host "=== PLANNED REBOOTS (Event 1074) last 5 ==="
Get-WinEvent -FilterHashtable @{LogName='System'; Id=1074} -MaxEvents 5 |
  ForEach-Object {
    Write-Host ("" + $_.TimeCreated + " | ID " + $_.Id)
    Write-Host $_.Message.Substring(0, [Math]::Min(400, $_.Message.Length))
    Write-Host ""
  }

Write-Host "=== APP ERRORS last 24h ==="
Get-WinEvent -FilterHashtable @{LogName='Application'; Level=1,2; StartTime=(Get-Date).AddHours(-24)} -MaxEvents 10 |
  ForEach-Object { Write-Host ("" + $_.TimeCreated + " | " + $_.ProviderName + " | ID " + $_.Id) }

Write-Host "=== UPTIME ==="
$os = Get-CimInstance Win32_OperatingSystem
Write-Host ("LastBoot: " + $os.LastBootUpTime)
$up = (Get-Date) - $os.LastBootUpTime
Write-Host ("Uptime hours: " + [Math]::Round($up.TotalHours,1))
