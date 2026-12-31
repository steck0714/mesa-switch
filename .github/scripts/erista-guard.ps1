param([switch]$Register, [int]$Seconds = 300, [string]$Home_ = "$env:ProgramData\TegraGpuGuard", [string]$Log = "$env:SystemDrive\TegraGpu-trial.txt")

$task = 'TegraGpuGuard'
if ($Register) {
  $ErrorActionPreference = 'Stop'
  New-Item -ItemType Directory -Force -Path $Home_ | Out-Null
  Copy-Item -LiteralPath $PSCommandPath -Destination (Join-Path $Home_ 'guard.ps1') -Force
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
Note "not confirmed, $(Get-Date -Format s)" { }
Note 'device' { Get-CimInstance Win32_PnPEntity | Where-Object { $_.PNPDeviceID -like 'ACPI\SWOA0F02*' } | Format-List Name, Status, ConfigManagerErrorCode }
Note 'firmware' { Get-ChildItem "$env:SystemRoot\System32\drivers\TegraGpu" | Format-Table Name, Length }
Note 'dwm modules' { Get-Process dwm | ForEach-Object { "pid $($_.Id), started $($_.StartTime)"; $_.Modules | Where-Object { $_.ModuleName -match 'tegra|vulkan|gallium|warp|d3d1' } | Format-Table ModuleName, FileName } }
Note 'driver status' { Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\tegragpurender\Parameters' | Format-List }
Note 'dwm and crashes' { Get-WinEvent -FilterHashtable @{ LogName = 'Application'; ProviderName = 'Desktop Window Manager', 'Application Error', 'Windows Error Reporting' } -MaxEvents 30 | Format-List TimeCreated, ProviderName, Id, Message }
Note 'display events' { Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Display', 'Microsoft-Windows-DxgKrnl' } -MaxEvents 20 | Format-List TimeCreated, ProviderName, Id, Message }
Note 'live kernel reports' { Get-ChildItem "$env:SystemRoot\LiveKernelReports" -Recurse -File | Format-Table FullName, Length, LastWriteTime }

Remove-Item 'HKLM:\SYSTEM\CurrentControlSet\Services\tegragpurender\AllowNativeBoot' -Recurse -Force
Unregister-ScheduledTask -TaskName $task -Confirm:$false
Restart-Computer -Force
