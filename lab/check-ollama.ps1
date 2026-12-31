# check-ollama.ps1 - Diagnostic: verify Ollama is serving the Blood Lab model
# Usage: powershell.exe -File check-ollama.ps1 [-Model <name>] [-Timeout <seconds>]

param(
    [string]$Model = "qwen2.5-coder:7b",
    [int]$Timeout = 120
)

$ErrorActionPreference = "Continue"
$configPath = Join-Path $PSScriptRoot "eval\config.json"

Write-Host "=== OLLAMA DIAGNOSTIC ===" -ForegroundColor Cyan

# 1. Check if Ollama is reachable at all
Write-Host "`n[1/4] Endpoint reachability" -ForegroundColor Yellow
$endpoint = "http://localhost:11434"
try {
    $resp = Invoke-WebRequest $endpoint/api/tags -UseBasicParsing -TimeoutSec 5
    Write-Host "  [OK] Ollama is running at $endpoint" -ForegroundColor Green
    $ollamaUp = $true
} catch {
    Write-Host "  [FAIL] Ollama not reachable: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "  Start with: ollama serve" -ForegroundColor Gray
    $ollamaUp = $false
}

# 2. Check if the model is pulled
Write-Host "`n[2/4] Model availability ($Model)" -ForegroundColor Yellow
if ($ollamaUp) {
    try {
        $tagsResp = Invoke-RestMethod $endpoint/api/tags -TimeoutSec 5
        $models = $tagsResp.models | ForEach-Object { $_.name }
        $found = $false
        foreach ($m in $models) {
            if ($m -like "*$($Model.Split(':')[0])*") {
                Write-Host "  [OK] Model found: $m" -ForegroundColor Green
                $found = $true
            }
        }
        if (-not $found) {
            Write-Host "  [FAIL] Model '$Model' not pulled" -ForegroundColor Red
            Write-Host "  Pull with: ollama pull $Model" -ForegroundColor Gray
            Write-Host "  Available models:" -ForegroundColor Gray
            $models | ForEach-Object { Write-Host "    $_" -ForegroundColor Gray }
        }
    } catch {
        Write-Host "  [WARN] Could not list models: $($_.Exception.Message)" -ForegroundColor Yellow
    }
}

# 3. Warm-up timing test (minimal prompt, measure cold-start latency)
Write-Host "`n[3/4] Warm-up timing (cold-start test)" -ForegroundColor Yellow
if ($ollamaUp) {
    $warmupBody = @{
        model  = $Model
        prompt = "Write a Blood function called noop that returns nothing."
        stream = $false
    } | ConvertTo-Json

    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    try {
        $warmupResult = Invoke-RestMethod -Uri "$endpoint/api/generate" `
            -Method Post -Body $warmupBody -ContentType "application/json" `
            -TimeoutSec $Timeout
        $sw.Stop()
        $elapsed = $sw.Elapsed.TotalSeconds
        Write-Host "  [OK] Warm-up completed in $([math]::Round($elapsed, 1))s" -ForegroundColor Green
        if ($elapsed -gt 30) {
            Write-Host "  [NOTE] Cold-start took >30s - this is why generation was timing out" -ForegroundColor Yellow
            Write-Host "  Solution: eval-tier-bc.ps1 now does a warm-up call before scoring" -ForegroundColor Gray
        }
        Write-Host "  Response length: $($warmupResult.response.Length) chars" -ForegroundColor Gray
    } catch {
        $sw.Stop()
        $elapsed = $sw.Elapsed.TotalSeconds
        Write-Host "  [FAIL] Warm-up failed after $([math]::Round($elapsed, 1))s: $($_.Exception.Message)" -ForegroundColor Red
        if ($elapsed -ge $Timeout) {
            Write-Host "  [NOTE] Hit the $Timeout s timeout - model may be too slow for this hardware" -ForegroundColor Yellow
            Write-Host "  Options: use a smaller model (qwen2.5-coder:3b) or raise timeout" -ForegroundColor Gray
        }
    }
}

# 4. Second call timing (should be faster if model is now warm)
Write-Host "`n[4/4] Second call timing (warm latency)" -ForegroundColor Yellow
if ($ollamaUp) {
    $warmBody = @{
        model  = $Model
        prompt = "Write a Blood function that adds two i32 numbers."
        stream = $false
    } | ConvertTo-Json

    $sw2 = [System.Diagnostics.Stopwatch]::StartNew()
    try {
        $result2 = Invoke-RestMethod -Uri "$endpoint/api/generate" `
            -Method Post -Body $warmBody -ContentType "application/json" `
            -TimeoutSec $Timeout
        $sw2.Stop()
        $elapsed2 = $sw2.Elapsed.TotalSeconds
        Write-Host "  [OK] Second call completed in $([math]::Round($elapsed2, 1))s" -ForegroundColor Green
        if ($elapsed2 -lt $elapsed) {
            Write-Host "  [OK] Warm latency is lower - warm-up strategy will work" -ForegroundColor Green
        }
    } catch {
        $sw2.Stop()
        Write-Host "  [FAIL] Second call failed: $($_.Exception.Message)" -ForegroundColor Red
    }
}

Write-Host "`n=== DIAGNOSTIC COMPLETE ===" -ForegroundColor Cyan
Write-Host "If warm-up passed and latency is acceptable, run:" -ForegroundColor Gray
Write-Host "  powershell.exe -File lab\eval-tier-bc.ps1" -ForegroundColor Gray
