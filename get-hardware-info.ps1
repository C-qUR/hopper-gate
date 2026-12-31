function Get-MachineInfo {
    param([string]$Name, [string]$Target)
    
    Write-Host "`n=== $Name ===" -ForegroundColor Cyan
    
    $psCmd = 'Write-Host "CPU:"; (Get-CimInstance Win32_Processor).Name; Write-Host "Cores:"; (Get-CimInstance Win32_Processor).NumberOfCores; Write-Host "Threads:"; (Get-CimInstance Win32_Processor).NumberOfLogicalProcessors; Write-Host "RAM_GB:"; [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory/1GB,1); Write-Host "GPU:"; (Get-CimInstance Win32_VideoController).Name; Write-Host "GPU_VRAM_GB:"; [math]::Round((Get-CimInstance Win32_VideoController).AdapterRAM/1GB,1); Write-Host "OS:"; (Get-CimInstance Win32_OperatingSystem).Caption'
    
    } else {
        powershell -NoProfile -Command $psCmd
    }
}

Get-MachineInfo "VESS (Worker 1 - Local)" "local"
