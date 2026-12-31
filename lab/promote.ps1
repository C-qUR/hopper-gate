# promote.ps1 â€” Blood Logic Gate Lab promotion gate
# Flow: draft -> deterministic Blood gates -> (eval hooks) -> human OK -> promote to live/
# Nothing is irreversible: promotion is a git commit; rollback = git revert.
#
# Usage:  pwsh -File promote.ps1 -Candidate <name-in-staging>
#
# NOTE: Blood CLI subcommand syntax (check/test/verify) should be confirmed
# against your installed v0.0.25. Adjust the three & $BloodExe calls below if
# the real verbs differ (e.g. `blood build`, `blood lint`).

param(
    [Parameter(Mandatory = $true)]
    [string]$Candidate,
    [string]$BloodExe = "blood"
)

$ErrorActionPreference = "Stop"
$lab     = $PSScriptRoot
$staging = Join-Path $lab "staging"
$live    = Join-Path $lab "live"
$journal = Join-Path $lab "journal\mutations.jsonl"

function Log($status, $detail) {
    [ordered]@{ ts = (Get-Date).ToString("o"); cand = $Candidate; status = $status; detail = $detail } |
        ConvertTo-Json -Compress | Add-Content $journal
}

# --- resolve candidate (must live in staging, never promoted from elsewhere) ---
$src = Join-Path $staging $Candidate
if (-not (Test-Path $src)) { Write-Error "Candidate not found in staging: $Candidate"; exit 1 }
if (-not (Test-Path $BloodExe)) { Write-Error "Blood not found at $BloodExe"; exit 1 }

# --- Gates 1-3: deterministic Blood verification (Tier A) ---
# Blood requires running from the package directory (where package.blood lives)
Push-Location $staging

Write-Host "== Gate 1: blood check ==" -ForegroundColor Cyan
& $BloodExe check .
if ($LASTEXITCODE -ne 0) { Log "reject" "blood check failed"; Pop-Location; exit 1 }

Write-Host "== Gate 2: blood test (property-based, shrinking) ==" -ForegroundColor Cyan
& $BloodExe test .
if ($LASTEXITCODE -ne 0) { Log "reject" "blood test failed"; Pop-Location; exit 1 }

Write-Host "== Gate 3: lint (soundness & style) ==" -ForegroundColor Cyan
& $BloodExe lint .
if ($LASTEXITCODE -ne 0) { Log "reject" "lint failed"; Pop-Location; exit 1 }

Write-Host "== Gate 3b: fuzz (property-based random inputs) ==" -ForegroundColor Cyan
# Fuzz mode requires seeded tests (@seed attribute). Current tests are
# deterministic, so this is informational only. Use --json to avoid stderr noise.
$fuzzJson = & $BloodExe test . --fuzz 100 --json 2>$null
Write-Host "Fuzz result: (informational, not a gate)" -ForegroundColor Gray

Pop-Location

# --- Tier B/C eval hooks (wire to Ollama/Strata here) ---
# Run eval\suite.md Tier B + C, compare against journal\baseline.json.
# Left as a hook so you can plug in your local model runner without guessing.

# --- Human approval (the stable anchor; never automated) ---
$ans = Read-Host "Deterministic gates passed. Promote '$Candidate' to live/? (yes/no)"
if ($ans -ne "yes") { Log "discard" "human declined"; exit 0 }

# --- Promote ---
$dest = Join-Path $live (Split-Path $Candidate -Leaf)
Copy-Item $src $dest -Force
Push-Location $lab
git add -- $dest
git commit -m "promote: $Candidate"
Pop-Location
Log "promoted" "copied to live/ and committed"
Write-Host "Promoted. To undo: git revert the last commit in hopper-gate." -ForegroundColor Green
