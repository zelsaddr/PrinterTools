@Echo off
:: Compatibility shim. The maintained tool is ..\PrinterTools.bat.
:: This file used to be an outdated duplicate that diverged from the main tool.
Set "MAIN=%~dp0..\PrinterTools.bat"
If Not Exist "%MAIN%" (
    Echo [ERROR] Main tool not found: "%MAIN%"
    Echo Run PrinterTools.bat from the Spooler64 folder instead.
    Pause
    Exit /B 1
)
Call "%MAIN%"
Exit /B %ERRORLEVEL%
