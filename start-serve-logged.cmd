@echo off
rem Place this launcher alongside start-serve.cmd in the deployment directory.
setlocal
cd /d "%~dp0"
if not exist "start-serve.cmd" (
  echo ERROR: start-serve.cmd not found in "%~dp0".
  exit /b 1
)
if not exist "logs" mkdir "logs"
if not exist "logs" (
  echo ERROR: could not create "%~dp0logs".
  exit /b 1
)
for /f "usebackq delims=" %%I in (`powershell.exe -NoProfile -Command "Get-Date -Format yyyyMMdd-HHmmss-fff"`) do set "INGINE_LOG_STAMP=%%I"
if not defined INGINE_LOG_STAMP (
  echo ERROR: could not generate a log filename.
  exit /b 1
)
set "INGINE_LOG_FILE=%~dp0logs\ingine-%INGINE_LOG_STAMP%-%RANDOM%.log"
echo Logging to "%INGINE_LOG_FILE%"
echo Stop the server with Ctrl+C.
call "%~dp0start-serve.cmd" %* 2>&1 | powershell.exe -NoProfile -Command "$input | Tee-Object -FilePath $env:INGINE_LOG_FILE"
endlocal
