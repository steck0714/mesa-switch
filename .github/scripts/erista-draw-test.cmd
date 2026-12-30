@echo off
cd /d "%~dp0"
set GALLIUM_DRIVER=zink
glza.exe > glza-log.txt 2>&1
type glza-log.txt
findstr /C:"GLZ RESULT PASS" glza-log.txt >nul || (echo DRAW TEST FAILED & exit /b 1)
findstr /C:"GL_RENDERER" glza-log.txt | findstr /C:"NVK" >nul || (echo DRAW TEST FAILED: not drawn by NVK & exit /b 1)
echo DRAW TEST PASSED on NVK
