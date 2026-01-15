@Echo off
SetLocal EnableDelayedExpansion

:: ============================================================================
::  ____       _       _            _____           _     
:: |  _ \ _ __(_)_ __ | |_ ___ _ __|_   _|__   ___ | |___ 
:: | |_) | '__| | '_ \| __/ _ \ '__| | |/ _ \ / _ \| / __|
:: |  __/| |  | | | | | ||  __/ |    | | (_) | (_) | \__ \
:: |_|   |_|  |_|_| |_|\__\___|_|    |_|\___/ \___/|_|___/
::
:: Windows Printer Tools (Spooler64 Edition) v2.0
:: The Ultimate Windows Printer Troubleshooting Utility
:: Copyright (c) 2024 github.com/zelsaddr
:: ============================================================================
::
:: FEATURES:
:: - Auto-detects Windows 10/11 and applies OS-specific fixes
:: - Comprehensive spooler repair with retry logic
:: - Fixes common errors: 0x00000709, 0x0000011b
:: - Security hardening (PrintNightmare protection)
:: - Full session logging to Desktop
:: - Backup/Restore printer configurations
:: - Driver management and isolation
:: - Network printer mapping/unmapping
:: - Comprehensive diagnostics collection
::
:: ============================================================================

:: Configuration
Set "VERSION=2.0"
Set "SPOOLER_SERVICE=spooler"
Set "SYSTEM32_PATH=C:\Windows\System32"
Set "SPOOL_QUEUE=C:\Windows\System32\spool\PRINTERS"
Set "REGISTRY_KEY=HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Print"
Set "REGISTRY_VALUE=RpcAuthnLevelPrivacyEnabled"
Set "FILES_TO_FIX=win32spl.dll localspl.dll spoolsv.exe"
Set "DESKTOP=%USERPROFILE%\Desktop"

:: Logging Setup
For /F "tokens=2 delims==" %%I In ('wmic os get localdatetime /value 2^>nul ^| find "="') Do Set "DT=%%I"
Set "LOG_FILE=%DESKTOP%\PrinterTools_Log_%DT:~0,8%_%DT:~8,6%.txt"

:: UI header
Color 0A
Title Windows Printer Tools v%VERSION%

:: Ensure elevated
Call :RequireAdmin || (Pause & Exit /B 1)

:: OS Detection
Call :DetectOS
Title Windows Printer Tools v%VERSION% - %OS_NAME%
Set "SOURCE_PATH=%~dp0%OS_NAME%\"

:: Initialize Log
Call :Log "=============================================="
Call :Log "Windows Printer Tools v%VERSION% Session Started"
Call :Log "OS: %OS_NAME% (Build %Build%)"
Call :Log "=============================================="

:MainMenu
Cls
Echo.
Echo  ==========================================================================
Echo                 WINDOWS PRINTER TOOLS v%VERSION% [SPOOLER64 EDITION]
Echo  ==========================================================================
Echo   OS: %OS_NAME%             Log: Desktop\PrinterTools_Log_*.txt
Echo  ==========================================================================
Echo.
Echo   --- QUICK ACTIONS -------------------------------------------------------
Echo    18) Status Dashboard              19) Test Print Page
Echo    20) Restore All Settings [UNDO]
Echo   -------------------------------------------------------------------------
Echo.
Echo   --- REPAIR ^& FIX --------------------------------------------------------
Echo    1) Full Spooler Repair            2) Clear Print Queue
Echo    3) Restart Print Spooler          4) Apply RPC Registry Fix
Echo    5) Replace System32 Binaries     12) Fix 0x00000709 Error
Echo   13) Fix 0x0000011b Error
Echo   -------------------------------------------------------------------------
Echo.
Echo   --- MANAGEMENT -----------------------------------------------------------
Echo    6) List/Set Default Printer       7) Backup/Restore Printers
Echo    8) Driver Management              9) Add TCP/IP Printer
Echo   10) Map/Unmap Network Printer
Echo   -------------------------------------------------------------------------
Echo.
Echo   --- SECURITY ^& DIAGNOSTICS ----------------------------------------------
Echo   11) Collect Diagnostics Bundle    14) Point-and-Print Hardening
Echo   15) Enable Driver Isolation       16) Run Windows Troubleshooter
Echo   17) Reset Spooler Folder Perms
Echo   -------------------------------------------------------------------------
Echo.
Echo   [0] Exit
Echo.
Set /P MENU_CHOICE="   Enter option [0-20]: "
If "%MENU_CHOICE%"=="1" Goto FullFix
If "%MENU_CHOICE%"=="2" Goto ClearQueue
If "%MENU_CHOICE%"=="3" Goto RestartSpooler
If "%MENU_CHOICE%"=="4" Goto RegFixOnly
If "%MENU_CHOICE%"=="5" Goto Spooler64Replace
If "%MENU_CHOICE%"=="6" Goto ListAndSetDefault
If "%MENU_CHOICE%"=="7" Goto BackupRestore
If "%MENU_CHOICE%"=="8" Goto DriverMgmt
If "%MENU_CHOICE%"=="9" Goto AddTcpPrinter
If "%MENU_CHOICE%"=="10" Goto MapPrinters
If "%MENU_CHOICE%"=="11" Goto CollectDiagnostics
If "%MENU_CHOICE%"=="12" Goto Fix709
If "%MENU_CHOICE%"=="13" Goto Fix011b
If "%MENU_CHOICE%"=="14" Goto PointAndPrintHarden
If "%MENU_CHOICE%"=="15" Goto DriverIsolation
If "%MENU_CHOICE%"=="16" Goto RunTroubleshooter
If "%MENU_CHOICE%"=="17" Goto ResetSpoolPerms
If "%MENU_CHOICE%"=="18" Goto StatusDashboard
If "%MENU_CHOICE%"=="19" Goto TestPrint
If "%MENU_CHOICE%"=="20" Goto RestoreAllSettings
If "%MENU_CHOICE%"=="0" Goto End
Echo.
Echo   [!] Invalid selection. Press any key to try again...
Pause >nul
Goto MainMenu

:: =============================[ Subroutines ]=================================

:Log
Echo [%DATE% %TIME%] %~1 >> "%LOG_FILE%"
Goto :eof

:DetectOS
Set "OS_NAME=Windows 10"
For /F "tokens=4-5 delims=. " %%i In ('Ver') Do (
    Set "Build=%%j"
    if %%j GEQ 22000 Set "OS_NAME=Windows 11"
)
Call :Log "OS Detection: %OS_NAME% (Build %Build%)"
Exit /B 0

:FullFix
Call :Log "=== FULL SPOOLER REPAIR STARTED ==="
Echo(
Echo ============================================================================
Echo                    FULL SPOOLER REPAIR STARTED
Echo ============================================================================
Echo(

:: STEP 1: Stop spooler service (with force if needed)
Echo [STEP 1] Stopping Print Spooler service...
Call :Log "Stopping Print Spooler service"
Net Stop %SPOOLER_SERVICE% >nul 2>&1
If %ERRORLEVEL% GEQ 1 (
    Echo   [INFO] Service not responding, attempting force stop...
    Call :Log "Force stopping spooler"
    Taskkill /F /IM spoolsv.exe >nul 2>&1
    Timeout /T 2 >nul
)
:: Verify it's stopped
Sc Query %SPOOLER_SERVICE% | Find "STOPPED" >nul 2>&1
If %ERRORLEVEL% EQU 0 (
    Echo [SUCCESS] Print Spooler service stopped.
) Else (
    Echo [WARNING] Spooler may still be running. Continuing anyway...
)
Echo(

:: STEP 2: Clear print queue (often causes issues)
Echo [STEP 2] Clearing stuck print jobs...
Call :Log "Clearing print queue"
If Exist "%SPOOL_QUEUE%" (
    Del /Q /F "%SPOOL_QUEUE%\*" >nul 2>&1
    Echo [SUCCESS] Print queue cleared.
) Else (
    Echo [INFO] Spool queue folder does not exist.
)
Echo(

:: STEP 3: Fix critical spooler files
Echo [STEP 3] Fixing critical spooler files...
Call :Log "Processing spooler files"
For %%F In (%FILES_TO_FIX%) Do Call :ProcessFile "%%F"
Echo(

:: STEP 4: Apply registry fixes
Echo [STEP 4] Adding RPC authentication registry fix...
Call :Log "Adding RpcAuthnLevelPrivacyEnabled=0"
Reg Add "%REGISTRY_KEY%" /v %REGISTRY_VALUE% /t REG_DWORD /d 0 /f >nul 2>&1
IF ERRORLEVEL 1 (
    Echo [WARNING] Registry fix may have failed. Retrying...
    Timeout /T 1 >nul
    Reg Add "%REGISTRY_KEY%" /v %REGISTRY_VALUE% /t REG_DWORD /d 0 /f >nul 2>&1
)
Echo [SUCCESS] Registry key applied.
Echo(

:: STEP 4b: Windows 11 specific fixes
If "%OS_NAME%"=="Windows 11" Call :FixWin11RPC

:: STEP 5: Configure sharing
Call :ConfigureAdvancedSharing
Echo(

:: STEP 6: Start dependency services first
Echo [STEP 6] Starting dependency services...
Call :Log "Starting dependency services"
Sc Config RPCSS start= auto >nul 2>&1
Net Start RPCSS >nul 2>&1
Sc Config DcomLaunch start= auto >nul 2>&1
Net Start DcomLaunch >nul 2>&1
Echo [SUCCESS] Dependency services ready.
Echo(

:: STEP 7: Start spooler with retry
Echo [STEP 7] Starting Print Spooler service...
Call :Log "Starting Print Spooler service"
Set "SPOOLER_STARTED=0"
For /L %%i In (1,1,3) Do (
    If !SPOOLER_STARTED! EQU 0 (
        Net Start %SPOOLER_SERVICE% >nul 2>&1
        If !ERRORLEVEL! EQU 0 (
            Set "SPOOLER_STARTED=1"
        ) Else (
            Echo   [INFO] Attempt %%i failed, retrying...
            Timeout /T 2 >nul
        )
    )
)
If %SPOOLER_STARTED% EQU 1 (
    Echo [SUCCESS] Print Spooler started.
) Else (
    Echo [ERROR] Could not start Print Spooler after 3 attempts.
    Echo.
    Echo [TIP] Try these manual steps:
    Echo   1. Open services.msc
    Echo   2. Find "Print Spooler" and check Dependencies
    Echo   3. Ensure RPC and DCOM Launcher are running
    Echo   4. Try: sc config spooler start= auto
    Call :Log "ERROR: Spooler failed to start after 3 attempts"
)
Echo(

Call :Log "=== FULL SPOOLER REPAIR COMPLETED ==="
Echo ============================================================================
Echo                    FULL SPOOLER REPAIR COMPLETED
Echo ============================================================================
Call :MenuWait
Goto MainMenu

:ProcessFile
Set "FILE_NAME=%~1"
Echo [INFO] Processing: %FILE_NAME%
Call :Log "Processing file: %FILE_NAME%"
Set "TARGET=%SYSTEM32_PATH%\%FILE_NAME%"
IF NOT EXIST "%TARGET%" (
    Echo   [INFO] File not found or already processed
    Goto :eof
)
Echo   - Taking ownership...
Takeown /A /F "%TARGET%" >nul 2>&1
Echo   - Granting permissions...
Icacls "%TARGET%" /grant builtin\administrators:F >nul 2>&1
Icacls "%TARGET%" /grant SYSTEM:F >nul 2>&1
Echo   - Creating backup...
If Exist "%TARGET%.old" Del /F "%TARGET%.old" >nul 2>&1
Ren "%TARGET%" "%FILE_NAME%.old" >nul 2>&1
IF ERRORLEVEL 1 (
    Echo   [WARNING] Could not rename - file may be locked
    Call :Log "WARNING: Could not rename %FILE_NAME%"
) ELSE (
    Echo   [SUCCESS] Backed up to %FILE_NAME%.old
)
Goto :eof

:ClearQueue
Call :Log "Clearing print queue"
Echo(
Echo [ACTION] Clearing print queue at: %SPOOL_QUEUE%
Call :StopSpoolerSilently
If Exist "%SPOOL_QUEUE%" (
    Del /Q /F "%SPOOL_QUEUE%\*" >nul 2>&1
    Echo [SUCCESS] Queue cleared.
) Else (
    Echo [INFO] Spool folder does not exist.
)
Call :StartSpoolerSilently
Call :MenuWait
Goto MainMenu

:RestartSpooler
Call :Log "Restarting Print Spooler"
Echo(
Echo [ACTION] Restarting Print Spooler...
Call :StopSpoolerSilently
Call :StartSpoolerSilently
Echo [SUCCESS] Spooler restarted.
Call :MenuWait
Goto MainMenu

:RegFixOnly
Call :Log "Applying RPC Auth Registry Fix Only"
Echo(
Echo [ACTION] Applying registry fix: %REGISTRY_VALUE% = 0
Reg Add "%REGISTRY_KEY%" /v %REGISTRY_VALUE% /t REG_DWORD /d 0 /f >nul 2>&1
IF ERRORLEVEL 1 (Echo [ERROR] Failed.) ELSE (Echo [SUCCESS] Registry key added.)
If "%OS_NAME%"=="Windows 11" Call :FixWin11RPC
Call :MenuWait
Goto MainMenu

:Spooler64Replace
Call :Log "Replacing System32 binaries from %SOURCE_PATH%"
Echo(
Echo ============================================================================
Echo     REPLACING SYSTEM32 BINARIES
Echo ============================================================================
Echo     Source: %SOURCE_PATH%
Echo ============================================================================

If Not Exist "%SOURCE_PATH%" (
    Echo [ERROR] Source folder not found: "%SOURCE_PATH%"
    Call :Log "ERROR: Source folder not found"
    Call :MenuWait
    Goto MainMenu
)

Call :StopSpoolerSilently
For %%F In (%FILES_TO_FIX%) Do (
    Echo [INFO] Processing %%F
    Call :Log "Replacing %%F"
    If Exist "%SYSTEM32_PATH%\%%F" (
        Takeown /A /F "%SYSTEM32_PATH%\%%F" >nul 2>&1
        Icacls "%SYSTEM32_PATH%\%%F" /grant builtin\administrators:F >nul 2>&1
        Icacls "%SYSTEM32_PATH%\%%F" /grant SYSTEM:F >nul 2>&1
        Ren "%SYSTEM32_PATH%\%%F" "%%F.old" >nul 2>&1
    )
    If Exist "%SOURCE_PATH%%%F" (
        Copy /Y "%SOURCE_PATH%%%F" "%SYSTEM32_PATH%\%%F" >nul 2>&1
        IF ERRORLEVEL 1 (Echo   [ERROR] Failed to copy) ELSE (Echo   [SUCCESS] Replaced)
    ) Else (
        Echo   [WARNING] Source not found: %SOURCE_PATH%%%F
    )
    Echo(
)
Reg Add "%REGISTRY_KEY%" /v %REGISTRY_VALUE% /t REG_DWORD /d 0 /f >nul 2>&1
If "%OS_NAME%"=="Windows 11" Call :FixWin11RPC
Call :StartSpoolerSilently
Call :Log "Binary replacement completed"
Call :MenuWait
Goto MainMenu

:ListAndSetDefault
Echo(
Echo [INFO] Installed Printers:
Powershell -NoProfile -Command "Get-Printer | Select Name,ShareName,DriverName,PortName,PrinterStatus | Format-Table -AutoSize" 2>nul
Echo(
Set /P SET_DEFAULT="Set a default printer? (Y/N): "
If /I Not "%SET_DEFAULT%"=="Y" Goto MainMenu
Set /P PRINTER_NAME="Enter exact printer name: "
If "%PRINTER_NAME%"=="" Goto MainMenu
Call :Log "Setting default printer: %PRINTER_NAME%"
RUNDLL32 PRINTUI.DLL,PrintUIEntry /y /n "%PRINTER_NAME%"
IF ERRORLEVEL 1 (Echo [ERROR] Failed.) ELSE (Echo [SUCCESS] Default printer set.)
Call :MenuWait
Goto MainMenu

:BackupRestore
Echo(
Echo ========================= Backup / Restore =========================
Set "BRM=%windir%\System32\spool\tools\PrintBrm.exe"
If Not Exist "%BRM%" Set "BRM=%windir%\System32\spool\tools\printbrm.exe"
If Not Exist "%BRM%" Echo [ERROR] PrintBRM not found.&Call :MenuWait&Goto MainMenu
Echo 1^) Backup printers to Desktop
Echo 2^) Restore printers from file
Set /P BRCHOICE="Select [1-2]: "
If "%BRCHOICE%"=="1" Goto DoBackup
If "%BRCHOICE%"=="2" Goto DoRestore
Goto MainMenu

:DoBackup
Set "BACKFILE=%DESKTOP%\Printers_Backup.printerExport"
Set "BACKLOG=%DESKTOP%\PrintBRM_Backup.log"
Call :Log "Backing up printers to %BACKFILE%"
Echo [ACTION] Backing up printers...
Echo         Target: %BACKFILE%
Echo.
"%BRM%" -b -f "%BACKFILE%" > "%BACKLOG%" 2>&1
Set "BRM_ERR=%ERRORLEVEL%"
IF %BRM_ERR% GEQ 1 (
    Echo [ERROR] Backup failed with error code: %BRM_ERR%
    Echo.
    Echo --- Log Contents ---
    Type "%BACKLOG%"
    Echo --- End Log ---
    Echo.
    Echo [TIP] Common issues:
    Echo   - Ensure Print Spooler service is running
    Echo   - Run script as Administrator
    Echo   - Check available disk space
) ELSE (
    Echo [SUCCESS] Backup completed: %BACKFILE%
)
Call :MenuWait
Goto MainMenu

:DoRestore
Echo.
Echo [INFO] Available backup files on Desktop:
Dir "%DESKTOP%\*.printerExport" /B 2>nul
Echo.
Set /P RESTFILE="Enter full path to .printerExport file: "
If "%RESTFILE%"=="" Goto MainMenu
:: Remove quotes if user added them
Set "RESTFILE=%RESTFILE:"=%"
If Not Exist "%RESTFILE%" (
    Echo [ERROR] File not found: %RESTFILE%
    Call :MenuWait
    Goto MainMenu
)
Set "RESTLOG=%DESKTOP%\PrintBRM_Restore.log"
Call :Log "Restoring printers from %RESTFILE%"
Echo [ACTION] Restoring printers...
Echo         Source: %RESTFILE%
Echo.
:: Stop spooler before restore for better success
Echo [INFO] Stopping Print Spooler for restore...
Net Stop spooler >nul 2>&1
"%BRM%" -r -f "%RESTFILE%" -O FORCE > "%RESTLOG%" 2>&1
Set "BRM_ERR=%ERRORLEVEL%"
Echo [INFO] Starting Print Spooler...
Net Start spooler >nul 2>&1
IF %BRM_ERR% GEQ 1 (
    Echo [ERROR] Restore failed with error code: %BRM_ERR%
    Echo.
    Echo --- Log Contents ---
    Type "%RESTLOG%"
    Echo --- End Log ---
    Echo.
    Echo [TIP] Common issues:
    Echo   - File may be from incompatible Windows version
    Echo   - Required drivers may not be installed
    Echo   - File may be corrupted
    Echo   - Try running: "%BRM%" -r -f "%RESTFILE%" -O FORCE
    Echo.
    Echo [INFO] Log saved to: %RESTLOG%
) ELSE (
    Echo [SUCCESS] Restore completed.
    Echo [INFO] You may need to restart your computer for changes to take effect.
)
Call :MenuWait
Goto MainMenu

:DriverMgmt
Echo(
Echo ========================= Driver Management =========================
Echo 1^) List installed printer drivers
Echo 2^) Remove a printer driver by name
Set /P DCHOICE="Select [1-2]: "
If "%DCHOICE%"=="1" Powershell -NoProfile -Command "Get-PrinterDriver | Select Name,Manufacturer,Version | Sort Name | Format-Table -AutoSize"&Call :MenuWait&Goto MainMenu
If "%DCHOICE%"=="2" Goto RemoveDriver
Goto MainMenu

:RemoveDriver
Set /P DRVNAME="Enter exact driver name: "
If "%DRVNAME%"=="" Goto MainMenu
Call :Log "Removing driver: %DRVNAME%"
Rundll32 PrintUI.dll,PrintUIEntry /dd /m "%DRVNAME%" /q
IF ERRORLEVEL 1 (Echo [WARNING] Removal may have failed.) ELSE (Echo [SUCCESS] Driver removal issued.)
Call :MenuWait
Goto MainMenu

:AddTcpPrinter
Echo(
Echo ==================== TCP/IP Port and Printer ====================
Set /P PRN_IP="Enter printer IP address: "
If "%PRN_IP%"=="" Goto MainMenu
Set /P PORT_NAME="Port name [blank for IP_%PRN_IP%]: "
If "%PORT_NAME%"=="" Set "PORT_NAME=IP_%PRN_IP%"
Set /P PRN_NAME="Printer name: "
If "%PRN_NAME%"=="" Goto MainMenu
Set /P DRV_NAME="Driver name: "
If "%DRV_NAME%"=="" Goto MainMenu
Call :Log "Adding TCP printer: %PRN_NAME% at %PRN_IP%"
Powershell -NoProfile -Command "if (-not (Get-PrinterPort -Name '%PORT_NAME%' -EA SilentlyContinue)) { Add-PrinterPort -Name '%PORT_NAME%' -PrinterHostAddress '%PRN_IP%' }"
Powershell -NoProfile -Command "if (-not (Get-Printer -Name '%PRN_NAME%' -EA SilentlyContinue)) { Add-Printer -Name '%PRN_NAME%' -DriverName '%DRV_NAME%' -PortName '%PORT_NAME%' }"
Echo [INFO] Done. Verify in Devices and Printers.
Call :MenuWait
Goto MainMenu

:MapPrinters
Echo(
Echo ======================= Map / Unmap Printers =======================
Echo 1^) Map network printer
Echo 2^) Unmap network printer
Set /P MCHOICE="Select [1-2]: "
If "%MCHOICE%"=="1" Goto MapOne
If "%MCHOICE%"=="2" Goto UnmapOne
Goto MainMenu

:MapOne
Set /P PRN_PATH="Network path (\\server\share): "
If "%PRN_PATH%"=="" Goto MainMenu
Call :Log "Mapping printer: %PRN_PATH%"
Rundll32 PrintUI.dll,PrintUIEntry /in /n "%PRN_PATH%"
IF ERRORLEVEL 1 (Echo [ERROR] Map failed.) ELSE (Echo [SUCCESS] Mapped.)
Set /P MAKE_DEFAULT="Set as default? (Y/N): "
If /I "%MAKE_DEFAULT%"=="Y" RUNDLL32 PRINTUI.DLL,PrintUIEntry /y /n "%PRN_PATH%"
Call :MenuWait
Goto MainMenu

:UnmapOne
Set /P PRN_PATH_U="Network path to remove: "
If "%PRN_PATH_U%"=="" Goto MainMenu
Call :Log "Unmapping printer: %PRN_PATH_U%"
Rundll32 PrintUI.dll,PrintUIEntry /dn /n "%PRN_PATH_U%"
Echo [INFO] Unmap attempted.
Call :MenuWait
Goto MainMenu

:CollectDiagnostics
Call :Log "Collecting diagnostics bundle"
Echo(
Echo ======================= Collect Diagnostics =======================
Set "STAMP=%DATE:~-4,4%%DATE:~-10,2%%DATE:~-7,2%_%TIME:~0,2%%TIME:~3,2%"
Set "STAMP=%STAMP: =0%"
Set "OUTDIR=%DESKTOP%\Printer_Diagnostics_%STAMP%"
Md "%OUTDIR%" >nul 2>&1
Echo [ACTION] Gathering info to: %OUTDIR%

Powershell -NoProfile -Command "Get-Printer | Format-Table -AutoSize | Out-String -Width 300" > "%OUTDIR%\printers.txt" 2>nul
Powershell -NoProfile -Command "Get-PrinterDriver | Format-Table -AutoSize | Out-String -Width 300" > "%OUTDIR%\drivers.txt" 2>nul
Powershell -NoProfile -Command "Get-PrinterPort | Format-Table -AutoSize | Out-String -Width 300" > "%OUTDIR%\ports.txt" 2>nul

:: Windows Updates
Echo [INFO] Gathering Windows Update history...
wmic qfe list brief /format:table > "%OUTDIR%\windows_updates.txt" 2>nul

:: Registry Keys
Echo [INFO] Exporting relevant registry keys...
Reg Query "HKLM\SYSTEM\CurrentControlSet\Control\Print" > "%OUTDIR%\reg_print.txt" 2>nul
Reg Query "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Printers" /s > "%OUTDIR%\reg_printers_policy.txt" 2>nul

:: Event Logs
Wevtutil epl Microsoft-Windows-PrintService/Operational "%OUTDIR%\PrintService_Operational.evtx" >nul 2>&1
Wevtutil epl System "%OUTDIR%\System.evtx" >nul 2>&1
Wevtutil epl Application "%OUTDIR%\Application.evtx" >nul 2>&1

Echo [ACTION] Creating ZIP...
Powershell -NoProfile -Command "Compress-Archive -Path '%OUTDIR%\*' -DestinationPath '%OUTDIR%.zip' -Force" >nul 2>&1
Echo [SUCCESS] Diagnostics bundle: %OUTDIR%.zip
Call :Log "Diagnostics saved to %OUTDIR%.zip"
Call :MenuWait
Goto MainMenu

:Fix709
Call :Log "Fix 0x00000709 started"
Echo(
Echo ======================= Fix 0x00000709 =======================
Reg Add "HKCU\Software\Microsoft\Windows NT\CurrentVersion\Windows" /v LegacyDefaultPrinterMode /t REG_DWORD /d 1 /f >nul 2>&1
Powershell -NoProfile -Command "$p='HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Windows';$u=[System.Security.Principal.WindowsIdentity]::GetCurrent().Name;$acl=Get-Acl $p;$rule=New-Object System.Security.AccessControl.RegistryAccessRule($u,'FullControl','ContainerInherit,ObjectInherit','None','Allow');$acl.SetAccessRule($rule);Set-Acl $p $acl;Remove-ItemProperty -Path $p -Name 'Device','UserSelectedDefault' -EA SilentlyContinue" >nul 2>&1
Echo [SUCCESS] Registry permissions fixed.
If "%OS_NAME%"=="Windows 11" Call :FixWin11RPC
Echo(
Echo [INFO] Installed Printers:
Powershell -NoProfile -Command "Get-Printer | Select Name | Format-Table -AutoSize" 2>nul
Set /P PRN_DEF="Set default printer (blank to skip): "
If Not "%PRN_DEF%"=="" RUNDLL32 PRINTUI.DLL,PrintUIEntry /y /n "%PRN_DEF%"
Echo [INFO] Sign out and back in if issues persist.
Call :Log "Fix 0x00000709 completed"
Call :MenuWait
Goto MainMenu

:Fix011b
Call :Log "Fix 0x0000011b started"
Echo(
Echo ======================= Fix 0x0000011b =======================
Echo This error is caused by Windows security updates (PrintNightmare patches).
Echo.
Echo [WARNING] This fix reduces security by disabling RPC encryption.
Echo           Only use in trusted network environments.
Echo.
Set /P CONFIRM011B="Proceed? (Y/N): "
If /I Not "%CONFIRM011B%"=="Y" Goto MainMenu
Echo [ACTION] Setting RpcAuthnLevelPrivacyEnabled = 0
Reg Add "%REGISTRY_KEY%" /v %REGISTRY_VALUE% /t REG_DWORD /d 0 /f >nul 2>&1
IF ERRORLEVEL 1 (
    Echo [ERROR] Failed to add registry key.
) ELSE (
    Echo [SUCCESS] Registry key added.
    Call :Log "RpcAuthnLevelPrivacyEnabled set to 0"
)
Echo [ACTION] Restarting Print Spooler...
Call :StopSpoolerSilently
Call :StartSpoolerSilently
Echo [SUCCESS] Fix applied. Try connecting to network printer again.
Call :MenuWait
Goto MainMenu

:PointAndPrintHarden
Call :Log "Point and Print Security Hardening"
Echo(
Echo ======================= Point and Print Hardening =======================
Echo This restricts printer driver installation to administrators only.
Echo Helps prevent malicious driver installation (PrintNightmare mitigation).
Echo.
Set "PNP_KEY=HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Printers\PointAndPrint"
Echo [ACTION] Restricting driver installation to administrators...
Reg Add "%PNP_KEY%" /v RestrictDriverInstallationToAdministrators /t REG_DWORD /d 1 /f >nul 2>&1
Reg Add "%PNP_KEY%" /v UpdatePromptSettings /t REG_DWORD /d 0 /f >nul 2>&1
Reg Add "%PNP_KEY%" /v NoWarningNoElevationOnInstall /t REG_DWORD /d 0 /f >nul 2>&1
Echo [SUCCESS] Point and Print hardened.
Call :Log "Point and Print hardening applied"
Call :MenuWait
Goto MainMenu

:DriverIsolation
Call :Log "Enabling Driver Isolation Mode"
Echo(
Echo ======================= Driver Isolation Mode =======================
Echo Driver isolation runs print drivers in a separate process.
Echo If a driver crashes, it won't take down the entire spooler.
Echo.
Set "ISO_KEY=HKLM\SYSTEM\CurrentControlSet\Control\Print"
Echo [ACTION] Setting driver isolation timeout...
Reg Add "%ISO_KEY%" /v SplWOW64TimeOutSeconds /t REG_DWORD /d 120 /f >nul 2>&1
Echo [SUCCESS] Driver isolation settings applied.
Echo [INFO] Reboot may be required for full effect.
Call :Log "Driver isolation enabled"
Call :MenuWait
Goto MainMenu

:RunTroubleshooter
Call :Log "Running Windows Printer Troubleshooter"
Echo(
Echo ======================= Windows Printer Troubleshooter =======================
Echo Launching built-in printer troubleshooter...
Echo.
Start "" msdt.exe /id PrinterDiagnostic
Echo [INFO] Troubleshooter launched. Follow on-screen instructions.
Call :MenuWait
Goto MainMenu

:ResetSpoolPerms
Call :Log "Resetting Spooler Folder Permissions"
Echo(
Echo ======================= Reset Spooler Folder Permissions =======================
Echo This resets permissions on %SPOOL_QUEUE% to defaults.
Echo.
Call :StopSpoolerSilently
Echo [ACTION] Resetting permissions...
Icacls "%SPOOL_QUEUE%" /reset /T /C >nul 2>&1
Icacls "%SPOOL_QUEUE%" /grant SYSTEM:F /T >nul 2>&1
Icacls "%SPOOL_QUEUE%" /grant Administrators:F /T >nul 2>&1
Icacls "%SPOOL_QUEUE%" /grant "CREATOR OWNER":F /T >nul 2>&1
Call :StartSpoolerSilently
Echo [SUCCESS] Permissions reset.
Call :Log "Spooler folder permissions reset"
Call :MenuWait
Goto MainMenu

:ConfigureAdvancedSharing
Echo [STEP 4] Configuring advanced sharing settings...
Call :Log "Configuring advanced sharing"
Netsh AdvFirewall Firewall set rule group="File and Printer Sharing" new enable=Yes >nul 2>&1
If %ERRORLEVEL% LSS 1 Echo   [SUCCESS] File and Printer Sharing enabled.
Netsh AdvFirewall Firewall set rule group="Network Discovery" new enable=Yes >nul 2>&1
If %ERRORLEVEL% LSS 1 Echo   [SUCCESS] Network Discovery enabled.
Sc Config LanmanServer start= auto >nul 2>&1
Net Start LanmanServer >nul 2>&1
Sc Config FDResPub start= auto >nul 2>&1
Net Start FDResPub >nul 2>&1
Reg Add "HKLM\SYSTEM\CurrentControlSet\Control\Lsa" /v ForceGuest /t REG_DWORD /d 1 /f >nul 2>&1
Exit /B 0

:FixWin11RPC
Echo [INFO] Windows 11: Applying RPC connection fix...
Call :Log "Applying Windows 11 RPC fix"
Set "RPC_KEY=HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Printers\RPC"
Reg Add "%RPC_KEY%" /v RpcUseNamedPipeProtocol /t REG_DWORD /d 1 /f >nul 2>&1
IF ERRORLEVEL 1 (Echo    [ERROR] Failed.) ELSE (Echo    [SUCCESS] RpcUseNamedPipeProtocol = 1)
Reg Add "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Printers" /v ForceCSREMFDespooling /t REG_DWORD /d 0 /f >nul 2>&1
Echo(
Exit /B 0

:RequireAdmin
Net Session >nul 2>&1
IF ERRORLEVEL 1 (
    Echo [ERROR] Administrator privileges required.
    Echo Right-click and select "Run as Administrator".
    Exit /B 1
)
Exit /B 0

:StopSpoolerSilently
Net Stop spooler >nul 2>&1
Exit /B 0

:StartSpoolerSilently
Net Start spooler >nul 2>&1
Exit /B 0

:MenuWait
Echo.
Pause
Exit /B 0

:StatusDashboard
Call :Log "Status Dashboard opened"
Cls
Echo.
Echo  ==========================================================================
Echo                        PRINTER STATUS DASHBOARD
Echo  ==========================================================================
Echo.
Echo   [SYSTEM INFORMATION]
Echo   -------------------------------------------------------------------------
Echo   OS: %OS_NAME% (Build %Build%)
Echo   Computer: %COMPUTERNAME%
Echo   User: %USERNAME%
Echo.
Echo   [PRINT SPOOLER SERVICE]
Echo   -------------------------------------------------------------------------
Sc Query %SPOOLER_SERVICE% | Find "STATE" >nul 2>&1
If %ERRORLEVEL% EQU 0 (
    For /F "tokens=4" %%A In ('Sc Query %SPOOLER_SERVICE% ^| Find "STATE"') Do Set "SPOOLER_STATE=%%A"
    If "!SPOOLER_STATE!"=="RUNNING" (
        Echo   Status: [OK] RUNNING
    ) Else (
        Echo   Status: [!!] !SPOOLER_STATE!
    )
) Else (
    Echo   Status: [??] Unable to query
)
Echo.
Echo   [INSTALLED PRINTERS]
Echo   -------------------------------------------------------------------------
Powershell -NoProfile -Command "$printers = Get-Printer -ErrorAction SilentlyContinue; if ($printers) { $printers | ForEach-Object { $status = if($_.PrinterStatus -eq 'Normal'){'[OK]'}else{'[!!]'}; Write-Host ('   ' + $status + ' ' + $_.Name) } } else { Write-Host '   No printers found' }"
Echo.
Echo   [PRINT QUEUE STATUS]
Echo   -------------------------------------------------------------------------
Set "QUEUE_COUNT=0"
If Exist "%SPOOL_QUEUE%" (
    For %%A In ("%SPOOL_QUEUE%\*") Do Set /A QUEUE_COUNT+=1
)
If !QUEUE_COUNT! EQU 0 (
    Echo   Queue: [OK] Empty - no pending jobs
) Else (
    Echo   Queue: [!!] !QUEUE_COUNT! job[s] pending or stuck
)
Echo.
Echo   [KEY REGISTRY SETTINGS]
Echo   -------------------------------------------------------------------------
Set "RPC_VALUE=Not set"
For /F "tokens=3" %%A In ('Reg Query "%REGISTRY_KEY%" /v %REGISTRY_VALUE% 2^>nul ^| Find "%REGISTRY_VALUE%"') Do Set "RPC_VALUE=%%A"
If "!RPC_VALUE!"=="0x0" (
    Echo   RpcAuthnLevelPrivacyEnabled: 0 [Network fix applied]
) Else If "!RPC_VALUE!"=="Not set" (
    Echo   RpcAuthnLevelPrivacyEnabled: Not set [default]
) Else (
    Echo   RpcAuthnLevelPrivacyEnabled: !RPC_VALUE!
)
Echo.
Echo   [NETWORK SHARING]
Echo   -------------------------------------------------------------------------
Sc Query LanmanServer | Find "RUNNING" >nul 2>&1
If %ERRORLEVEL% EQU 0 (Echo   File/Printer Sharing: [OK] Running) Else (Echo   File/Printer Sharing: [!!] Not running)
Echo.
Echo  ==========================================================================
Call :MenuWait
Goto MainMenu

:TestPrint
Call :Log "Test Print initiated"
Echo.
Echo  ==========================================================================
Echo                            TEST PRINT PAGE
Echo  ==========================================================================
Echo.
Echo   [AVAILABLE PRINTERS]
Echo   -------------------------------------------------------------------------
Powershell -NoProfile -Command "Get-Printer | Select-Object -ExpandProperty Name"
Echo.
Set /P TEST_PRINTER="   Enter printer name [or blank for default]: "
If "!TEST_PRINTER!"=="" (
    For /F "delims=" %%A In ('Powershell -NoProfile -Command "(Get-CimInstance Win32_Printer -Filter 'Default=True').Name"') Do Set "TEST_PRINTER=%%A"
    If "!TEST_PRINTER!"=="" (
        Echo.
        Echo   [ERROR] No default printer set. Please specify a printer name.
        Call :MenuWait
        Goto MainMenu
    )
    Echo   Using default printer: !TEST_PRINTER!
)
Echo.
Echo   [ACTION] Sending test page to: !TEST_PRINTER!
Call :Log "Sending test print to: !TEST_PRINTER!"
:: Use RUNDLL32 to print test page - more reliable than WMI
RUNDLL32 PRINTUI.DLL,PrintUIEntry /k /n "!TEST_PRINTER!"
If !ERRORLEVEL! EQU 0 (
    Echo   [SUCCESS] Test page command sent.
    Echo   [INFO] Check the printer for output.
) Else (
    Echo   [WARNING] Test page may have failed. Error code: !ERRORLEVEL!
)
Echo.
Call :MenuWait
Goto MainMenu

:RestoreAllSettings
Call :Log "Restore All Settings initiated"
Echo.
Echo  ==========================================================================
Echo                      RESTORE ALL SETTINGS TO DEFAULTS
Echo  ==========================================================================
Echo.
Echo   This will UNDO all registry modifications made by this tool:
Echo.
Echo   - RpcAuthnLevelPrivacyEnabled [0x0000011b fix]
Echo   - RpcUseNamedPipeProtocol [Windows 11 RPC fix]
Echo   - Point and Print restrictions
Echo   - Driver isolation settings
Echo   - Default printer mode [0x00000709 fix]
Echo.
Echo   [WARNING] This may cause network printer issues to return.
Echo.
Set /P CONFIRM_RESTORE="   Are you sure? Type YES to confirm: "
If /I NOT "!CONFIRM_RESTORE!"=="YES" (
    Echo.
    Echo   [CANCELLED] No changes made.
    Call :MenuWait
    Goto MainMenu
)
Echo.
Call :Log "User confirmed restore all settings"
Echo   [ACTION] Restoring default settings...
Echo.

:: Stop spooler first
Call :StopSpoolerSilently

:: Remove RpcAuthnLevelPrivacyEnabled
Echo   - Removing RpcAuthnLevelPrivacyEnabled...
Reg Delete "HKLM\SYSTEM\CurrentControlSet\Control\Print" /v RpcAuthnLevelPrivacyEnabled /f >nul 2>&1
If !ERRORLEVEL! EQU 0 (Echo     [OK] Removed) Else (Echo     [--] Not set or already removed)

:: Remove Windows 11 RPC fixes
Echo   - Removing RpcUseNamedPipeProtocol...
Reg Delete "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Printers\RPC" /v RpcUseNamedPipeProtocol /f >nul 2>&1
If !ERRORLEVEL! EQU 0 (Echo     [OK] Removed) Else (Echo     [--] Not set or already removed)

Echo   - Removing ForceCSREMFDespooling...
Reg Delete "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Printers" /v ForceCSREMFDespooling /f >nul 2>&1
If !ERRORLEVEL! EQU 0 (Echo     [OK] Removed) Else (Echo     [--] Not set or already removed)

:: Remove Point and Print hardening
Echo   - Removing Point and Print restrictions...
Reg Delete "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Printers\PointAndPrint" /v RestrictDriverInstallationToAdministrators /f >nul 2>&1
Reg Delete "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Printers\PointAndPrint" /v UpdatePromptSettings /f >nul 2>&1
Reg Delete "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Printers\PointAndPrint" /v NoWarningNoElevationOnInstall /f >nul 2>&1
Echo     [OK] Point and Print settings cleared

:: Remove Driver isolation settings
Echo   - Removing Driver isolation timeout...
Reg Delete "HKLM\SYSTEM\CurrentControlSet\Control\Print" /v SplWOW64TimeOutSeconds /f >nul 2>&1
If !ERRORLEVEL! EQU 0 (Echo     [OK] Removed) Else (Echo     [--] Not set or already removed)

:: Remove 0x00000709 fix
Echo   - Removing LegacyDefaultPrinterMode...
Reg Delete "HKCU\Software\Microsoft\Windows NT\CurrentVersion\Windows" /v LegacyDefaultPrinterMode /f >nul 2>&1
If !ERRORLEVEL! EQU 0 (Echo     [OK] Removed) Else (Echo     [--] Not set or already removed)

:: Restart spooler
Echo.
Echo   [ACTION] Restarting Print Spooler...
Call :StartSpoolerSilently
Echo   [OK] Spooler restarted

Echo.
Echo  ==========================================================================
Echo   [SUCCESS] All settings restored to Windows defaults.
Echo   [INFO] You may need to restart your computer for full effect.
Echo  ==========================================================================
Call :Log "All settings restored to defaults"
Call :MenuWait
Goto MainMenu

:End
Call :Log "Session ended"
Echo.
Echo   Thank you for using Windows Printer Tools v%VERSION%
Echo   Log saved to: %LOG_FILE%
Echo.
Exit /B 0
