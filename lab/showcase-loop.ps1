param([string]$Model = "qwen2.5-coder:7b", [string]$BloodExe = "C:\tools\blood\extracted\bin\blood.exe", [switch]$Promote)
$ErrorActionPreference = "Continue"
$utf8 = [Text.UTF8Encoding]::new($false)
$stg = Join-Path $PSScriptRoot "staging"
$liv = Join-Path $PSScriptRoot "live"
$api = "
http://127.0.0.1:11434/api/generate
"
New-Item -ItemType Directory -Path $stg -Force | Out-Null
Copy-Item (Join-Path $liv "ledger.blood") (Join-Path $stg "ledger.blood") -Force
[IO.File]::WriteAllText((Join-Path $stg "package.blood"), "Package { name: `"ledger_lab`", entry: `"ledger.main`" }`n", $utf8)
$refCode = Get-Content (Join-Path $liv "ledger.blood") -Raw
Write-Host "=== STEP 1: WARMING UP $Model IN VRAM ===" -ForegroundColor Cyan
$wb = @{ model = $Model; prompt = "ok"; stream = $false; keep_alive = "10m"; options = @{ num_predict = 4 } } | ConvertTo-Json -Compress
$null = Invoke-RestMethod -Uri $api -Method Post -Body $wb -ContentType "application/json" -TimeoutSec 180
Write-Host "[OK] Model loaded in VRAM." -ForegroundColor Green
$spec = "Below is a complete, compiling Blood (0.0.28) reference file:`n--- REFERENCE (ledger.blood) ---`n$refCode`n--- END REFERENCE ---`n`nUsing that EXACT Blood syntax (NO :: anywhere, NO let mut, NO &mut, NO `as` casts, mutate indexed elements directly like q.slots[i].heat = 0u8; and pass mut q to functions), write a complete Blood module thermal_queue.blood:`n1. namespace thermal_queue;`n2. @derive(Copy) pub struct SlotId { val: u32, } and @derive(Copy) pub struct TaskSlot { id: u32, heat: u8, active: bool, } and pub struct ThermalQueue { slots: Vec<TaskSlot>, capacity: u32, }`n3. pub fn new(capacity: u32) -> ThermalQueue`n4. pub fn clamp_heat(raw: i32) -> u8 (clamps < 0 to 0u8, > 100 to 100u8, else raw.to_u8())`n5. pub fn push_task(mut q: ThermalQueue, raw_heat: i32) -> Option<SlotId>`n6. pub fn cool_all(mut q: ThermalQueue, delta: u8) -> u32 (mutates q in-place like deactivate in ledger.blood and returns count of active slots cooled; NEVER return q from a mut q function)`n7. pub fn get(q: ThermalQueue, id: SlotId) -> Option<TaskSlot> and pub fn hottest_id(q: ThermalQueue) -> Option<SlotId>`n8. Include 2 test blocks (`"thermal_clamp`" and `"thermal_routing`") using assert, .is_some(), .is_none(), and .get()?. Output ONLY raw Blood code."
$fb = ""; $ok = $false; $bt = [string]::new([char]96, 3)
for ($i = 1; $i -le 3; $i++) {
  Write-Host "`n=== STEP 2 (ATTEMPT $i/3): GENERATING STAGED BLOOD CODE ===" -ForegroundColor Cyan
  $pr = if ($fb) { "$spec`n`nPREVIOUS ATTEMPT FAILED:`n$fb`nFix the error and output ONLY raw Blood code." } else { $spec }
  $rq = @{ model = $Model; prompt = $pr; stream = $false; keep_alive = "10m"; options = @{ temperature = 0.1; num_predict = 1500 } } | ConvertTo-Json -Compress
  $rs = Invoke-RestMethod -Uri $api -Method Post -Body $rq -ContentType "application/json" -TimeoutSec 180
  $code = (($rs.response -split "\r?\n" | Where-Object { -not $_.TrimStart().StartsWith($bt) }) -join "`n").Trim() + "`n"
  $code = ($code -replace "\blet\s+mut\b", "let" -replace "\s+as\s+u32\b", ".to_u32()" -replace "\s+as\s+u64\b", ".to_u64()" -replace "\s+as\s+usize\b", ".to_u64()" -replace "\s+as\s+u8\b", ".to_u8()" -replace "(?<![.])\bNone\b", ".None" -replace "(?<![.])\bSome\(", ".Some(" -replace "(?m)^test\s+([a-zA-Z0-9_]+)\s*\{", "test `"$1`" {")
  $tf = Join-Path $stg "thermal_queue.blood"
  [IO.File]::WriteAllText($tf, $code, $utf8)
  Write-Host "[STAGED] Wrote $tf ($($code.Length) bytes)" -ForegroundColor Gray
  $v = @()
  if ($code -match "\bunsafe\b") { $v += "H10: unsafe forbidden" }
  if ($code -match "allow_ffi") { $v += "H10: allow_ffi forbidden" }
  if ($code -match "as\s+\*") { $v += "H10: raw pointer forbidden" }
  if ($code -match "&mut\b|pub\s+fn\s+[^\{]*&") { $v += "H1: & / &mut reference forbidden (mutate q.slots[i].heat directly)" }
  if ($v.Count -gt 0) { $fb = $v -join "`n"; Write-Host "[BLOCKED BY H1-H10]`n$fb" -ForegroundColor Red; continue }
  Push-Location $stg; $c = (& $BloodExe check . 2>&1 | Out-String).Trim(); $cc = $LASTEXITCODE; $t = (& $BloodExe test . 2>&1 | Out-String).Trim(); $tc = $LASTEXITCODE; Pop-Location
  if ($cc -ne 0 -or $tc -ne 0) { $fb = "blood check ($cc):`n$c`nblood test ($tc):`n$t"; Write-Host "[BLOCKED BY COMPILER/TEST]`n$fb" -ForegroundColor Red; continue }
  Write-Host "[PASS] H1-H10 + blood check + blood test ALL PASSED!" -ForegroundColor Green; $ok = $true; break
}
if (-not $ok) { Write-Host "`n[RESULT] Rejected after 3 attempts; lab/live/ untouched." -ForegroundColor Red; exit 1 }
Write-Host "`n=== STEP 3: RUNNING AUTO-PROMOTE PIPELINE ===" -ForegroundColor Cyan
if ($Promote) { & (Join-Path $PSScriptRoot "auto-promote.ps1") -Confirm -BloodExe $BloodExe } else { & (Join-Path $PSScriptRoot "auto-promote.ps1") -DryRun -BloodExe $BloodExe }
