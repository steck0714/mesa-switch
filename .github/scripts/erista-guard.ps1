param([switch]$Register, [int]$Seconds = 300, [string]$Home_ = "$env:ProgramData\TegraGpuGuard", [string]$Log = "$env:SystemDrive\TegraGpu-trial.txt")

$task = 'TegraGpuGuard'
if ($Register) {
  $ErrorActionPreference = 'Stop'
  New-Item -ItemType Directory -Force -Path $Home_ | Out-Null
  Copy-Item -LiteralPath $PSCommandPath -Destination (Join-Path $Home_ 'guard.ps1') -Force
  $check = Join-Path (Split-Path -Parent $PSCommandPath) 'tgd3d-runtime-check.exe'
  if (Test-Path -LiteralPath $check) { Copy-Item -LiteralPath $check -Destination $Home_ -Force }
  $action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument ('-NoProfile -ExecutionPolicy Bypass -File "{0}"' -f (Join-Path $Home_ 'guard.ps1'))
  $trigger = New-ScheduledTaskTrigger -AtStartup
  $settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
  Register-ScheduledTask -TaskName $task -Action $action -Trigger $trigger -Settings $settings -User 'SYSTEM' -RunLevel Highest -Force | Out-Null
  exit 0
}

Start-Sleep -Seconds $Seconds
if (-not (Get-ScheduledTask -TaskName $task -ErrorAction SilentlyContinue)) { exit 0 }

function Note($title, [scriptblock]$what) {
  "== $title" | Add-Content -Path $Log -Encoding UTF8
  try { & $what 2>&1 | Out-String -Width 300 | Add-Content -Path $Log -Encoding UTF8 } catch { "failed: $_" | Add-Content -Path $Log -Encoding UTF8 }
}
function Invoke-Check($luid) {
  $exe = Join-Path $Home_ 'tgd3d-runtime-check.exe'
  if (-not (Test-Path -LiteralPath $exe)) { return 'tgd3d-runtime-check.exe was not registered with the guard' }
  $out = Join-Path $Home_ 'check-out.txt'
  $err = Join-Path $Home_ 'check-err.txt'
  $p = Start-Process -FilePath $exe -ArgumentList '--luid', $luid, '--feature-levels' -RedirectStandardOutput $out -RedirectStandardError $err -NoNewWindow -PassThru
  $null = $p.Handle
  if (-not $p.WaitForExit(60000)) { $p.Kill(); 'timed out after 60 s' }
  Get-Content -LiteralPath $out, $err
  "exit code $($p.ExitCode)"
}

if (Test-Path -LiteralPath $Log) { Move-Item -LiteralPath $Log -Destination "$Log.previous.txt" -Force }
Note "not confirmed, $(Get-Date -Format s)" { "boot $((Get-CimInstance Win32_OperatingSystem).LastBootUpTime.ToString('s'))"; "time zone $([TimeZoneInfo]::Local.Id)" }
Note 'device' { Get-CimInstance Win32_PnPEntity | Where-Object { $_.PNPDeviceID -like 'ACPI\SWOA0F02*' } | Format-List Name, Status, ConfigManagerErrorCode }
Note 'installed driver' { Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\*\0*' -ErrorAction SilentlyContinue | Where-Object { $_.InfPath -and $_.DriverDesc -match 'Tegra' } | Format-List DriverDesc, DriverVersion, DriverDate, InfPath, UserModeDriverName }
Note 'firmware' { Get-ChildItem "$env:SystemRoot\System32\drivers\TegraGpu" | Format-Table Name, Length }
Note 'dwm modules' { Get-Process dwm | ForEach-Object { "pid $($_.Id), started $($_.StartTime)"; $_.Modules | Where-Object { $_.ModuleName -match 'tegra|vulkan|gallium|warp|d3d1' } | Format-Table ModuleName, FileName } }
Note 'driver status' { Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\tegragpurender\Parameters' | Format-List }
Note 'd3d11 device check' {
  $first = @(Invoke-Check '0000000000000001')
  $first
  foreach ($line in $first) {
    if ($line -match '^Adapter ([0-9a-f]{16}) ') { "-- adapter $($Matches[1])"; Invoke-Check $Matches[1] }
  }
}
Note 'dwm exits' { Get-WinEvent -FilterHashtable @{ LogName = 'Application'; ProviderName = 'Dwminit' } -MaxEvents 10 | Format-List TimeCreated, Id, Message }
Note 'dwm events' { Get-WinEvent -FilterHashtable @{ LogName = 'Application'; ProviderName = 'Desktop Window Manager' } -MaxEvents 10 | Format-List TimeCreated, Id, Message }
Note 'application errors' { Get-WinEvent -FilterHashtable @{ LogName = 'Application'; ProviderName = 'Application Error' } -MaxEvents 5 | Format-List TimeCreated, Id, Message }
Note 'error reports' { Get-WinEvent -FilterHashtable @{ LogName = 'Application'; ProviderName = 'Windows Error Reporting' } -MaxEvents 3 | Format-List TimeCreated, Id, Message }
Note 'display events' { Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Display', 'Microsoft-Windows-DxgKrnl' } -MaxEvents 20 | Format-List TimeCreated, ProviderName, Id, Message }
Note 'live kernel reports' { Get-ChildItem "$env:SystemRoot\LiveKernelReports" -Recurse -File | Format-Table FullName, Length, LastWriteTime }

Remove-Item 'HKLM:\SYSTEM\CurrentControlSet\Services\tegragpurender\AllowNativeBoot' -Recurse -Force
Unregister-ScheduledTask -TaskName $task -Confirm:$false
Restart-Computer -Force
