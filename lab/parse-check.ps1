param([string]$Path)
$tokens = $null
$errs = $null
[System.Management.Automation.Language.Parser]::ParseFile($Path, [ref]$tokens, [ref]$errs) | Out-Null
if ($errs.Count -eq 0) {
    Write-Output "SYNTAX OK: $Path"
} else {
    foreach ($e in $errs) {
        Write-Output ("ERROR line " + $e.Extent.StartLineNumber + ": " + $e.Message)
    }
    exit 1
}
