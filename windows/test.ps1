# Starts the real tray app with the mode on, then kills it and checks that the settings come back.
# Changes this computer's real lid and sleep settings while it runs.
$ErrorActionPreference = 'Stop'
$script = Join-Path $PSScriptRoot 'AllInMode.ps1'
$state = Join-Path $env:LOCALAPPDATA 'AllInMode'
$failed = $false

function Get-Values {
    $all = foreach ($s in @('SUB_BUTTONS', 'LIDACTION'), @('SUB_SLEEP', 'STANDBYIDLE')) {
        $hex = [regex]::Matches((powercfg.exe /qh SCHEME_CURRENT $s[0] $s[1] | Out-String), '0x[0-9a-fA-F]{8}')
        $hex[$hex.Count - 2].Value; $hex[$hex.Count - 1].Value
    }
    return $all -join ','
}
function Wait-For([scriptblock]$Condition) {
    foreach ($i in 1..30) { if (& $Condition) { return $true }; Start-Sleep -Seconds 1 }
    return $false
}
function Check([string]$Name, [bool]$Ok) {
    if ($Ok) { Write-Host "ok   $Name" } else { Write-Host "FAIL $Name"; $script:failed = $true }
}

$zero = (@('0x00000000') * 4) -join ','
$before = Get-Values
Write-Host "before: $before"
$app = Start-Process powershell.exe -PassThru -RedirectStandardError "$env:TEMP\allin-err.txt" `
    -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$script`" -On"
Check 'mode turns on' (Wait-For { (Get-Values) -eq $zero })
Start-Sleep -Seconds 12
Check 'tray app keeps running' (-not $app.HasExited)
Check 'mode stays on' ((Get-Values) -eq $zero)
Check 'restore is scheduled for the next sign-in' ([bool](Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\RunOnce' -ErrorAction SilentlyContinue).AllInModeRestore)
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $script -Restore
Check 'sign-in restore leaves a running app alone' ((Get-Values) -eq $zero)
Stop-Process -Id $app.Id -Force -ErrorAction SilentlyContinue
Check 'settings come back after a crash' (Wait-For { (Get-Values) -eq $before -and -not (Test-Path "$state\saved-settings.json") })
Write-Host "after:  $(Get-Values)"
Write-Host '--- app log'; Get-Content "$state\AllInMode.log" -ErrorAction SilentlyContinue
Write-Host '--- app errors'; Get-Content "$env:TEMP\allin-err.txt" -ErrorAction SilentlyContinue
if ($failed) { exit 1 }
