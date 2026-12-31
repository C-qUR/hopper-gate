$ErrorActionPreference = 'SilentlyContinue'
Write-Output '=== SHUTDOWN / RESTART / CRASH EVENTS (last 30 days) ==='
Get-WinEvent -FilterHashtable @{LogName='System'; StartTime=(Get-Date).AddDays(-30)} |
  Where-Object { $_.Id -in 41,1001,1074,6008,6006 } |
  ForEach-Object {
    $msg = ($_.Message -replace '\r?\n',' ')
    if ($msg.Length -gt 260) { $msg = $msg.Substring(0,260) }
    Write-Output ("{0} | ID={1} | {2} | {3}" -f $_.TimeCreated, $_.Id, $_.ProviderName, $msg)
  }

Write-Output ''
Write-Output '=== LAST BOOT TIME / UPTIME ==='
$os = Get-CimInstance Win32_OperatingSystem
Write-Output ("LastBoot: {0}" -f $os.LastBootUpTime)
Write-Output ("Now:      {0}" -f (Get-Date))

Write-Output ''
Write-Output '=== HOSTNAME NOW ==='
Write-Output $env:COMPUTERNAME
