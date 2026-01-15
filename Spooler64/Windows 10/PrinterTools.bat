@Echo off
SetLocal EnableDelayedExpansion

:: ============================================================================
:: Windows Printer Tools (Spooler64 Edition)
:: ============================================================================
:: Tools included:
:: 1) Full Spooler Repair (stop, fix perms, backup, reg fix, restart)
:: 2) Clear Print Queue
:: 3) Restart Print Spooler
:: 4) Apply RPC Auth Registry Fix Only
:: 5) Replace System32 binaries with ones from this Spooler64 folder
:: 6) List Printers / Set Default Printer
:: 7) Backup / Restore printers (PrintBRM)
:: 8) Driver management (list/remove)
:: 9) Create TCP/IP port and add printer
:: 10) Map / Unmap network printers
:: 11) Collect diagnostics bundle
:: 12) Fix 0x00000709 default printer error
:: ============================================================================

:: Configuration
Set "SPOOLER_SERVICE=spooler"
Set "SYSTEM32_PATH=C:\Windows\System32"
Set "SPOOL_QUEUE=C:\Windows\System32\spool\PRINTERS"
Set "REGISTRY_KEY=HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Print"
Set "REGISTRY_VALUE=RpcAuthnLevelPrivacyEnabled"
Set "FILES_TO_FIX=win32spl.dll localspl.dll spoolsv.exe"
Set "SOURCE_PATH=%~dp0"
Set "DESKTOP=%USERPROFILE%\Desktop"

:: UI header
Color 0A
Title Windows Printer Tools (Spooler64)

:: Ensure elevated
Call :RequireAdmin || (Pause & Exit /B 1)

:MainMenu
Cls
Echo ============================================================================
Echo                     WINDOWS PRINTER TOOLS [SPOOLER64]
Echo ============================================================================
Echo @github.com/zelsaddr
Echo ============================================================================
Echo  1^) Full Spooler Repair            - Comprehensive fix incl. sharing settings
Echo  2^) Clear Print Queue only         - Deletes stuck print jobs
Echo  3^) Restart Print Spooler          - Stops and starts spooler service
Echo  4^) Apply RPC Auth Reg Fix only    - Sets RpcAuthnLevelPrivacyEnabled=0
Echo  5^) Replace System32 from folder   - Backs up and copies Spooler64 binaries
Echo  6^) List printers / Set default    - Shows printers and set default
Echo  7^) Backup / Restore printers      - Export or import via PrintBRM
Echo  8^) Driver management              - List or remove a driver
Echo  9^) Add TCP/IP port and printer    - Create port and attach driver
Echo  10^) Map / Unmap network printers  - \\server\printer add/remove
Echo  11^) Collect diagnostics bundle     - Zip logs to Desktop
Echo  12^) Fix 0x00000709 default error  - Repair registry and set default
Echo  0^) Exit
Echo ---------------------------------------------------------------------------
Set /P MENU_CHOICE="Select an option [0-12]: "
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
If "%MENU_CHOICE%"=="0" Goto End
Echo(
Echo [ERROR] Invalid selection. Try again.
Timeout /T 1 >nul
Goto MainMenu

:: =============================[ Subroutines ]=================================

:FullFix
Echo(
Echo ============================================================================
Echo                    FULL SPOOLER REPAIR STARTED
Echo ============================================================================
Echo This will stop spooler, fix permissions, backup, apply reg fix, configure
Echo advanced sharing, and restart the spooler.
Echo(

:: STEP 1: Stop service
Echo [STEP 1] Stopping Print Spooler service...
Net Stop %SPOOLER_SERVICE% >nul 2>&1
Set "RC=%ERRORLEVEL%"
If %RC% GEQ 1 Echo [WARNING] Could not stop Print Spooler service (may already be stopped).
If %RC% LSS 1 Echo [SUCCESS] Print Spooler service stopped successfully.
Echo(

:: STEP 2: Fix critical files
Echo [STEP 2] Fixing critical spooler files...
For %%F In (%FILES_TO_FIX%) Do Call :ProcessFile "%%F"
Echo(

:: STEP 3: Registry fix (RPC privacy)
Echo [STEP 3] Adding registry fix for RPC authentication...
Echo --------------------------------------------------------------------------
Echo Adding registry key: %REGISTRY_VALUE% = 0
Echo --------------------------------------------------------------------------
Reg Add "%REGISTRY_KEY%" /v %REGISTRY_VALUE% /t REG_DWORD /d 0 /f >nul 2>&1
IF ERRORLEVEL 1 (
    Echo [ERROR] Failed to add registry key.
) ELSE (
    Echo [SUCCESS] Registry key added successfully.
)
Echo(

:: STEP 4: Configure advanced sharing for File and Printer Sharing (no password)
Call :ConfigureAdvancedSharing
Echo(

:: STEP 5: Restart service
Echo [STEP 5] Restarting Print Spooler service...
Net Start %SPOOLER_SERVICE% >nul 2>&1
IF ERRORLEVEL 1 (
    Echo [WARNING] Could not start Print Spooler service automatically.
    Echo [INFO] You may need to start it manually from Services.
) ELSE (
    Echo [SUCCESS] Print Spooler service started successfully.
)
Echo(

Echo ============================================================================
Echo                    FULL SPOOLER REPAIR COMPLETED
Echo ============================================================================
Call :MenuWait
Goto MainMenu

:ProcessFile
Set "FILE_NAME=%~1"
Echo [INFO] Processing: %FILE_NAME%
Set "TARGET=%SYSTEM32_PATH%\%FILE_NAME%"
IF NOT EXIST "%TARGET%" Echo   [WARNING] File %FILE_NAME% not found in %SYSTEM32_PATH%&Echo(&Goto :eof
Echo   - Taking ownership...
Takeown /A /F "%TARGET%" >nul 2>&1
Echo   - Granting permissions...
Icacls "%TARGET%" /grant builtin\administrators:F >nul 2>&1
Icacls "%TARGET%" /grant SYSTEM:F >nul 2>&1
Echo   - Creating backup...
Ren "%TARGET%" "%FILE_NAME%.old" >nul 2>&1
IF ERRORLEVEL 1 Echo   [WARNING] Could not rename %FILE_NAME% (may already be backed up.)
IF NOT ERRORLEVEL 1 Echo   [SUCCESS] %FILE_NAME% processed successfully.
Echo(
Goto :eof

:ClearQueue
Echo(
Echo [ACTION] Clearing print queue at: %SPOOL_QUEUE%
Call :StopSpoolerSilently
If Not Exist "%SPOOL_QUEUE%" (
    Echo [INFO] Spool queue folder does not exist.
) Else (
    Echo   - Deleting pending jobs...
    Del /Q /F "%SPOOL_QUEUE%\*" >nul 2>&1
    Echo   - Queue cleared.
)
Call :StartSpoolerSilently
Call :MenuWait
Goto MainMenu

:RestartSpooler
Echo(
Echo [ACTION] Restarting Print Spooler...
Call :StopSpoolerSilently
Call :StartSpoolerSilently
Call :MenuWait
Goto MainMenu

:RegFixOnly
Echo(
Echo [ACTION] Applying only registry fix: %REGISTRY_VALUE% = 0
Reg Add "%REGISTRY_KEY%" /v %REGISTRY_VALUE% /t REG_DWORD /d 0 /f >nul 2>&1
IF ERRORLEVEL 1 (
    Echo [ERROR] Failed to add registry key.
) ELSE (
    Echo [SUCCESS] Registry key added successfully.
)
Call :MenuWait
Goto MainMenu

:Spooler64Replace
Echo(
Echo ============================================================================
Echo     REPLACING SYSTEM32 BINARIES WITH FILES FROM: %SOURCE_PATH%
Echo ============================================================================
Call :StopSpoolerSilently
For %%F In (%FILES_TO_FIX%) Do (
    Echo [INFO] Processing %%F
    If Exist "%SYSTEM32_PATH%\%%F" (
        Echo   - Taking ownership
        Takeown /A /F "%SYSTEM32_PATH%\%%F" >nul 2>&1
        Echo   - Granting permissions
        Icacls "%SYSTEM32_PATH%\%%F" /grant builtin\administrators:F >nul 2>&1
        Icacls "%SYSTEM32_PATH%\%%F" /grant SYSTEM:F >nul 2>&1
        Echo   - Backing up to %%F.old
        Ren "%SYSTEM32_PATH%\%%F" "%%F.old" >nul 2>&1
    ) Else (
        Echo   [WARNING] Original not found in System32: %%F
    )

    If Exist "%SOURCE_PATH%%%F" (
        Echo   - Copying replacement from Spooler64
        Copy /Y "%SOURCE_PATH%%%F" "%SYSTEM32_PATH%\%%F" >nul 2>&1
        IF ERRORLEVEL 1 (
            Echo   [ERROR] Failed to copy %%F
        ) ELSE (
            Echo   [SUCCESS] Replaced %%F
        )
    ) Else (
        Echo   [WARNING] Replacement not found here: %SOURCE_PATH%%%F
    )
    Echo(
)
:: Registry fix for compatibility
Reg Add "%REGISTRY_KEY%" /v %REGISTRY_VALUE% /t REG_DWORD /d 0 /f >nul 2>&1
Call :StartSpoolerSilently
Echo(
Echo [INFO] Replacement operation finished.
Call :MenuWait
Goto MainMenu

:ListAndSetDefault
Echo(
Echo [INFO] Installed Printers:
Powershell -NoProfile -Command "Get-Printer | Select Name,ShareName,DriverName,PortName,PrinterStatus | Format-Table -AutoSize" 2>nul
Echo(
Set /P SET_DEFAULT="Do you want to set a default printer? (Y/N): "
If /I Not "%SET_DEFAULT%"=="Y" Goto MainMenu
Set /P PRINTER_NAME="Enter exact printer name: "
If "%PRINTER_NAME%"=="" Goto MainMenu
Echo [ACTION] Setting default printer to: %PRINTER_NAME%
RUNDLL32 PRINTUI.DLL,PrintUIEntry /y /n "%PRINTER_NAME%"
IF ERRORLEVEL 1 (
    Echo [ERROR] Failed to set default printer. Check the name and try again.
) ELSE (
    Echo [SUCCESS] Default printer set.
)
Call :MenuWait
Goto MainMenu

:BackupRestore
Echo(
Echo ========================= Backup / Restore =========================
Set "BRM=%windir%\System32\spool\tools\PrintBrm.exe"
If Not Exist "%BRM%" Set "BRM=%windir%\System32\spool\tools\printbrm.exe"
If Not Exist "%BRM%" Echo [ERROR] PrintBRM not found. This feature requires Windows PrintBRM.&Call :MenuWait&Goto MainMenu
Echo 1^) Backup printers to Desktop
Echo 2^) Restore printers from file
Set /P BRCHOICE="Select [1-2]: "
If "%BRCHOICE%"=="1" Goto DoBackup
If "%BRCHOICE%"=="2" Goto DoRestore
Goto MainMenu

:DoBackup
Set "BACKFILE=%DESKTOP%\Printers_Backup.printerExport"
Set "BACKLOG=%DESKTOP%\PrintBRM_Backup.log"
Echo [ACTION] Backing up printers to: %BACKFILE%
"%BRM%" -b -f "%BACKFILE%" > "%BACKLOG%" 2>&1
IF ERRORLEVEL 1 Echo [ERROR] Backup failed. See log: %BACKLOG%&Call :MenuWait&Goto MainMenu
Echo [SUCCESS] Backup completed: %BACKFILE%
Call :MenuWait
Goto MainMenu

:DoRestore
Set /P RESTFILE="Enter path to .printerExport file: "
If "%RESTFILE%"=="" Goto MainMenu
If Not Exist "%RESTFILE%" Echo [ERROR] File not found.&Call :MenuWait&Goto MainMenu
Set "RESTLOG=%DESKTOP%\PrintBRM_Restore.log"
Echo [ACTION] Restoring printers from: %RESTFILE%
"%BRM%" -r -f "%RESTFILE%" > "%RESTLOG%" 2>&1
IF ERRORLEVEL 1 Echo [ERROR] Restore failed. See log: %RESTLOG%&Call :MenuWait&Goto MainMenu
Echo [SUCCESS] Restore completed.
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
Set /P DRVNAME="Enter exact driver name (as shown in list): "
If "%DRVNAME%"=="" Goto MainMenu
Echo [ACTION] Attempting to remove driver: %DRVNAME%
Rundll32 PrintUI.dll,PrintUIEntry /dd /m "%DRVNAME%" /q
IF ERRORLEVEL 1 Echo [WARNING] Removal may have failed or driver in use.&Call :MenuWait&Goto MainMenu
Echo [SUCCESS] Driver removal command issued. Reboot may be required.
Call :MenuWait
Goto MainMenu

:AddTcpPrinter
Echo(
Echo ==================== TCP/IP Port and Printer ====================
Set /P PRN_IP="Enter printer IP address: "
If "%PRN_IP%"=="" Goto MainMenu
Set /P PORT_NAME="Enter port name [leave blank for IP_%PRN_IP%]: "
If "%PORT_NAME%"=="" Set "PORT_NAME=IP_%PRN_IP%"
Set /P PRN_NAME="Enter printer name: "
If "%PRN_NAME%"=="" Goto MainMenu
Set /P DRV_NAME="Enter installed driver name (from driver list): "
If "%DRV_NAME%"=="" Goto MainMenu
Echo [ACTION] Creating TCP/IP port: %PORT_NAME% for %PRN_IP%
Powershell -NoProfile -Command "if (-not (Get-PrinterPort -Name '%PORT_NAME%' -ErrorAction SilentlyContinue)) { Add-PrinterPort -Name '%PORT_NAME%' -PrinterHostAddress '%PRN_IP%' }"
Echo [ACTION] Adding printer: %PRN_NAME% on port %PORT_NAME%
Powershell -NoProfile -Command "if (-not (Get-Printer -Name '%PRN_NAME%' -ErrorAction SilentlyContinue)) { Add-Printer -Name '%PRN_NAME%' -DriverName '%DRV_NAME%' -PortName '%PORT_NAME%' }"
Echo Done. Verify the printer appears in Devices and Printers.
Call :MenuWait
Goto MainMenu

:MapPrinters
Echo(
Echo ======================= Map / Unmap Printers =======================
Echo 1^) Map network printer (\\\\server\\share)
Echo 2^) Unmap network printer
Set /P MCHOICE="Select [1-2]: "
If "%MCHOICE%"=="1" Goto MapOne
If "%MCHOICE%"=="2" Goto UnmapOne
Goto MainMenu

:MapOne
Set /P PRN_PATH="Enter network printer path \\server\share: "
If "%PRN_PATH%"=="" Goto MainMenu
Echo [ACTION] Mapping %PRN_PATH%
Rundll32 PrintUI.dll,PrintUIEntry /in /n "%PRN_PATH%"
IF ERRORLEVEL 1 Echo [ERROR] Map failed. Check path and access.&Call :MenuWait&Goto MainMenu
Set /P MAKE_DEFAULT="Set this as default? (Y/N): "
If /I "%MAKE_DEFAULT%"=="Y" RUNDLL32 PRINTUI.DLL,PrintUIEntry /y /n "%PRN_PATH%"
Call :MenuWait
Goto MainMenu

:UnmapOne
Set /P PRN_PATH_U="Enter network printer path to remove \\server\share: "
If "%PRN_PATH_U%"=="" Goto MainMenu
Echo [ACTION] Unmapping %PRN_PATH_U%
Rundll32 PrintUI.dll,PrintUIEntry /dn /n "%PRN_PATH_U%"
IF ERRORLEVEL 1 Echo [WARNING] Unmap may have failed or printer not found.
Call :MenuWait
Goto MainMenu

:CollectDiagnostics
Echo(
Echo ======================= Collect Diagnostics =======================
Set "STAMP=%DATE: =_%_%TIME::=_%"
Set "STAMP=%STAMP:/=_%"
Set "STAMP=%STAMP:.=_%"
Set "OUTDIR=%DESKTOP%\Printer_Diagnostics_%STAMP%"
Md "%OUTDIR%" >nul 2>&1
Echo [ACTION] Gathering printer info to: %OUTDIR%
Powershell -NoProfile -Command "Get-Printer | Sort Name | Format-Table -AutoSize | Out-String -Width 300" > "%OUTDIR%\printers.txt" 2>nul
Powershell -NoProfile -Command "Get-PrinterDriver | Sort Name | Format-Table -AutoSize | Out-String -Width 300" > "%OUTDIR%\drivers.txt" 2>nul
Powershell -NoProfile -Command "Get-PrinterPort | Sort Name | Format-Table -AutoSize | Out-String -Width 300" > "%OUTDIR%\ports.txt" 2>nul
Wevtutil epl Microsoft-Windows-PrintService/Operational "%OUTDIR%\PrintService_Operational.evtx" >nul 2>&1
Wevtutil epl System "%OUTDIR%\System.evtx" /q:true /ow:true >nul 2>&1
Wevtutil epl Application "%OUTDIR%\Application.evtx" /q:true /ow:true >nul 2>&1
Echo [ACTION] Creating ZIP on Desktop...
Powershell -NoProfile -Command "Compress-Archive -Path '%OUTDIR%\*' -DestinationPath '%OUTDIR%.zip' -Force" >nul 2>&1
Echo [SUCCESS] Diagnostics bundle: %OUTDIR%.zip
Call :MenuWait
Goto MainMenu

:Fix709
Echo(
Echo ======================= Fix 0x00000709 =======================
Echo This will repair default-printer registry settings and permissions.
Echo You can optionally set a default printer after the repair.
:: Ensure legacy default mode (disable Windows auto-manage default)
Reg Add "HKEY_CURRENT_USER\Software\Microsoft\Windows NT\CurrentVersion\Windows" /v LegacyDefaultPrinterMode /t REG_DWORD /d 1 /f >nul 2>&1
:: Grant current user FullControl on the key and remove stale values
Powershell -NoProfile -Command "$p='HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Windows';$u=[System.Security.Principal.WindowsIdentity]::GetCurrent().Name;$acl=Get-Acl $p;$rule=New-Object System.Security.AccessControl.RegistryAccessRule($u,'FullControl','ContainerInherit,ObjectInherit','None','Allow');$acl.SetAccessRule($rule);Set-Acl $p $acl;Remove-ItemProperty -Path $p -Name 'Device','UserSelectedDefault' -ErrorAction SilentlyContinue" >nul 2>&1
Echo(
Echo [INFO] Installed Printers:
Powershell -NoProfile -Command "Get-Printer | Select Name,ShareName,DriverName,PortName,PrinterStatus | Format-Table -AutoSize" 2>nul
Echo(
Set /P PRN_DEF="Enter printer name to set as default (or leave blank to skip): "
If Not "%PRN_DEF%"=="" (
    Echo [ACTION] Setting default printer to: %PRN_DEF%
    RUNDLL32 PRINTUI.DLL,PrintUIEntry /y /n "%PRN_DEF%"
)
Echo [INFO] 0x00000709 repair attempted. If issues persist, sign out and back in.
Call :MenuWait
Goto MainMenu

:ConfigureAdvancedSharing
Echo [STEP 4] Configuring advanced sharing settings (File/Printer Sharing, no password)...
:: Enable firewall rules (File and Printer Sharing)
Netsh AdvFirewall Firewall set rule group="File and Printer Sharing" new enable=Yes >nul 2>&1
Set "RC=%ERRORLEVEL%"
If %RC% GEQ 1 Echo   [WARNING] Could not modify File and Printer Sharing firewall rules.
If %RC% LSS 1 Echo   [SUCCESS] Firewall rules enabled for File and Printer Sharing.
:: Enable firewall rules (Network Discovery)
Netsh AdvFirewall Firewall set rule group="Network Discovery" new enable=Yes >nul 2>&1
Set "RC=%ERRORLEVEL%"
If %RC% GEQ 1 Echo   [WARNING] Could not modify Network Discovery firewall rules.
If %RC% LSS 1 Echo   [SUCCESS] Firewall rules enabled for Network Discovery.
:: Ensure required services are running and set to auto
Sc Config LanmanServer start= auto >nul 2>&1
Net Start LanmanServer >nul 2>&1
Sc Config FDResPub start= auto >nul 2>&1
Net Start FDResPub >nul 2>&1
:: Disable password protected sharing (enable guest-only sharing)
Reg Add "HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Lsa" /v ForceGuest /t REG_DWORD /d 1 /f >nul 2>&1
Set "RC=%ERRORLEVEL%"
If %RC% GEQ 1 Echo   [WARNING] Could not change password protected sharing setting.
If %RC% LSS 1 Echo   [SUCCESS] Password protected sharing disabled (Guest-only sharing enabled).
Exit /B 0

:RequireAdmin
Net Session >nul 2>&1
IF ERRORLEVEL 1 (
    Echo [ERROR] This script requires Administrator privileges.
    Echo Please right-click and select "Run as Administrator".
    Exit /B 1
)
Exit /B 0

:StopSpoolerSilently
Net Stop %SPOOLER_SERVICE% >nul 2>&1
Exit /B 0

:StartSpoolerSilently
Net Start %SPOOLER_SERVICE% >nul 2>&1
Exit /B 0

:MenuWait
Echo(
Pause
Exit /B 0

:End
Echo(
Echo Exiting Windows Printer Tools...
Exit /B 0
