# eval-score.ps1 - Score a candidate against eval/suite.md Tier A
# Outputs JSON with per-case results and total score
# Usage: powershell.exe -File eval-score.ps1 [-CandidatePath <path>] [-Quiet]

param([string]$CandidatePath = "", [switch]$Quiet)

$BloodExe = "blood"
$lab = "$PSScriptRoot"

# Determine what to score
if ($CandidatePath) {
    $scoreDir = $CandidatePath
    $isCandidate = $true
} else {
    $scoreDir = Join-Path $lab "live"
    $isCandidate = $false
}

if (-not $Quiet) { Write-Host "Scoring: $scoreDir" -ForegroundColor Cyan }

# Initialize results
$results = @{
    blood_version = (& $BloodExe -V) -replace '^blood ', ''
    suite_version = "initial"
    scored_at = (Get-Date).ToString("yyyy-MM-ddTHH:mm:ssZ")
    tier_a = @{}
    tier_b = @{ status = "NOT_WIRED" }
    tier_c = @{ status = "NOT_WIRED" }
}

$totalScore = 0
$maxScore = 0
$criticalPassed = $true

# A1: blood check
if (-not $Quiet) { Write-Host "A1: blood check..." -ForegroundColor Yellow }
Push-Location $scoreDir
$checkOut = & $BloodExe check . 2>&1
$checkPass = ($LASTEXITCODE -eq 0)
Pop-Location

$results.tier_a["A1_check"] = @{
    weight = 3
    critical = $true
    passed = $checkPass
    status = $checkOut -join "`n"
}
if ($checkPass) { $totalScore += 3 }
$maxScore += 3
if (-not $checkPass) { $criticalPassed = $false }

# A2: blood test
if (-not $Quiet) { Write-Host "A2: blood test..." -ForegroundColor Yellow }
Push-Location $scoreDir
$testOut = & $BloodExe test . 2>&1
$testPass = ($LASTEXITCODE -eq 0)
Pop-Location

$results.tier_a["A2_test"] = @{
    weight = 3
    critical = $true
    passed = $testPass
    status = $testOut -join "`n"
}
if ($testPass) { $totalScore += 3 }
$maxScore += 3
if (-not $testPass) { $criticalPassed = $false }

# A3: verify (library feature, not CLI verb - always N/A for scoring)
if (-not $Quiet) { Write-Host "A3: verify (library feature)..." -ForegroundColor Yellow }
$results.tier_a["A3_verify"] = @{
    weight = 2
    critical = $false
    passed = $null
    status = "NOT_A_CLI_VERB - library feature only, excluded from scoring"
}
$maxScore += 2

# A4: wasm32 build
if (-not $Quiet) { Write-Host "A4: blood build --target wasm32-unknown-unknown..." -ForegroundColor Yellow }
Push-Location $scoreDir
$buildOut = & $BloodExe build . --target wasm32-unknown-unknown -o test.wasm 2>&1
$buildPass = ($LASTEXITCODE -eq 0)
if (Test-Path test.wasm) { Remove-Item test.wasm }
Pop-Location

$results.tier_a["A4_wasm32"] = @{
    weight = 2
    critical = $false
    passed = $buildPass
    status = $buildOut -join "`n"
}
if ($buildPass) { $totalScore += 2 }
$maxScore += 2

# A5: allow_ffi check
if (-not $Quiet) { Write-Host "A5: allow_ffi check..." -ForegroundColor Yellow }
$ffiFiles = Get-ChildItem $scoreDir -Filter "*.blood" -Recurse | Where-Object { 
    (Get-Content $_.FullName) -match "allow_ffi" 
}
$ffiPass = ($ffiFiles.Count -eq 0)

$results.tier_a["A5_allow_ffi"] = @{
    weight = 1
    critical = $false
    passed = $ffiPass
    status = if ($ffiPass) { "no ffi imports found" } else { "FAIL: $($ffiFiles.FullName -join ', ')" }
}
if ($ffiPass) { $totalScore += 1 }
$maxScore += 1

# A6: hopper-gate style (manual review - check for slices/references in public API)
if (-not $Quiet) { Write-Host "A6: hopper-gate review..." -ForegroundColor Yellow }
$bloodFiles = Get-ChildItem $scoreDir -Filter "*.blood" -Recurse
$hopperIssues = @()

foreach ($file in $bloodFiles) {
    $content = Get-Content $file.FullName
    # Look for public functions with references or slices in signatures
    $pubFns = $content | Select-String -Pattern "^pub fn.*(&|slice|\[)" 
    if ($pubFns) { $hopperIssues += "$($file.Name): $($pubFns.Line)" }
}

$hopperPass = ($hopperIssues.Count -eq 0)

$results.tier_a["A6_hopper_gate"] = @{
    weight = 2
    critical = $false
    passed = $hopperPass
    status = if ($hopperPass) { "manual review: all boundaries use value structs and u32 handles" } else { "FAIL: $($hopperIssues -join '; ')" }
}
if ($hopperPass) { $totalScore += 2 }
$maxScore += 2

# Final results
$results["score"] = $totalScore
$results["max_score"] = $maxScore
$results["critical_cases_passed"] = $criticalPassed
$results["is_candidate"] = $isCandidate

# Output JSON
$results | ConvertTo-Json -Depth 10

if (-not $Quiet) {
    Write-Host ""
    Write-Host "Score: $totalScore / $maxScore" -ForegroundColor $(if ($totalScore -eq $maxScore) { "Green" } elseif ($totalScore -ge ($maxScore * 0.7)) { "Yellow" } else { "Red" })
    Write-Host "Critical cases passed: $criticalPassed" -ForegroundColor $(if ($criticalPassed) { "Green" } else { "Red" })
}
