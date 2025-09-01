@Echo off
SetLocal EnableDelayedExpansion

:: Launcher for Spooler64 Windows Printer Tools
Set "ROOT_PATH=%~dp0"
Set "SPOOLER64_SCRIPT=%ROOT_PATH%Spooler64\PrinterTools.bat"

Color 0A
Title Windows Printer Tools Launcher

:: Require admin
Net Session >nul 2>&1
If %ErrorLevel% NEQ 0 (
    Echo [ERROR] Administrator privileges required.
    Echo Right-click and choose "Run as administrator".
    Pause
    Exit /B 1
)

If Exist "%SPOOLER64_SCRIPT%" (
    Echo [INFO] Launching in a new window: %SPOOLER64_SCRIPT%
    Start "Windows Printer Tools" cmd /k ""%SPOOLER64_SCRIPT%""
) Else (
    Echo [ERROR] Spooler64 tool not found at:
    Echo         %SPOOLER64_SCRIPT%
    Echo Make sure the folder structure is:
    Echo   .\Spooler64\PrinterTools.bat
    Pause
)

Exit /B 0
