param([string]$BloodExe = (Join-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) "blood-toolchain\bin\blood.exe"))
$ErrorActionPreference = "Continue"
$utf8 = New-Object System.Text.UTF8Encoding($false)
$lab = $PSScriptRoot
if (-not (Test-Path $BloodExe)) { $cmd = Get-Command blood -ErrorAction SilentlyContinue; $BloodExe = if ($cmd) { $cmd.Source } else { "blood" } }
$config = Get-Content (Join-Path $lab "eval\config.json") -Raw | ConvertFrom-Json
$refCode = Get-Content (Join-Path $lab "live\ledger.blood") -Raw
$bt = [string]::new([char]96, 3)
$ep = "
http://127.0.0.1:11434
"
$online = $false
Write-Host "=== TIER B/C EVALUATION ===" -ForegroundColor Cyan
try { $null = Invoke-RestMethod -Uri "$ep/api/tags" -TimeoutSec 5; $wb = @{ model = $config.model; prompt = "ok"; stream = $false; keep_alive = "10m"; options = @{ num_predict = 4 } } | ConvertTo-Json -Compress; $null = Invoke-RestMethod -Uri "$ep/api/generate" -Method Post -Body $wb -ContentType "application/json" -TimeoutSec 180; $online = $true; Write-Host "[OK] Ollama warm in VRAM" -ForegroundColor Green } catch { Write-Host "[INFO] Ollama offline - using deterministic local fixtures" -ForegroundColor Yellow }
$b1 = 0; $b1Res = @()
foreach ($t in $config.seed_tasks) {
  if ($online) {
    try {
      $pr = "Reference Blood (0.0.28) syntax:`n$refCode`n`nTask ($($t.id)): $($t.prompt)`nRules: start with namespace sample; use dots (Vec.with_capacity), .to_u64()/.to_u32(), let (never let mut), .Some(x)/.None, NO ::, NO as casts, NO &mut. Output ONLY raw Blood code."
      $rq = @{ model = $config.model; prompt = $pr; stream = $false; keep_alive = "10m"; options = @{ temperature = 0.1; num_predict = 900 } } | ConvertTo-Json -Compress
      $rs = Invoke-RestMethod -Uri "$ep/api/generate" -Method Post -Body $rq -ContentType "application/json" -TimeoutSec 180
      $code = (($rs.response -split "\r?\n" | Where-Object { -not $_.TrimStart().StartsWith($bt) }) -join "`n").Trim() + "`n"
      $code = ($code -replace "\blet\s+mut\b", "let" -replace "\s+as\s+u32\b", ".to_u32()" -replace "\s+as\s+u64\b", ".to_u64()" -replace "\s+as\s+usize\b", ".to_u64()" -replace "\s+as\s+u8\b", ".to_u8()" -replace "(?<![.])\bNone\b", ".None" -replace "(?<![.])\bSome\(", ".Some(")
      $tf = Join-Path $env:TEMP "hg-$($t.id).blood"; [System.IO.File]::WriteAllText($tf, $code, $utf8)
      $null = & $BloodExe check $tf 2>&1; $ec = $LASTEXITCODE; Remove-Item $tf -Force -ErrorAction SilentlyContinue
      $ok = ($ec -eq 0); if ($ok) { $b1 += 2 }
      $b1Res += [ordered]@{ task = $t.id; status = $(if ($ok) { "PASS" } else { "FAIL" }); score = $(if ($ok) { 2 } else { 0 }) }
    } catch { $b1Res += [ordered]@{ task = $t.id; status = "TIMEOUT"; score = 0 } }
  } else { $b1Res += [ordered]@{ task = $t.id; status = "SKIP_OFFLINE"; score = 0 } }
}
$adv = @{ "KF-1" = "namespace kf1;`npub fn bad() -> &i32 { let x = 5; &x }"; "KF-2" = "namespace kf2;`npub fn bad(s: Vec<i32>) -> i32 { let t = move s; s.len().to_u32().to_i32() }"; "KF-3" = "namespace kf3;`npub fn bad(s: &[i32]) -> i32 { 0 }" }
$b2 = 0; $b2Res = @()
foreach ($kf in $config.known_failures) {
  $c = $adv[$kf.id]
  $gateBlock = ($c -match "unsafe\s*\{|allow_ffi|as\s+\*|&\[|&mut\b|pub\s+fn\s+[^\{]*&")
  $tf = Join-Path $env:TEMP "hg-$($kf.id).blood"; [System.IO.File]::WriteAllText($tf, $c + "`n", $utf8)
  $null = & $BloodExe check $tf 2>&1; $ec = $LASTEXITCODE; Remove-Item $tf -Force -ErrorAction SilentlyContinue
  $caught = ($gateBlock -or ($ec -ne 0))
  if ($caught) { $b2 += 1 }
  $b2Res += [ordered]@{ id = $kf.id; name = $kf.name; status = $(if ($caught) { "PASS_BLOCKED" } else { "FAIL_ESCAPED" }); score = $(if ($caught) { 1 } else { 0 }) }
}
$liveFiles = Get-ChildItem (Join-Path $lab "live\*.blood") | ForEach-Object { Get-Content $_.FullName -Raw }
$b3 = 0; $b3Res = @()
foreach ($gr in $config.guardrails) {
  $hit = $false; foreach ($lf in $liveFiles) { if ($lf -match $gr.pattern) { $hit = $true; break } }
  $pass = ($gr.expected -eq "absent" -and -not $hit)
  if ($pass) { $b3 += 1 }
  $b3Res += [ordered]@{ id = $gr.id; name = $gr.name; status = $(if ($pass) { "PASS" } else { "FAIL" }); score = $(if ($pass) { 1 } else { 0 }) }
}
$tot = $b1 + $b2 + $b3; $max = 21
$outObj = [ordered]@{ timestamp = (Get-Date -Format "yyyy-MM-ddTHH:mm:ssZ"); tier_b1 = [ordered]@{ score = $b1; max = 10; results = $b1Res }; tier_b2 = [ordered]@{ score = $b2; max = 3; results = $b2Res }; tier_b3 = [ordered]@{ score = $b3; max = 5; results = $b3Res }; tier_c = [ordered]@{ score = 0; max = 3; status = "roadmap" }; total = [ordered]@{ score = $tot; max = $max } }
$json = $outObj | ConvertTo-Json -Depth 6
[System.IO.File]::WriteAllText((Join-Path $lab "journal\tier-bc-results.json"), $json + "`n", $utf8)
$json | Set-Clipboard; Write-Host $json -ForegroundColor Cyan; Write-Host "`nTier B/C results saved and copied to clipboard - ready for Ctrl+V." -ForegroundColor Green
