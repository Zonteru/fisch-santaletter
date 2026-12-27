# run.ps1 - jalankan santa_letter.lua di mock datamodel (luau CLI).
#   .\run.ps1                      -> semua scenario
#   .\run.ps1 -Scenario activated  -> satu scenario

param([string]$Scenario = "")

$ErrorActionPreference = "Stop"
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$root = Split-Path -Parent $here
$script = Join-Path $root "santa_letter.lua"
$exe = "D:\testing\tools\luau\luau.exe"
if (-not (Test-Path $exe)) { throw "luau.exe tidak ada di $exe" }

# static check: script tidak boleh pakai klik layar / input sintetis
$text = Get-Content $script -Raw
foreach ($bad in @('VirtualInputManager\s*:', 'SendMouseButton', 'mousemoveabs', 'mouse1click', 'AbsolutePosition')) {
    if ($text -match $bad) {
        Write-Host "FAIL static: script masih menyentuh '$bad'" -ForegroundColor Red
        exit 1
    }
}

$scenarios = if ($Scenario -ne "") { @($Scenario) } else {
    @('default', 'activated', 'nofiresignal', 'liarfire', 'dryrun', 'prefilled', 'wrongrod', 'nowish',
      'menu_default', 'menu_preclaimed', 'menu_afterclaim', 'menu_unconfirmed', 'menu_gui_gone', 'menu_dryrun', 'menu_unknown',
      'drag', 'watchdog')
}

$bad = 0
foreach ($sc in $scenarios) {
    $driveName = if ($sc -like 'menu_*') { "drive_menu.lua" } elseif ($sc -eq 'drag') { "drive_drag.lua" } elseif ($sc -eq 'watchdog') { "drive_watchdog.lua" } else { "drive.lua" }
    $parts = @(
        (Join-Path $here "harness.lua"),
        (Join-Path $here ("scenario_{0}.lua" -f $sc)),
        (Join-Path $here "setup.lua"),
        $script,
        (Join-Path $here $driveName)
    )
    $all = Join-Path $env:TEMP ("santa_letter_test_{0}.lua" -f $sc)
    $sb = New-Object System.Text.StringBuilder
    foreach ($f in $parts) {
        if (-not (Test-Path $f)) { throw "file tidak ada: $f" }
        [void]$sb.AppendLine([IO.File]::ReadAllText($f))
    }
    [IO.File]::WriteAllText($all, $sb.ToString(), (New-Object System.Text.UTF8Encoding($false)))

    Write-Host ""
    Write-Host "===== scenario: $sc =====" -ForegroundColor Cyan
    & $exe $all
    if ($LASTEXITCODE -ne 0) { $bad++ }
}

Write-Host ""
if ($bad -eq 0) {
    Write-Host "SEMUA SCENARIO LULUS" -ForegroundColor Green
    exit 0
} else {
    Write-Host "$bad scenario GAGAL" -ForegroundColor Red
    exit 1
}
