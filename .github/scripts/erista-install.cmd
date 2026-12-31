@echo off
net session >nul 2>&1 || (echo Run as administrator & exit /b 1)
if "%~1"=="" goto :usage
if not exist "%~dp0%~1\tegragpurender.inf" goto :usage
set FWMISS=
for %%F in (NETB_img fecs gpccs nv_acr_ucode_prod pmu_bl gpmu_ucode_image gpmu_ucode_desc pmu_sig fecs_sig) do if not exist "%SystemRoot%\System32\drivers\TegraGpu\%%F.bin" (echo Missing firmware: %%F.bin & set FWMISS=1)
if defined FWMISS (echo Put the GPU firmware in place first: fwfetch, Install-FwFetchStartup.ps1 -Profile erista -GpuDir auto. Nothing was changed. & exit /b 1)
certutil -addstore -f Root "%~dp0SwitchWOA-Test.cer" || exit /b 1
certutil -addstore -f TrustedPublisher "%~dp0SwitchWOA-Test.cer" || exit /b 1
reg query HKLM\SYSTEM\CurrentControlSet\Control /v SystemStartOptions | findstr /i TESTSIGNING >nul || bcdedit /set testsigning on || (echo Test signing is off. Turn it on in the BCD from another PC. Nothing was installed. & exit /b 1)
set NEEDLOADER=
if /i "%~1"=="d3d10" set NEEDLOADER=1
if defined NEEDLOADER if not exist "%SystemRoot%\System32\vulkan-1.dll" (copy "%~dp0opengl\vulkan-1.dll" "%SystemRoot%\System32\" || exit /b 1)
if /i not "%~1"=="all" goto :loaderdone
set OURS=
if not exist "%SystemRoot%\System32\vulkan-1.dll" set OURS=1
if not defined OURS powershell -NoProfile -Command "if ((Get-AuthenticodeSignature '%SystemRoot%\System32\vulkan-1.dll').SignerCertificate.Subject -like '*SwitchWOA*') { exit 0 } exit 1" && set OURS=1
if defined OURS for %%F in (vulkan-1.dll vulkan-1_a64.dll vulkan-1_x64.dll) do copy /y "%~dp0loader\%%F" "%SystemRoot%\System32\" || exit /b 1
if not defined OURS echo Another vulkan-1.dll is in System32 and was kept. x64 apps need it to load in x64 processes.
if not exist "%SystemRoot%\SysWOW64\vulkan-1.dll" (copy "%~dp0loader\vulkan-1_x86.dll" "%SystemRoot%\SysWOW64\vulkan-1.dll" || exit /b 1)
:loaderdone
reg delete HKLM\SYSTEM\CurrentControlSet\Services\tegragpurender\AllowNativeBoot /f >nul 2>&1
schtasks /delete /tn TegraGpuGuard /f >nul 2>&1
powershell -NoProfile -Command "Get-WindowsDriver -Online | Where-Object { $_.OriginalFileName -like '*\tegragpurender.inf' } | ForEach-Object { pnputil /delete-driver $_.Driver /uninstall /force }"
pnputil /add-driver "%~dp0%~1\tegragpurender.inf" /install
if /i "%~1"=="headless" goto :allow
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0guard.ps1" -Register || (echo Guard was not registered. The GPU stays disabled. & exit /b 1)
:allow
reg add HKLM\SYSTEM\CurrentControlSet\Services\tegragpurender\AllowNativeBoot /f || exit /b 1
echo Reboot Windows now (Restart, not Shut down).
if /i not "%~1"=="headless" echo If the desktop appears, run confirm.cmd within 5 minutes. Otherwise the GPU is disabled and Windows restarts.
exit /b 0
:usage
echo Usage: install.cmd all^|tgd3d^|d3d10^|nvk^|headless
exit /b 1
