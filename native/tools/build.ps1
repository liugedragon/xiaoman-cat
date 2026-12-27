# Build from this checkout. No global editor install is needed.
$ErrorActionPreference = 'Stop'
$homeDir = Split-Path -Parent $PSScriptRoot
$engine = Join-Path $PSScriptRoot 'godot/Godot_v4.7.2-stable_win64_console.exe'
$game = Join-Path $homeDir 'game'
$dest = Join-Path (Split-Path -Parent $homeDir) 'release/v0.8'
New-Item -Path $dest -ItemType Directory -Force | Out-Null
function Invoke-XiaomanGodot {
    & $engine --headless --path $game @args
    if ($LASTEXITCODE -ne 0) {throw "Godot failed with exit $LASTEXITCODE"}
}
Invoke-XiaomanGodot --editor --import --quit
Invoke-XiaomanGodot --script (Join-Path $PSScriptRoot 'life_check.gd') '--' '--qa'
Invoke-XiaomanGodot --script (Join-Path $PSScriptRoot 'hud_check.gd') '--' '--qa'
foreach ($qa in @('behavior_check.gd','retry_check.gd','paw_check.gd','meal_check.gd','ball_contact.gd','tom_check.gd','sunspot_check.gd','sticker_pick_check.gd','maw_check.gd','facial_check.gd','portrait08_check.gd','pet08.gd')) {
    Invoke-XiaomanGodot --script (Join-Path $PSScriptRoot $qa) '--' '--qa'
}
Invoke-XiaomanGodot --script (Join-Path $PSScriptRoot 'window_check.gd') '--' '--qa' '--room' '--strict'
Invoke-XiaomanGodot --script (Join-Path $PSScriptRoot 'paper_check.gd') '--' '--qa' '--all'
Invoke-XiaomanGodot --script (Join-Path $PSScriptRoot 'touch_matrix08.gd') '--' '--qa'
$priorProfile = $env:APPDATA
try {
    $env:APPDATA = Join-Path $homeDir 'checks/coat_test'
    New-Item -Path $env:APPDATA -ItemType Directory -Force | Out-Null
    Invoke-XiaomanGodot --script (Join-Path $PSScriptRoot 'coat_check.gd') '--' '--qa'
    Invoke-XiaomanGodot --script (Join-Path $PSScriptRoot 'coat_check.gd') '--' '--qa' '--reload'
} finally {
    $env:APPDATA = $priorProfile
}
Invoke-XiaomanGodot --export-release 'Windows Desktop' (Join-Path $dest 'Xiaoman.exe')
Invoke-XiaomanGodot --script (Join-Path $PSScriptRoot 'license.gd')
Get-Item -LiteralPath (Join-Path $dest 'Xiaoman.exe')
