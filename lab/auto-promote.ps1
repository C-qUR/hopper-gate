param(
    [switch]$DryRun,
    [switch]$Confirm,
    [string]$BloodExe = ""
)

$ErrorActionPreference = "Stop"
$lab = $PSScriptRoot
if (-not $BloodExe) { $cmd = Get-Command blood -ErrorAction SilentlyContinue; $BloodExe = if ($cmd) { $cmd.Source } else { "blood" } }

Write-Host "=== AUTO-PROMOTE PIPELINE ===" -ForegroundColor Cyan

# STEP 1: Preflight checks
Write-Host "`nSTEP 1: Preflight checks" -ForegroundColor Yellow
if (-not (Test-Path $BloodExe)) {
    Write-Error "Blood binary not found at $BloodExe"
    exit 1
}
$bloodVer = & $BloodExe -V
Write-Host "Blood version: $bloodVer" -ForegroundColor Green

# STEP 2: Score staging candidate (Tier A only)
Write-Host "`nSTEP 2: Score staging candidate" -ForegroundColor Yellow
$stagingPkg = Join-Path $lab "staging\package.blood"
if (-not (Test-Path $stagingPkg)) {
    Write-Host "No package.blood in staging/ - skipping Tier A scoring" -ForegroundColor Yellow
    $candidateScore = 0
    $candidateCritical = $false
} else {
    Push-Location (Join-Path $lab "staging")
    
    # Gate A1: blood check (CRITICAL)
    Write-Host "  Gate A1: blood check..." -ForegroundColor Gray
    $checkOut = & $BloodExe check . 2>&1
    $checkExit = $LASTEXITCODE
    $a1Pass = ($checkExit -eq 0)
    if ($a1Pass) { Write-Host "  [PASS] blood check" -ForegroundColor Green } else { Write-Host "  [FAIL] blood check" -ForegroundColor Red }
    
    # Gate A2: blood test (CRITICAL)
    Write-Host "  Gate A2: blood test..." -ForegroundColor Gray
    $testOut = & $BloodExe test . 2>&1
    $testExit = $LASTEXITCODE
    $a2Pass = ($testExit -eq 0)
    if ($a2Pass) { Write-Host "  [PASS] blood test" -ForegroundColor Green } else { Write-Host "  [FAIL] blood test" -ForegroundColor Red }
    
    # Gate A3: blood lint (WARNING-TOLERANT - option b)
    Write-Host "  Gate A3: blood lint..." -ForegroundColor Gray
    $ErrorActionPreference = "Continue"; $lintOut = & $BloodExe lint . 2>&1; $ErrorActionPreference = "Stop"
    $lintExit = $LASTEXITCODE
    # Treat warnings as passing; only exit code 2+ (errors) fails
    $a3Pass = ($lintExit -lt 2)
    if ($a3Pass) { 
        Write-Host "  [PASS] blood lint (warnings tolerated)" -ForegroundColor Green 
    } else { 
        Write-Host "  [FAIL] blood lint" -ForegroundColor Red 
    }
    
    Pop-Location
    
    # Score: A1=3, A2=3, A3=2 (total 8 for Tier A core gates)
    $candidateScore = 0
    if ($a1Pass) { $candidateScore += 3 }
    if ($a2Pass) { $candidateScore += 3 }
    if ($a3Pass) { $candidateScore += 2 }
    
    # Critical gates: check + test must both pass
    $candidateCritical = ($a1Pass -and $a2Pass)
}

Write-Host "Candidate score: $candidateScore / 8" -ForegroundColor $(if ($candidateCritical) { "Green" } else { "Red" })
Write-Host "Critical passed: $candidateCritical" -ForegroundColor $(if ($candidateCritical) { "Green" } else { "Red" })

# STEP 3: Load baseline
Write-Host "`nSTEP 3: Load baseline" -ForegroundColor Yellow
$baselinePath = Join-Path $lab "journal\baseline.json"
if (-not (Test-Path $baselinePath)) {
    Write-Error "baseline.json not found"
    exit 1
}
$baseline = Get-Content $baselinePath | ConvertFrom-Json
$baselineScore = $baseline.score
$baselineCritical = $baseline.critical_cases_passed
Write-Host "Baseline: $baselineScore / 8" -ForegroundColor Gray

# STEP 4: Promotion decision
Write-Host "`nSTEP 4: Promotion decision" -ForegroundColor Yellow
if (-not $candidateCritical) {
    Write-Host "[BLOCKED] Critical gates failed - cannot promote" -ForegroundColor Red
    exit 1
}
if ($candidateScore -lt $baselineScore) {
    Write-Host "[BLOCKED] Candidate score ($candidateScore) < Baseline ($baselineScore)" -ForegroundColor Red
    exit 1
}

Write-Host "[OK] Candidate >= Baseline AND critical passed" -ForegroundColor Green

if ($DryRun) {
    Write-Host "[DRY RUN] Would promote - aborting" -ForegroundColor Yellow
    exit 0
}

if (-not $Confirm) {
    Write-Host "[BLOCKED] Promotion requires -Confirm flag" -ForegroundColor Red
    Write-Host "Run: powershell.exe -File auto-promote.ps1 -Confirm" -ForegroundColor Gray
    exit 1
}

# STEP 5: Promote to live/
Write-Host "`nSTEP 5: Promote to live/" -ForegroundColor Yellow
Copy-Item -Path (Join-Path $lab "staging\*") -Destination (Join-Path $lab "live\") -Recurse -Force
Write-Host "Copied files to live/" -ForegroundColor Green

# STEP 6: Update baseline
Write-Host "`nSTEP 6: Update baseline" -ForegroundColor Yellow
$baseline.score = $candidateScore
$baseline.critical_cases_passed = $true
$baseline | ConvertTo-Json -Depth 10 | Set-Content $baselinePath
Write-Host "Updated baseline.json" -ForegroundColor Green

# STEP 7: Commit promotion
Write-Host "`nSTEP 7: Commit promotion" -ForegroundColor Yellow
Set-Location .
git add lab/live/ lab/journal/baseline.json
$commitMsg = "promote: auto-promoted candidate (score $candidateScore/8)"
git commit -m $commitMsg
$commitHash = git rev-parse HEAD
Write-Host "Committed: $commitHash" -ForegroundColor Green

# STEP 8: Log to mutations.jsonl
Write-Host "`nSTEP 8: Log to mutations.jsonl" -ForegroundColor Yellow
$journalPath = Join-Path $lab "journal\mutations.jsonl"
$entry = @{
    timestamp = (Get-Date -Format "yyyy-MM-ddTHH:mm:ssZ")
    action = "promote"
    commit = $commitHash
    score = $candidateScore
    critical_passed = $true
} | ConvertTo-Json -Compress
Add-Content -Path $journalPath -Value $entry
Write-Host "Logged to journal" -ForegroundColor Green

Write-Host "`n=== PROMOTION COMPLETE ===" -ForegroundColor Cyan
