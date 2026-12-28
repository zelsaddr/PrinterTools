@Echo off
SetLocal EnableExtensions EnableDelayedExpansion

:: Launcher for Spooler64 Windows Printer Tools
Set "ROOT_PATH=%~dp0"
Set "SPOOLER64_DIR=%ROOT_PATH%Spooler64"
Set "MAIN_SCRIPT=%SPOOLER64_DIR%\PrinterTools.bat"
Set "PT_SELF=%~f0"

Color 0A
Title Windows Printer Tools Launcher

If Not Exist "%MAIN_SCRIPT%" (
    Echo [ERROR] Spooler64 tool not found at:
    Echo         "%MAIN_SCRIPT%"
    Echo Make sure the folder structure is:
    Echo   .\Spooler64\PrinterTools.bat
    Echo.
    Pause
    Exit /B 1
)

:: Check for administrator rights
Set "IS_ADMIN=0"
Fltmc >nul 2>&1
If Not ErrorLevel 1 Set "IS_ADMIN=1"
If "!IS_ADMIN!"=="0" (
    Net Session >nul 2>&1
    If Not ErrorLevel 1 Set "IS_ADMIN=1"
)
If "!IS_ADMIN!"=="0" (
    Whoami /Groups 2>nul | Find /I "S-1-16-12288" >nul
    If Not ErrorLevel 1 Set "IS_ADMIN=1"
)

:: Relaunch elevated when needed
If "!IS_ADMIN!"=="0" (
    Echo [INFO] Administrator rights are required. Requesting elevation...
    Powershell -NoProfile -Command "try { Start-Process -FilePath $env:ComSpec -ArgumentList '/c', ('\"' + $env:PT_SELF + '\"') -Verb RunAs -ErrorAction Stop; exit 0 } catch { exit 1 }"
    If Not ErrorLevel 1 Exit /B 0
    Echo [ERROR] Administrator privileges are required.
    Echo Right-click PrinterTools.bat and choose "Run as administrator".
    Echo.
    Pause
    Exit /B 1
)

Echo [INFO] Launching Windows Printer Tools...
Start "Windows Printer Tools" /D "%SPOOLER64_DIR%" cmd /k ""%MAIN_SCRIPT%""
Exit /B 0
