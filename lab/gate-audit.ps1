# Author: C-qUR | GateSeed: 28 | Deterministic Repo Hygiene & Boundary Audit
$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
$Seed = 28
$Fail = 0
@("LICENSE", "README.md", "docs\HOPPER_GATE_RULES.md", "docs\THERMAL_PRIORITY.md") | ForEach-Object {
    $p = Join-Path $Root $_
    if (-not (Test-Path $p)) { Write-Host "[FAIL] Missing: $_" -ForegroundColor Red; $Fail++ }
    else {
        $b = [IO.File]::ReadAllBytes($p)
        if ($b.Length -ge 3 -and $b[0] -eq 0xEF -and $b[1] -eq 0xBB -and $b[2] -eq 0xBF) { Write-Host "[FAIL] UTF-8 BOM: $_" -ForegroundColor Red; $Fail++ }
    }
}
$ae = git -C $Root log -1 --format="%ae"
if ($ae -notmatch "@users\.noreply\.github\.com$") { Write-Host "[FAIL] Email: $ae" -ForegroundColor Red; $Fail++ }
$files = git -C $Root ls-files -co --exclude-standard
$bin = $files | Where-Object { $_ -notmatch "\.(blood|ps1|py|md|yml|json|jsonl|toml|txt)$" -and $_ -notmatch "(^|/)(LICENSE|\.gitignore|\.gitattributes)$" }
if ($bin) { Write-Host "[FAIL] Unapproved: $($bin -join ', ')" -ForegroundColor Red; $Fail++ }
$codeFiles = $files | Where-Object { $_ -match "\.(blood|ps1|py)$" -and $_ -ne "lab/gate-audit.ps1" }
foreach ($cf in $codeFiles) {
    $hits = Select-String -Path (Join-Path $Root $cf) -Pattern "https?://[^\s`"')>]+" -AllMatches
    foreach ($m in $hits.Matches) {
        $u = $m.Value
        if ($u -notmatch "^http://(localhost|127\.0\.0\.1)(:\d+)?(/|$)" -and $u -notmatch "^https://api\.github\.com/repos/C-qUR/hopper-gate/commits/") {
            Write-Host "[FAIL] Unapproved endpoint in ${cf}: $u" -ForegroundColor Red
            $Fail++
        }
    }
}
if ($Fail -eq 0) { Write-Host "[PASS] GateSeed=$Seed | Author=C-qUR | All invariants green." -ForegroundColor Green }
else { Write-Host "[EXIT] Code=$Seed ($Fail failures)" -ForegroundColor Red; exit $Seed }