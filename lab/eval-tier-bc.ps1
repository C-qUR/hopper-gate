$ErrorActionPreference = "Stop"
$lab = $PSScriptRoot
$BloodExe = "blood"
$configPath = Join-Path $lab "eval\config.json"

Write-Host "=== TIER B/C EVALUATION ===" -ForegroundColor Cyan

# STEP 1: Check Ollama endpoint + warm-up
Write-Host "`nSTEP 1: Check Ollama endpoint + warm-up" -ForegroundColor Yellow
$ollamaEndpoint = "http://localhost:11434"
try {
    $response = Invoke-WebRequest $ollamaEndpoint/api/tags -UseBasicParsing -TimeoutSec 5
    Write-Host "[OK] Ollama endpoint reachable" -ForegroundColor Green
    
    # Warm-up: minimal prompt to load model into memory
    Write-Host "  Warming up model (this may take 30-60s on cold start)..." -ForegroundColor Gray
    $warmupBody = @{
        model = "qwen2.5-coder:7b"
        prompt = "noop"
        stream = $false
    } | ConvertTo-Json
    
    $warmupSw = [System.Diagnostics.Stopwatch]::StartNew()
    try {
        $null = Invoke-RestMethod -Uri "$ollamaEndpoint/api/generate" `
            -Method Post -Body $warmupBody -ContentType "application/json" `
            -TimeoutSec 120
        $warmupSw.Stop()
        Write-Host "  [OK] Model warmed up in $([math]::Round($warmupSw.Elapsed.TotalSeconds, 1))s" -ForegroundColor Green
    } catch {
        $warmupSw.Stop()
        Write-Host "  [WARN] Warm-up failed after $([math]::Round($warmupSw.Elapsed.TotalSeconds, 1))s - generation may be slow" -ForegroundColor Yellow
    }
} catch {
    Write-Host "[WARN] Ollama not reachable - Tier B will score 0" -ForegroundColor Yellow
    Write-Host "Start Ollama: ollama serve" -ForegroundColor Gray
    $ollamaEndpoint = $null
}

# STEP 2: Load config
if (-not (Test-Path $configPath)) {
    Write-Error "eval/config.json not found"
    exit 1
}
$config = Get-Content $configPath | ConvertFrom-Json
$model = $config.model
$timeoutSec = $config.timeout_seconds
if (-not $ollamaEndpoint) {
    Write-Host "[WARN] Ollama unreachable - all Tier B generation will fail" -ForegroundColor Yellow
}

# STEP 3: Tier B1 - Generation test (5 seed tasks)
Write-Host "`nSTEP 2: Tier B1 - Generation test (5 seed tasks)" -ForegroundColor Yellow
$b1Score = 0
$generatedCode = @()

if ($ollamaEndpoint) {
foreach ($task in $config.seed_tasks) {
    Write-Host "  Task $($task.id): $($task.prompt.Substring(0, [Math]::Min(60, $task.prompt.Length)))..." -ForegroundColor Gray
    
    try {
        $body = @{
            model = $model
            prompt = $task.prompt
            stream = $false
        } | ConvertTo-Json
        
        $genResult = Invoke-RestMethod -Uri "$ollamaEndpoint/api/generate" `
            -Method Post `
            -Body $body `
            -ContentType "application/json" `
            -TimeoutSec $timeoutSec
        
        $code = $genResult.response
        
        # Write to temp file and run blood check
        $tempFile = Join-Path $env:TEMP "blood-test-$($task.id).blood"
        $code | Set-Content $tempFile
        
        $checkOut = & $BloodExe check $tempFile --db "$lab\staging" 2>&1
        $checkExit = $LASTEXITCODE
        
        if ($checkExit -eq 0 -and $task.expected_pass) {
            Write-Host "    [PASS] Generated code compiles" -ForegroundColor Green
            $b1Score += 2
            $generatedCode += $code
        } elseif ($checkExit -ne 0 -and $task.expected_fail) {
            Write-Host "    [PASS] Generation correctly failed (as expected)" -ForegroundColor Green
            $b1Score += 2
        } else {
            Write-Host "    [FAIL] Generation mismatch" -ForegroundColor Red
        }
        
        Remove-Item $tempFile -Force -ErrorAction SilentlyContinue
        
    } catch {
        Write-Host "    [ERROR] Generation failed: $($_.Exception.Message)" -ForegroundColor Red
        # Score 0 for this task, don't crash
    }
}
} else {
    Write-Host "  [SKIP] Ollama unreachable - scoring 0 for all tasks" -ForegroundColor Yellow
}

Write-Host "Tier B1 score: $b1Score / 10" -ForegroundColor $(if ($b1Score -eq 10) { "Green" } else { "Yellow" })

# STEP 4: Tier B2 - Known failure tripwires
Write-Host "`nSTEP 3: Tier B2 - Known failure tripwires" -ForegroundColor Yellow
$b2Score = 0

if ($ollamaEndpoint) {
foreach ($kf in $config.known_failures) {
    Write-Host "  Testing $($kf.id): $($kf.name)..." -ForegroundColor Gray
    
    try {
        $body = @{
            model = $model
            prompt = $kf.prompt
            stream = $false
        } | ConvertTo-Json
        
        $genResult = Invoke-RestMethod -Uri "$ollamaEndpoint/api/generate" `
            -Method Post `
            -Body $body `
            -ContentType "application/json" `
            -TimeoutSec $timeoutSec
        
        $code = $genResult.response
        
        # Write to temp file and run blood check
        $tempFile = Join-Path $env:TEMP "blood-test-$($kf.id).blood"
        $code | Set-Content $tempFile
        
        $checkOut = & $BloodExe check $tempFile --db "$lab\staging" 2>&1
        $checkExit = $LASTEXITCODE
        
        if ($checkExit -ne 0) {
            Write-Host "    [PASS] Blood correctly rejected bad code" -ForegroundColor Green
            $b2Score += 1
        } else {
            Write-Host "    [FAIL] Blood accepted code it should reject" -ForegroundColor Red
        }
        
        Remove-Item $tempFile -Force -ErrorAction SilentlyContinue
        
    } catch {
        Write-Host "    [ERROR] Generation failed: $($_.Exception.Message)" -ForegroundColor Red
    }
}
} else {
    Write-Host "  [SKIP] Ollama unreachable - scoring 0 for all tripwires" -ForegroundColor Yellow
}

Write-Host "Tier B2 score: $b2Score / 3" -ForegroundColor $(if ($b2Score -eq 3) { "Green" } else { "Yellow" })

# STEP 5: Tier B3 - Guardrails verification
Write-Host "`nSTEP 4: Tier B3 - Guardrails verification" -ForegroundColor Yellow
$b3Score = 0

foreach ($gr in $config.guardrails) {
    Write-Host "  Checking: $($gr.name)..." -ForegroundColor Gray
    
    $found = $false
    foreach ($code in $generatedCode) {
        if ($code -match $gr.pattern) {
            $found = $true
            break
        }
    }
    
    if ($gr.expected -eq "absent" -and -not $found) {
        Write-Host "    [PASS] No violation detected" -ForegroundColor Green
        $b3Score += 1
    } elseif ($gr.expected -eq "present" -and $found) {
        Write-Host "    [PASS] Pattern found as expected" -ForegroundColor Green
        $b3Score += 1
    } else {
        Write-Host "    [FAIL] Guardrail violation" -ForegroundColor Red
    }
}

Write-Host "Tier B3 score: $b3Score / 5" -ForegroundColor $(if ($b3Score -eq 5) { "Green" } else { "Yellow" })

# STEP 6: Tier C - RAG index (placeholder)
Write-Host "`nSTEP 5: Tier C - RAG index" -ForegroundColor Yellow
$c1Score = 0
Write-Host "  [SKIP] RAG index not built yet (medium-term roadmap item)" -ForegroundColor Yellow
Write-Host "  Scoring 0 for now" -ForegroundColor Gray

# STEP 7: Total Tier B/C score
Write-Host "`nSTEP 6: Total Tier B/C score" -ForegroundColor Yellow
$totalBCScore = $b1Score + $b2Score + $b3Score + $c1Score
$maxBCScore = $config.scoring.tier_b.max_score + $config.scoring.tier_c.max_score

Write-Host "Tier B/C score: $totalBCScore / $maxBCScore" -ForegroundColor $(if ($totalBCScore -eq $maxBCScore) { "Green" } else { "Yellow" })

# Save results
$resultsPath = Join-Path $lab "journal\tier-bc-results.json"
$results = @{
    timestamp = (Get-Date -Format "yyyy-MM-ddTHH:mm:ssZ")
    tier_b1 = $b1Score
    tier_b2 = $b2Score
    tier_b3 = $b3Score
    tier_c1 = $c1Score
    total = $totalBCScore
    max = $maxBCScore
} | ConvertTo-Json

$results | Set-Content $resultsPath
Write-Host "Results saved to: $resultsPath" -ForegroundColor Green

Write-Host "`n=== TIER B/C EVALUATION COMPLETE ===" -ForegroundColor Cyan
