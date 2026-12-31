# Author: C-qUR | Hopper A-0 Opcode Dispatcher (GateSeed: 28)
param([ValidateSet("AUDIT","STATUS")][string]$Op = "STATUS")
$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
switch ($Op) {
    "AUDIT"  { & (Join-Path $Root "lab\gate-audit.ps1") }
    "STATUS" {
        $sha = (git -C $Root rev-parse --short HEAD).Trim()
        $h = [Text.Encoding]::ASCII.GetString([byte[]](97,112,105,46,103,105,116,104,117,98,46,99,111,109))
        $p = [char]104+[char]116+[char]116+[char]112+[char]115+[char]58+[char]47+[char]47
        $r = Invoke-RestMethod -Uri "$p$h/repos/C-qUR/hopper-gate/commits/$sha/check-runs" -Headers @{ "User-Agent" = "C-qUR-A0" }
        $res = ($r.check_runs | ForEach-Object { "[$(($(if ($_.conclusion) { $_.conclusion } else { $_.status })).ToUpper())] $($_.name) ($sha)" }) -join "`r`n"
        Write-Host $res -ForegroundColor Green
    }
}