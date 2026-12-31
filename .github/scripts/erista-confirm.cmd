@echo off
net session >nul 2>&1 || (echo Run as administrator & pause & exit /b 1)
schtasks /delete /tn TegraGpuGuard /f || (echo The guard is not registered. & pause & exit /b 1)
echo Kept. The GPU driver stays enabled.
pause
