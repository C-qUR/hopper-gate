$scripts = Get-ChildItem $PSScriptRoot\*.ps1
foreach ($s in $scripts) {
    $tokens = $null
    $errs = $null
    [System.Management.Automation.Language.Parser]::ParseFile($s.FullName, [ref]$tokens, [ref]$errs) | Out-Null
    if ($errs.Count -eq 0) {
        Write-Output ("OK: " + $s.Name)
    } else {
        foreach ($e in $errs) {
            Write-Output ("ERR " + $s.Name + " line " + $e.Extent.StartLineNumber + ": " + $e.Message)
        }
    }
}
