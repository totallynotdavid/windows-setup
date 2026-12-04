# Windows PowerShell 5.1 turns the stderr of a native command into a terminating
# error when the caller redirects it and the preference is Stop, so a warning
# would end the run. Callers judge the command by $LASTEXITCODE.
function Invoke-Native {
    param([string]$Command, [string[]]$Arguments)

    $ErrorActionPreference = 'Continue'
    & $Command @Arguments
}
