@echo off
net session >nul 2>&1 || (echo Run as administrator & pause & exit /b 1)
reg query HKLM\SYSTEM\CurrentControlSet\Services\tegragpurender >nul 2>&1 || (echo The driver is not installed. Use install.cmd. & pause & exit /b 1)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0guard.ps1" -Register || (echo Guard was not registered. Nothing was enabled. & pause & exit /b 1)
reg add HKLM\SYSTEM\CurrentControlSet\Services\tegragpurender\AllowNativeBoot /f || (pause & exit /b 1)
echo Reboot Windows now (Restart, not Shut down). Do not run confirm.cmd.
echo After about 5 minutes Windows restarts again. Then send %SystemDrive%\TegraGpu-trial.txt
pause
