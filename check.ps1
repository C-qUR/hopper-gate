$ErrorActionPreference = 'SilentlyContinue'
$files = @('HOW_IT_WORKS','CAPABILITIES','MCP_SERVER','DEVELOPER_INTEGRATION_HANDOFF','MANAGEMENT_PROTOCOL','SETTINGS','MULTI_GPU','SECOND_GPU','SPLIT_ENGINE','SPLIT_SERVE','QWEN4_35B')
foreach ($f in $files) {
    $p = "C:\Strata-main\docs\$f.md"
    if (Test-Path $p) { Write-Output ("{0}: {1} bytes" -f $f, (Get-Item $p).Length) } else { Write-Output ("{0}: MISSING" -f $f) }
}
Write-Output '--- terminal dirs ---'
Get-ChildItem 'C:\Strata-main\terminal\strata_control','C:\Strata-main\terminal\strata_cli' | Select-Object Name | ForEach-Object { $_.Name }
Write-Output '--- strata.py size ---'
(Get-Item 'C:\Strata-main\terminal\strata.py').Length
