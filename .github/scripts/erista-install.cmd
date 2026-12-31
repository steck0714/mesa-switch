@echo off
net session >nul 2>&1 || (echo Run as administrator & exit /b 1)
if "%~1"=="" (echo Usage: install.cmd headless^|nvk^|d3d10^|tgd3d & exit /b 1)
if not exist "%~dp0%~1\tegragpurender.inf" (echo Usage: install.cmd headless^|nvk^|d3d10^|tgd3d & exit /b 1)
certutil -addstore -f Root "%~dp0SwitchWOA-Test.cer" || exit /b 1
certutil -addstore -f TrustedPublisher "%~dp0SwitchWOA-Test.cer" || exit /b 1
bcdedit /set testsigning on || exit /b 1
powershell -NoProfile -Command "Get-WindowsDriver -Online | Where-Object { $_.OriginalFileName -like '*\tegragpurender.inf' } | ForEach-Object { pnputil /delete-driver $_.Driver /uninstall /force }"
pnputil /add-driver "%~dp0%~1\tegragpurender.inf" /install
reg add HKLM\SYSTEM\CurrentControlSet\Services\tegragpurender\AllowNativeBoot /f
echo Reboot Windows now.
