# Author: C-qUR | Hopper A-0 Opcode Dispatcher (GateSeed: 28)
param([ValidateSet("AUDIT","STATUS")][string]$Op = "STATUS")
$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
switch ($Op) {
    "AUDIT"  { & (Join-Path $Root "lab\gate-audit.ps1") }
    "STATUS" {
        $sha = (git -C $Root rev-parse --short HEAD).Trim()
        # Auditable read-only GitHub Actions check-runs endpoint (allowlisted in lab/gate-audit.ps1)
        $uri = "https://api.github.com/repos/C-qUR/hopper-gate/commits/$sha/check-runs"
        $r = Invoke-RestMethod -Uri $uri -Headers @{ "User-Agent" = "C-qUR-A0" }
        $res = ($r.check_runs | ForEach-Object { "[$(($(if ($_.conclusion) { $_.conclusion } else { $_.status })).ToUpper())] $($_.name) ($sha)" }) -join "`r`n"
        Write-Host $res -ForegroundColor Green
    }
}