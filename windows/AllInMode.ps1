# All-in Mode for Windows: a tray switch that keeps a laptop awake with the lid closed,
# so coding agents such as Claude Code, Codex and Grok Build stay reachable from a phone.
#
# Turning on saves the current lid and sleep settings, then sets both to "do nothing".
# The saved settings come back when you switch off, exit, hit the battery floor or reach the
# time limit. If this app is killed, a small watcher restores them; after a power loss,
# a RunOnce entry restores them at the next sign-in.
#
# Works in Windows PowerShell 5.1. Keep this file ASCII: 5.1 misreads UTF-8 without a BOM.
param(
    [switch]$On,  # start with the mode already on
    [switch]$Restore,
    [int]$Watch = 0,
    [switch]$SelfTest,
    [string]$PowerCfg = 'powercfg.exe',
    [string]$StateDir = (Join-Path $env:LOCALAPPDATA 'AllInMode')
)
$ErrorActionPreference = 'Stop'

$BatteryFloor = 15
# Process names of the coding agents shown in the menu. Display only: the mode keeps the whole laptop awake.
$AgentNames = @{
    'claude' = 'Claude'; 'chatgpt' = 'ChatGPT'; 'codex' = 'Codex'
    'cursor' = 'Cursor'; 'cursor-agent' = 'Cursor'; 'grok build' = 'Grok Build'; 'grok' = 'Grok Build'
    'copilot' = 'Copilot'; 'opencode' = 'OpenCode'; 'antigravity' = 'Antigravity'; 'agy' = 'Antigravity'
}
$SavedFile = Join-Path $StateDir 'saved-settings.json'
$LogFile = Join-Path $StateDir 'AllInMode.log'
$RunOnceKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\RunOnce'
$RunOnceName = 'AllInModeRestore'
$MutexName = 'Local\AllInMode'
$Lid = @('SUB_BUTTONS', 'LIDACTION')
$Idle = @('SUB_SLEEP', 'STANDBYIDLE')

function Write-Log([string]$Text) {
    Add-Content -Path $LogFile -Value ('{0} {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Text)
}

function Invoke-PowerCfg([string[]]$Arguments) {
    # Under 'Stop', PowerShell 5.1 turns any stderr output into an exception.
    $ErrorActionPreference = 'Continue'
    $out = & $PowerCfg @Arguments 2>&1 | Out-String
    if ($LASTEXITCODE -ne 0) { throw "powercfg $($Arguments -join ' ') failed: $($out.Trim())" }
    return $out
}

function Get-Scheme {
    $m = [regex]::Match((Invoke-PowerCfg @('/getactivescheme')), '[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}')
    if (-not $m.Success) { throw 'Could not read the active power plan.' }
    return $m.Value
}

# /qh includes hidden settings. Labels are translated, so read the last two hex values: plugged in, battery.
function Get-Setting([string]$Scheme, [string[]]$Setting) {
    $hex = [regex]::Matches((Invoke-PowerCfg (@('/qh', $Scheme) + $Setting)), '0x[0-9a-fA-F]{8}')
    if ($hex.Count -lt 2) { throw "Could not read $($Setting[1])." }
    return @([Convert]::ToInt64($hex[$hex.Count - 2].Value, 16), [Convert]::ToInt64($hex[$hex.Count - 1].Value, 16))
}

function Set-Setting([string]$Scheme, [string[]]$Setting, $PluggedIn, $Battery) {
    [void](Invoke-PowerCfg (@('/setacvalueindex', $Scheme) + $Setting + @("$PluggedIn")))
    [void](Invoke-PowerCfg (@('/setdcvalueindex', $Scheme) + $Setting + @("$Battery")))
}

function Restore-Settings {
    if (-not (Test-Path $SavedFile)) { return }
    $s = Get-Content $SavedFile -Raw | ConvertFrom-Json
    Set-Setting $s.scheme $Lid $s.lidAC $s.lidDC
    Set-Setting $s.scheme $Idle $s.idleAC $s.idleDC
    # Re-apply the plan in use now, which may not be the one that was changed.
    [void](Invoke-PowerCfg @('/setactive', (Get-Scheme)))
    Remove-Item $SavedFile
    Remove-ItemProperty -Path $RunOnceKey -Name $RunOnceName -ErrorAction SilentlyContinue
    Write-Log 'Normal lid and sleep settings restored'
}

function Set-StayAwake {
    $scheme = Get-Scheme
    $l = Get-Setting $scheme $Lid
    $i = Get-Setting $scheme $Idle
    @{ scheme = $scheme; lidAC = $l[0]; lidDC = $l[1]; idleAC = $i[0]; idleDC = $i[1] } |
        ConvertTo-Json | Set-Content $SavedFile
    try {
        Set-Setting $scheme $Lid 0 0
        Set-Setting $scheme $Idle 0 0
        [void](Invoke-PowerCfg @('/setactive', $scheme))
        $check = @(Get-Setting $scheme $Lid) + @(Get-Setting $scheme $Idle)
        if (@($check | Where-Object { $_ -ne 0 }).Count) { throw 'Windows did not accept the settings; a company policy may control them.' }
    } catch {
        $reason = $_.Exception.Message
        try { Restore-Settings } catch { Write-Log "Restore failed: $($_.Exception.Message)" }
        throw $reason
    }
}

function Get-SelfArguments([string]$Extra) {
    return "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$PSCommandPath`" $Extra"
}

[void](New-Item -ItemType Directory -Force -Path $StateDir)

if ($Watch) {
    Wait-Process -Id $Watch -ErrorAction SilentlyContinue
    Restore-Settings
    exit 0
}
if ($Restore) {
    # Shortly after sign-in, Windows can run a RunOnce entry the moment the app adds it.
    $running = $null
    if ([System.Threading.Mutex]::TryOpenExisting($MutexName, [ref]$running)) {
        Write-Log 'Restore skipped: All-in Mode is running'
        Write-Host 'All-in Mode is running. Turn it off from its icon near the clock.'
        exit 0
    }
    Restore-Settings
    exit 0
}

if ($SelfTest) {
    # Changes the real settings for about a second, then puts them back.
    if (Test-Path $SavedFile) { Write-Host 'Turn All-in Mode off first.'; exit 1 }
    $scheme = Get-Scheme
    $before = (@(Get-Setting $scheme $Lid) + @(Get-Setting $scheme $Idle)) -join ','
    Set-StayAwake
    $during = (@(Get-Setting $scheme $Lid) + @(Get-Setting $scheme $Idle)) -join ','
    Restore-Settings
    $after = (@(Get-Setting $scheme $Lid) + @(Get-Setting $scheme $Idle)) -join ','
    Write-Host "lid plugged/battery, sleep plugged/battery: before $before | on $during | after $after"
    if ($during -eq '0,0,0,0' -and $after -eq $before) { Write-Host 'PASS'; exit 0 }
    Write-Host 'FAIL'; exit 1
}

# ---- Tray app ----
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type -Namespace AllIn -Name Native -MemberDefinition '[DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint flags);'
$ES_CONTINUOUS = [uint32]2147483648
$ES_STAY_AWAKE = [uint32]2147483649  # ES_CONTINUOUS | ES_SYSTEM_REQUIRED

$mutex = New-Object System.Threading.Mutex($false, $MutexName)
$first = $false
try { $first = $mutex.WaitOne(0) } catch [System.Threading.AbandonedMutexException] { $first = $true }
if (-not $first) {
    [void][System.Windows.Forms.MessageBox]::Show('All-in Mode is already running. Look for its icon near the clock.', 'All-in Mode')
    exit 0
}

$S = @{ On = $false; Since = $null; LastTick = Get-Date; Hours = 4; Watcher = $false; Note = '' }

function New-DotIcon([System.Drawing.Color]$Color) {
    $bmp = New-Object System.Drawing.Bitmap 32, 32
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = 'AntiAlias'
    $brush = New-Object System.Drawing.SolidBrush $Color
    $g.FillEllipse($brush, 3, 3, 26, 26)
    $bolt = [System.Drawing.Point[]]@(
        (New-Object System.Drawing.Point 18, 6), (New-Object System.Drawing.Point 10, 18),
        (New-Object System.Drawing.Point 15, 18), (New-Object System.Drawing.Point 13, 26),
        (New-Object System.Drawing.Point 22, 13), (New-Object System.Drawing.Point 17, 13))
    $g.FillPolygon([System.Drawing.Brushes]::White, $bolt)
    $g.Dispose(); $brush.Dispose()
    return [System.Drawing.Icon]::FromHandle($bmp.GetHicon())
}
$IconOn = New-DotIcon ([System.Drawing.Color]::FromArgb(22, 140, 80))
$IconOff = New-DotIcon ([System.Drawing.Color]::FromArgb(120, 120, 120))

$tray = New-Object System.Windows.Forms.NotifyIcon
$menu = New-Object System.Windows.Forms.ContextMenuStrip
$tray.ContextMenuStrip = $menu

function Get-Battery {
    $p = [System.Windows.Forms.SystemInformation]::PowerStatus
    return @{ Percent = [int][math]::Round($p.BatteryLifePercent * 100); Unplugged = ("$($p.PowerLineStatus)" -eq 'Offline') }
}

function Update-Tray {
    if ($S.On) { $tray.Icon = $IconOn; $tray.Text = 'All-in Mode: on' }
    else { $tray.Icon = $IconOff; $tray.Text = 'All-in Mode: off' }
}

function Show-Note([string]$Text) {
    $S.Note = $Text
    Write-Log $Text
    $tray.ShowBalloonTip(5000, 'All-in Mode', $Text, 'Info')
}

# Windows deletes a RunOnce entry when it runs it, so this is also called while the mode is on.
function Set-SignInRestore {
    if (-not (Test-Path $RunOnceKey)) { [void](New-Item $RunOnceKey -Force) }
    if ((Get-Item $RunOnceKey).GetValue($RunOnceName)) { return }
    Set-ItemProperty -Path $RunOnceKey -Name $RunOnceName -Value ('powershell.exe ' + (Get-SelfArguments '-Restore'))
}

function Enable-AllIn {
    try {
        Set-StayAwake
        $S.On = $true
        $S.Since = Get-Date
        $S.LastTick = Get-Date
        Set-SignInRestore
        if (-not $S.Watcher) {
            Start-Process powershell.exe -WindowStyle Hidden -ArgumentList (Get-SelfArguments "-Watch $PID")
            $S.Watcher = $true
        }
        [void][AllIn.Native]::SetThreadExecutionState($ES_STAY_AWAKE)
        Show-Note 'On. You can close the lid.'
    } catch {
        $reason = $_.Exception.Message
        if ($S.On) { Disable-AllIn "Could not turn on: $reason" } else { Show-Note "Could not turn on: $reason" }
    }
    Update-Tray
}

function Disable-AllIn([string]$Reason) {
    [void][AllIn.Native]::SetThreadExecutionState($ES_CONTINUOUS)
    try {
        Restore-Settings
        $S.On = $false
        Show-Note $Reason
    } catch { Show-Note "Could not restore sleep settings: $($_.Exception.Message)" }
    Update-Tray
}

function Add-Item([string]$Text, $Action, [bool]$Checked = $false, $Tag = $null) {
    $i = New-Object System.Windows.Forms.ToolStripMenuItem $Text
    $i.Checked = $Checked
    $i.Tag = $Tag
    if ($Action) { $i.Add_Click($Action) } else { $i.Enabled = $false }
    [void]$menu.Items.Add($i)
}

function Update-Menu {
    $menu.Items.Clear()
    if ($S.On) { Add-Item 'Turn All-in mode off' { Disable-AllIn 'Off. Normal sleep is back.' } }
    else { Add-Item 'Turn All-in mode on' { Enable-AllIn } }
    [void]$menu.Items.Add('-')
    $b = Get-Battery
    if ($b.Percent -le 100) { Add-Item "Battery $($b.Percent)% (turns off at $BatteryFloor% when unplugged)" $null }
    $agents = @(Get-Process | ForEach-Object { $AgentNames[$_.ProcessName] } | Where-Object { $_ } | Sort-Object -Unique)
    if ($agents.Count) { Add-Item "Running: $($agents -join ', ')" $null } else { Add-Item 'No coding agent detected' $null }
    if ($S.Note) { Add-Item $S.Note $null }
    [void]$menu.Items.Add('-')
    foreach ($h in 1, 4, 8, 0) {
        $label = if ($h) { "Turn off after $h h" } else { 'No time limit' }
        $action = if ($S.On) { $null } else { { param($sender) $S.Hours = $sender.Tag } }
        Add-Item $label $action ($S.Hours -eq $h) $h
    }
    [void]$menu.Items.Add('-')
    Add-Item 'Show log' { Start-Process notepad.exe -ArgumentList "`"$LogFile`"" }
    Add-Item 'Exit' {
        if ($S.On) { Disable-AllIn 'Off. Normal sleep is back.' }
        $tray.Visible = $false
        [System.Windows.Forms.Application]::Exit()
    }
}

$menu.Add_Opening({ param($sender, $e) Update-Menu; $e.Cancel = $false })

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 5000
$timer.Add_Tick({
    $now = Get-Date
    $gap = ($now - $S.LastTick).TotalSeconds
    $S.LastTick = $now
    if (-not $S.On) { return }
    # A long gap between ticks means the laptop slept.
    if ($gap -gt 30) { Show-Note ('Warning: the laptop slept for about {0:N1} min' -f ($gap / 60)) }
    try { Set-SignInRestore } catch { Write-Log "Could not schedule the restore: $($_.Exception.Message)" }
    $b = Get-Battery
    if ($S.Hours -and ($now - $S.Since).TotalHours -ge $S.Hours) { Disable-AllIn 'Turned off: time limit reached' }
    elseif ($b.Unplugged -and $b.Percent -le $BatteryFloor) { Disable-AllIn "Turned off: battery at $($b.Percent)%" }
})

# Left over from a crash or power loss.
try { Restore-Settings } catch { Write-Log "Restore failed: $($_.Exception.Message)" }
Update-Menu
Update-Tray
$tray.Visible = $true
$timer.Start()
if ($On) { Enable-AllIn }
[System.Windows.Forms.Application]::Run()
$tray.Dispose()
