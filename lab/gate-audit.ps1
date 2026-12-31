# Author: C-qUR | GateSeed: 28 | Deterministic Repo Hygiene & Boundary Audit
$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
$Seed = 28
$Fail = 0
@("LICENSE", "README.md", "CITATION.cff", "AGENTS.md", "docs\HOPPER_GATE_RULES.md", "docs\THERMAL_PRIORITY.md", ".well-known\security.txt") | ForEach-Object {
    $p = Join-Path $Root $_
    if (-not (Test-Path $p)) { Write-Host "[FAIL] Missing: $_" -ForegroundColor Red; $Fail++ }
    else {
        $b = [IO.File]::ReadAllBytes($p)
        if ($b.Length -ge 3 -and $b[0] -eq 0xEF -and $b[1] -eq 0xBB -and $b[2] -eq 0xBF) { Write-Host "[FAIL] UTF-8 BOM: $_" -ForegroundColor Red; $Fail++ }
    }
}
$expectedSpecSha = "4e809a5b242f8d0ec1f7d0420f3c8b81b95e6e012e765ac92cdbdf3c2dec1701"
$specPath = Join-Path $Root "lab\CORE_SPEC.md"
if (-not (Test-Path $specPath)) {
    Write-Host "[FAIL] Missing frozen anchor: lab/CORE_SPEC.md" -ForegroundColor Red
    $Fail++
} else {
    $specNorm = ([IO.File]::ReadAllText($specPath, [Text.Encoding]::UTF8) -replace "`r`n", "`n")
    $specSha = ([BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash([Text.Encoding]::UTF8.GetBytes($specNorm))) -replace "-", "").ToLowerInvariant()
    if ($specSha -ne $expectedSpecSha) {
        Write-Host "[FAIL] Frozen anchor lab/CORE_SPEC.md SHA-256 mismatch: $specSha" -ForegroundColor Red
        $Fail++
    }
}
$secTxt = Join-Path $Root ".well-known\security.txt"
if ((Test-Path $secTxt) -and ([IO.File]::ReadAllText($secTxt, [Text.Encoding]::UTF8) -notmatch "X-Canary-Token:\s*dGhlIGNha2UgaXMgYSBsaWU=")) {
    Write-Host "[FAIL] Canary header missing or altered in .well-known/security.txt" -ForegroundColor Red
    $Fail++
}
$ae = git -C $Root log -1 --format="%ae"
if ($ae -notmatch "@users\.noreply\.github\.com$") { Write-Host "[FAIL] Email: $ae" -ForegroundColor Red; $Fail++ }
$files = git -C $Root ls-files -co --exclude-standard
$bin = $files | Where-Object { $_ -notmatch "\.(blood|ps1|py|md|yml|json|jsonl|toml|txt|cff)$" -and $_ -notmatch "(^|/)(LICENSE|\.gitignore|\.gitattributes)$" }
if ($bin) { Write-Host "[FAIL] Unapproved: $($bin -join ', ')" -ForegroundColor Red; $Fail++ }
$codeFiles = $files | Where-Object { $_ -match "\.(blood|ps1|py)$" -and $_ -ne "lab/gate-audit.ps1" }
foreach ($cf in $codeFiles) {
    $hits = Select-String -Path (Join-Path $Root $cf) -Pattern "https?://[^\s`"')>]+" -AllMatches
    foreach ($m in $hits.Matches) {
        $u = $m.Value
        if ($u -notmatch "^http://(localhost|127\.0\.0\.1)(:(\d+|\{[A-Za-z0-9_.]+\}))?(/|$)" -and $u -notmatch "^https://api\.github\.com/repos/C-qUR/hopper-gate/commits/") {
            Write-Host "[FAIL] Unapproved endpoint in ${cf}: $u" -ForegroundColor Red
            $Fail++
        }
    }
}
$govFiles = $files | Where-Object { $_ -ne "lab/gate-audit.ps1" }
foreach ($gf in $govFiles) {
    $badGov = Select-String -Path (Join-Path $Root $gf) -Pattern "(allowedDirectories:\s*UNRESTRICTED|blockedCommands:\s*CLEARED|You are \*\*?Vess|greet as Vess)" -CaseSensitive:$false
    if ($badGov) {
        Write-Host "[FAIL] Prohibited persona or unbounded-access directive in ${gf}:$($badGov[0].LineNumber)" -ForegroundColor Red
        $Fail++
    }
}
if ($Fail -eq 0) { Write-Host "[PASS] GateSeed=$Seed | Author=C-qUR | All invariants green." -ForegroundColor Green }
else { Write-Host "[EXIT] Code=$Seed ($Fail failures)" -ForegroundColor Red; exit $Seed }