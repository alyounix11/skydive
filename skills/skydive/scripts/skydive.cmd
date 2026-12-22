@echo off
setlocal
rem An inherited PowerShell 7 module path stops Windows PowerShell loading its own modules.
set "PSModulePath="
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "%~dp0windows\main.ps1" %*
exit /b %ERRORLEVEL%
