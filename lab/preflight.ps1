# preflight.ps1 - Validate Blood Lab pipeline before promotion
# Checks: Blood binary, git state, staging/live integrity, gate dry-run
# Usage: powershell.exe -File preflight.ps1

$ErrorActionPreference = "Continue"
$lab = $PSScriptRoot
$BloodExe = "blood"

Write-Host "== Blood Lab Preflight ==" -ForegroundColor Cyan

# 1. Blood binary exists and works
if (-not (Test-Path $BloodExe)) {
    Write-Error "Blood binary not found at $BloodExe"
    exit 1
}
$bloodVer = & $BloodExe -V
Write-Host "[OK] Blood version: $bloodVer" -ForegroundColor Green

# 2. Git HEAD
Set-Location .
$headHash = git rev-parse HEAD
Write-Host "[OK] Git HEAD: $headHash" -ForegroundColor Green

# 3. Staging and live directories exist
if (-not (Test-Path (Join-Path $lab "staging"))) {
    Write-Error "staging/ directory missing"
    exit 1
}
if (-not (Test-Path (Join-Path $lab "live"))) {
    Write-Error "live/ directory missing"
    exit 1
}
Write-Host "[OK] staging/ and live/ exist" -ForegroundColor Green

# 4. Dry-run gates on staging (if package.blood exists)
$stagingPkg = Join-Path $lab "staging\package.blood"
if (Test-Path $stagingPkg) {
    Write-Host "== Gate dry-run on staging ==" -ForegroundColor Cyan
    Push-Location (Join-Path $lab "staging")
    
    Write-Host "  blood check..." -ForegroundColor Gray
    $checkOut = & $BloodExe check . 2>&1
    if ($LASTEXITCODE -eq 0) { Write-Host "  [OK] check passed" -ForegroundColor Green }
    else { Write-Host "  [FAIL] check failed: $checkOut" -ForegroundColor Red }
    
    Write-Host "  blood test..." -ForegroundColor Gray
    $testOut = & $BloodExe test . 2>&1
    if ($LASTEXITCODE -eq 0) { Write-Host "  [OK] test passed" -ForegroundColor Green }
    else { Write-Host "  [FAIL] test failed: $testOut" -ForegroundColor Red }
    
    Write-Host "  blood lint..." -ForegroundColor Gray
    # Use --json to get structured output; exit code 0 = no errors, warnings ok
    $lintJson = & $BloodExe lint . --json 2>$null
    $lintResult = $lintJson | ConvertFrom-Json
    if ($lintResult.errors -eq 0) { 
        Write-Host "  [OK] lint passed (errors: $($lintResult.errors), warnings: $($lintResult.warnings))" -ForegroundColor Green 
    } else { 
        Write-Host "  [FAIL] lint failed (errors: $($lintResult.errors))" -ForegroundColor Red 
    }
    
    Pop-Location
} else {
    Write-Host "[WARN] No package.blood in staging/ - skipping gate dry-run" -ForegroundColor Yellow
}

# 5. Journal exists and is readable
$journalPath = Join-Path $lab "journal\mutations.jsonl"
if (Test-Path $journalPath) {
    $journalLines = (Get-Content $journalPath).Count
    Write-Host "[OK] mutations.jsonl has $journalLines entries" -ForegroundColor Green
} else {
    Write-Host "[WARN] mutations.jsonl missing" -ForegroundColor Yellow
}

# 6. Baseline.json exists (populated or placeholder)
$baselinePath = Join-Path $lab "journal\baseline.json"
if (Test-Path $baselinePath) {
    $baseline = Get-Content $baselinePath | ConvertFrom-Json
    if ($null -eq $baseline.score) {
        Write-Host "[WARN] baseline.json score is null (placeholder)" -ForegroundColor Yellow
    } else {
        Write-Host "[OK] baseline.json score: $($baseline.score)" -ForegroundColor Green
    }
} else {
    Write-Host "[FAIL] baseline.json missing" -ForegroundColor Red
}

Write-Host ""
Write-Host "== Preflight complete ==" -ForegroundColor Cyan
Write-Host "Ready to run promote.ps1" -ForegroundColor Gray
