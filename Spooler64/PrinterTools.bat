@Echo off
SetLocal EnableExtensions EnableDelayedExpansion

:: ============================================================================
:: Windows Printer Tools (Spooler64 Edition)
:: Version 2.1 - Windows 10 and Windows 11 printer repair utility
:: Copyright (c) 2024 github.com/zelsaddr
:: ============================================================================
:: Fixes and improvements in this version:
:: - Correct Windows build detection, so the right OS folder is used
:: - Non-destructive file repair. System files are never renamed without
::   a replacement, and .old backups are restored when found
:: - All menu options are reachable. Command chains no longer run
::   unconditionally after menu choices
:: - Reliable elevation check and automatic UAC elevation
:: - Logs work with OneDrive-redirected and non-English desktops
:: - WMIC is no longer required
:: - Binary replacement has verification, rollback, and ARM64 protection
:: - User input is passed to PowerShell through environment variables
:: - Queue clearing waits for the spooler to stop and verifies results
:: ============================================================================

:: Configuration
Set "VERSION=2.2"
Set "SCRIPT_PATH=%~f0"
Set "ROOT_PATH=%~dp0"
Set "SPOOLER_SERVICE=spooler"
Set "SYSTEM32_PATH=%SystemRoot%\System32"
Set "SPOOL_QUEUE=%SystemRoot%\System32\spool\PRINTERS"
Set "REGISTRY_KEY=HKLM\SYSTEM\CurrentControlSet\Control\Print"
Set "REGISTRY_VALUE=RpcAuthnLevelPrivacyEnabled"
Set "FILES_TO_FIX=win32spl.dll localspl.dll spoolsv.exe"
Set "DESKTOP=%USERPROFILE%\Desktop"
Set "LOG_FILE="
Set "OS_NAME=Windows 10"
Set "BUILD=0"
Set "BUILD_NUM=0"
Set "QUEUE_LEFT=0"
Set "SPOOLER_STOPPED=0"
Set "SPOOLER_STARTED=0"
Set "REPLACE_FAILED=0"
Set "ARCH_OK=0"

:: User interface
Color 0A
Title Windows Printer Tools v%VERSION%

:: Require administrator rights. Relaunch elevated when possible.
Call :RequireAdmin
If ErrorLevel 2 Exit /B 0
If ErrorLevel 1 (
    Pause
    Exit /B 1
)

:: Detect OS and resolve paths
Call :DetectOS
Set "SOURCE_PATH=%ROOT_PATH%%OS_NAME%\"
Call :ResolveDesktop
Call :ResolveSpoolQueue
Call :InitLog

Title Windows Printer Tools v%VERSION% - %OS_NAME%

Call :Log "=============================================="
Call :Log "Windows Printer Tools v%VERSION% session started"
Call :Log "OS: %OS_NAME% build %BUILD%"
Call :Log "=============================================="

Goto MainMenu

:MainMenu
Cls
Echo.
Echo  ==========================================================================
Echo                 WINDOWS PRINTER TOOLS v%VERSION% [SPOOLER64 EDITION]
Echo  ==========================================================================
Echo   OS: %OS_NAME%   Build %BUILD%      Log: Desktop\PrinterTools_Log_*.txt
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
Echo    5) Replace System32 Binaries      12) Fix 0x00000709 Error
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
Echo   15) Print Driver Timeout          16) Run Windows Troubleshooter
Echo   17) Reset Spooler Folder Perms
Echo   -------------------------------------------------------------------------
Echo.
Echo   [0] Exit
Echo.
Set "MENU_CHOICE="
Set /P MENU_CHOICE="   Enter option [0-20]: "
If Not Defined MENU_CHOICE Goto MainMenu
For /F "tokens=1 delims= " %%A In ("!MENU_CHOICE!") Do Set "MENU_CHOICE=%%A"
If "!MENU_CHOICE!"=="1" Goto FullFix
If "!MENU_CHOICE!"=="2" Goto ClearQueue
If "!MENU_CHOICE!"=="3" Goto RestartSpooler
If "!MENU_CHOICE!"=="4" Goto RegFixOnly
If "!MENU_CHOICE!"=="5" Goto Spooler64Replace
If "!MENU_CHOICE!"=="6" Goto ListAndSetDefault
If "!MENU_CHOICE!"=="7" Goto BackupRestore
If "!MENU_CHOICE!"=="8" Goto DriverMgmt
If "!MENU_CHOICE!"=="9" Goto AddTcpPrinter
If "!MENU_CHOICE!"=="10" Goto MapPrinters
If "!MENU_CHOICE!"=="11" Goto CollectDiagnostics
If "!MENU_CHOICE!"=="12" Goto Fix709
If "!MENU_CHOICE!"=="13" Goto Fix011b
If "!MENU_CHOICE!"=="14" Goto PointAndPrintHarden
If "!MENU_CHOICE!"=="15" Goto DriverIsolation
If "!MENU_CHOICE!"=="16" Goto RunTroubleshooter
If "!MENU_CHOICE!"=="17" Goto ResetSpoolPerms
If "!MENU_CHOICE!"=="18" Goto StatusDashboard
If "!MENU_CHOICE!"=="19" Goto TestPrint
If "!MENU_CHOICE!"=="20" Goto RestoreAllSettings
If "!MENU_CHOICE!"=="0" Goto End
Echo.
Echo   [WARNING] Invalid selection. Press any key to try again...
Pause >nul
Goto MainMenu

:: =============================[ Main options ]================================

:FullFix
Cls
Echo.
Echo  ==========================================================================
Echo                    FULL SPOOLER REPAIR STARTED
Echo  ==========================================================================
Echo.
Call :Log "=== FULL SPOOLER REPAIR STARTED ==="

Echo  [1/7] Stopping the Print Spooler...
Call :StopSpooler
If ErrorLevel 1 (
    Echo  [WARNING] The spooler did not report STOPPED.
    Call :Log "WARNING: spooler did not stop"
) Else (
    Echo  [OK] Spooler stopped.
)
Echo.

Echo  [2/7] Clearing stuck print jobs...
Call :ClearQueueFiles
Echo.

Echo  [3/7] Verifying spooler files and permissions...
For %%F In (%FILES_TO_FIX%) Do Call :RepairSpoolFile "%%F"
Echo.

Echo  [4/7] Applying the RPC registry fix...
Call :ApplyRpcFix
If "%OS_NAME%"=="Windows 11" Call :FixWin11RPC
Echo.

Echo  [5/7] Checking dependency services...
Call :EnsureSpoolerDependencies
Echo  [INFO] Dependency services checked.
Echo.

Echo  [6/7] Enabling File and Printer Sharing...
Call :ConfigureAdvancedSharing
Echo.

Echo  [7/7] Starting the Print Spooler...
Call :StartSpooler
If ErrorLevel 1 (
    Echo  [ERROR] The Print Spooler could not be started.
    Echo.
    Echo  Manual checks:
    Echo    1. Open services.msc
    Echo    2. Open Print Spooler and check Dependencies
    Echo    3. Confirm RPC and DCOM Server Process Launcher are running
    Echo    4. Run: sc config spooler start= auto
    Call :Log "ERROR: spooler failed to start after repair"
) Else (
    Echo  [OK] Print Spooler is running.
    Call :Log "Print Spooler running after repair"
)
Echo.
Echo  ==========================================================================
Echo                    FULL SPOOLER REPAIR COMPLETED
Echo  ==========================================================================
Call :Log "=== FULL SPOOLER REPAIR COMPLETED ==="
Call :MenuWait
Goto MainMenu

:ClearQueue
Cls
Echo.
Echo  [ACTION] Clearing the print queue...
Echo          "%SPOOL_QUEUE%"
Call :Log "Clear print queue started"
Call :StopSpooler
Call :ClearQueueFiles
Call :StartSpooler
If ErrorLevel 1 (
    Echo  [WARNING] The Print Spooler did not restart.
) Else (
    Echo  [OK] Print Spooler is running.
)
Call :MenuWait
Goto MainMenu

:RestartSpooler
Cls
Echo.
Echo  [ACTION] Restarting the Print Spooler...
Call :Log "Restart Print Spooler requested"
Call :StopSpooler
Call :StartSpooler
If ErrorLevel 1 (
    Echo  [ERROR] The Print Spooler did not restart.
) Else (
    Echo  [OK] Print Spooler is running.
)
Call :MenuWait
Goto MainMenu

:RegFixOnly
Cls
Echo.
Echo  [ACTION] Applying the RPC registry fix...
Call :ApplyRpcFix
If "%OS_NAME%"=="Windows 11" Call :FixWin11RPC
Echo.
Set "DO_RESTART="
Set /P DO_RESTART="  Restart the Print Spooler now? (Y/N): "
If /I "!DO_RESTART!"=="Y" (
    Call :StopSpooler
    Call :StartSpooler
    If ErrorLevel 1 (
        Echo  [WARNING] The Print Spooler did not restart.
    ) Else (
        Echo  [OK] Print Spooler is running.
    )
)
Call :MenuWait
Goto MainMenu

:Spooler64Replace
Cls
Echo.
Echo  ==========================================================================
Echo        REPLACE SPOOLER BINARIES WITH FILES FROM THE OS-SPECIFIC FOLDER
Echo  ==========================================================================
Echo  Source: "%SOURCE_PATH%"
Echo  Target: "%SYSTEM32_PATH%"
Echo.
If Not Exist "%SOURCE_PATH%\" (
    Echo  [ERROR] Source folder not found.
    Echo          "%SOURCE_PATH%"
    Call :MenuWait
    Goto MainMenu
)
Set "MISSING_SOURCE=0"
For %%F In (%FILES_TO_FIX%) Do If Not Exist "%SOURCE_PATH%%%F" Set "MISSING_SOURCE=1"
If "!MISSING_SOURCE!"=="1" (
    Echo  [ERROR] One or more replacement files are missing in the source folder.
    Echo          Required: %FILES_TO_FIX%
    Call :MenuWait
    Goto MainMenu
)
Set "ARCH_OK=0"
If /I "%PROCESSOR_ARCHITECTURE%"=="AMD64" Set "ARCH_OK=1"
If /I "%PROCESSOR_ARCHITEW6432%"=="AMD64" Set "ARCH_OK=1"
If /I "%PROCESSOR_ARCHITECTURE%"=="ARM64" Set "ARCH_OK=0"
If /I "%PROCESSOR_ARCHITEW6432%"=="ARM64" Set "ARCH_OK=0"
If "!ARCH_OK!"=="0" (
    Echo  [ERROR] This package contains x64 binaries and requires 64-bit x64 Windows.
    Call :MenuWait
    Goto MainMenu
)
Echo  [WARNING] Replacing spooler binaries can break printing when they do not
Echo            match your Windows build. Each original is kept as a .old file.
Echo.
Set "CONFIRM_REPLACE="
Set /P CONFIRM_REPLACE="  Type YES to continue: "
If /I Not "!CONFIRM_REPLACE!"=="YES" Goto MainMenu
Call :Log "=== SPOOLER BINARY REPLACEMENT STARTED ==="
Call :StopSpooler
If ErrorLevel 1 (
    Echo.
    Echo  [ERROR] The Print Spooler could not be stopped.
    Echo  [ACTION] Binary replacement aborted. No files were changed.
    Call :Log "ERROR: binary replacement aborted because the spooler did not stop"
    Call :MenuWait
    Goto MainMenu
)
Set "REPLACE_FAILED=0"
For %%F In (%FILES_TO_FIX%) Do Call :ReplaceSpoolFile "%%F"
If "!REPLACE_FAILED!"=="1" (
    Echo.
    Echo  [ERROR] A replacement failed. Restoring the original files...
    Call :RollbackSpoolFiles
    Call :StartSpooler
    Call :Log "ERROR: replacement failed and was rolled back"
    Call :MenuWait
    Goto MainMenu
)
Call :ApplyRpcFix
If "%OS_NAME%"=="Windows 11" Call :FixWin11RPC
Call :StartSpooler
If ErrorLevel 1 (
    Echo.
    Echo  [ERROR] The spooler did not start with the replacement files.
    Echo  [ACTION] Restoring the original files...
    Call :StopSpooler
    Call :RollbackSpoolFiles
    Call :StartSpooler
    If ErrorLevel 1 (
        Echo  [ERROR] The spooler still did not start. Reboot, then run Full Repair.
    ) Else (
        Echo  [OK] Original files restored and spooler is running.
    )
) Else (
    Echo  [OK] Replacement completed and spooler is running.
)
Call :Log "=== SPOOLER BINARY REPLACEMENT FINISHED ==="
Call :MenuWait
Goto MainMenu

:ListAndSetDefault
Cls
Echo.
Echo  ========================= INSTALLED PRINTERS =========================
Powershell -NoProfile -Command "if (Get-Command Get-Printer -ErrorAction SilentlyContinue) { Get-Printer -ErrorAction SilentlyContinue | Select-Object Name,ShareName,DriverName,PortName,PrinterStatus | Format-Table -AutoSize } else { Get-CimInstance Win32_Printer -ErrorAction SilentlyContinue | Select-Object Name,DriverName,PortName,Default | Format-Table -AutoSize }"
Echo.
Echo  Current default printer:
Powershell -NoProfile -Command "$d = Get-CimInstance Win32_Printer -Filter 'Default=True' -ErrorAction SilentlyContinue; if ($d) { Write-Host ('  ' + $d.Name) } else { Write-Host '  None' }"
Echo.
Set "SET_DEFAULT="
Set /P SET_DEFAULT="  Set a default printer? (Y/N): "
If /I Not "!SET_DEFAULT!"=="Y" Goto MainMenu
Set "PRINTER_NAME="
Set /P PRINTER_NAME="  Enter the exact printer name: "
If Not Defined PRINTER_NAME Goto MainMenu
Call :SetDefaultPrinter "!PRINTER_NAME!"
Call :MenuWait
Goto MainMenu

:BackupRestore
Cls
Echo.
Echo  ========================= BACKUP AND RESTORE =========================
Set "BRM=%SystemRoot%\System32\spool\tools\PrintBrm.exe"
If Not Exist "%BRM%" (
    Echo  [ERROR] PrintBRM was not found on this system.
    Echo          Expected: "%BRM%"
    Call :MenuWait
    Goto MainMenu
)
Echo  1^) Backup printers to the Desktop
Echo  2^) Restore printers from a backup file
Set "BRCHOICE="
Set /P BRCHOICE="  Select [1-2]: "
If "!BRCHOICE!"=="1" Goto DoBackup
If "!BRCHOICE!"=="2" Goto DoRestore
Goto MainMenu

:DoBackup
Set "BACKFILE=%DESKTOP%\Printers_Backup.printerExport"
Set "BACKLOG=%DESKTOP%\PrintBRM_Backup.log"
Echo.
Echo  [ACTION] Backing up printers...
Echo          Target: "%BACKFILE%"
Call :StartSpooler
Call :Log "Printer backup started"
Set "PT_BRM=%BRM%"
Set "PT_BACKFILE=%BACKFILE%"
Set "PT_BACKLOG=%BACKLOG%"
Powershell -NoProfile -Command "& $env:PT_BRM -b -f $env:PT_BACKFILE > $env:PT_BACKLOG 2>&1; exit $LASTEXITCODE"
Set "BRM_ERR=!ERRORLEVEL!"
If Not Exist "%BACKFILE%" Set "BRM_ERR=1"
If Exist "%BACKFILE%" For %%A In ("%BACKFILE%") Do If %%~zA EQU 0 Set "BRM_ERR=1"
If Exist "%BACKLOG%" Powershell -NoProfile -Command "if (Select-String -Path $env:PT_BACKLOG -Pattern 'error occurred','0x8007' -Quiet -ErrorAction SilentlyContinue) { exit 0 } else { exit 1 }"
If Not ErrorLevel 1 Set "BRM_ERR=1"
If !BRM_ERR! GEQ 1 (
    If Exist "%BACKFILE%" Del /F /Q "%BACKFILE%" >nul 2>&1
    Echo  [ERROR] Backup failed. PrintBRM reported an error or created no file.
    Echo.
    Echo  --- PrintBRM log ---
    If Exist "%BACKLOG%" Powershell -NoProfile -Command "Get-Content -Path $env:PT_BACKLOG"
    Echo  --- End log ---
    Call :Log "ERROR: printer backup failed"
) Else (
    Echo  [OK] Backup completed.
    Call :Log "Printer backup completed"
)
Call :MenuWait
Goto MainMenu

:DoRestore
Echo.
Echo  [INFO] Backup files on the Desktop:
Dir /B "%DESKTOP%\*.printerExport" 2>nul
Echo.
Set "RESTFILE="
Set /P RESTFILE="  Enter the full path to a .printerExport file: "
If Not Defined RESTFILE Goto MainMenu
Set "RESTFILE=!RESTFILE:"=!"
If Not Exist "!RESTFILE!" (
    Echo  [ERROR] File not found: "!RESTFILE!"
    Call :MenuWait
    Goto MainMenu
)
Set "RESTLOG=%DESKTOP%\PrintBRM_Restore.log"
Echo  [ACTION] Restoring printers...
Echo          Source: "!RESTFILE!"
Call :Log "Printer restore started"
Call :StopSpooler
Set "PT_BRM=%BRM%"
Set "PT_RESTFILE=!RESTFILE!"
Set "PT_RESTLOG=%RESTLOG%"
Powershell -NoProfile -Command "& $env:PT_BRM -r -f $env:PT_RESTFILE -O FORCE > $env:PT_RESTLOG 2>&1; exit $LASTEXITCODE"
Set "BRM_ERR=!ERRORLEVEL!"
If Exist "%RESTLOG%" Powershell -NoProfile -Command "if (Select-String -Path $env:PT_RESTLOG -Pattern 'error occurred','0x8007' -Quiet -ErrorAction SilentlyContinue) { exit 0 } else { exit 1 }"
If Not ErrorLevel 1 Set "BRM_ERR=1"
Call :StartSpooler
If !BRM_ERR! GEQ 1 (
    Echo  [ERROR] Restore failed. PrintBRM reported an error.
    Echo.
    Echo  --- PrintBRM log ---
    If Exist "%RESTLOG%" Powershell -NoProfile -Command "Get-Content -Path $env:PT_RESTLOG"
    Echo  --- End log ---
    Echo.
    Echo  [TIP] A backup from a different Windows build may not restore.
    Call :Log "ERROR: printer restore failed"
) Else (
    Echo  [OK] Restore completed. A reboot may be required.
    Call :Log "Printer restore completed"
)
Call :MenuWait
Goto MainMenu

:DriverMgmt
Cls
Echo.
Echo  ========================= DRIVER MANAGEMENT =========================
Echo  1^) List installed printer drivers
Echo  2^) Remove a printer driver by name
Set "DCHOICE="
Set /P DCHOICE="  Select [1-2]: "
If "!DCHOICE!"=="1" Goto ListDrivers
If "!DCHOICE!"=="2" Goto RemoveDriver
Goto MainMenu

:ListDrivers
Powershell -NoProfile -Command "if (Get-Command Get-PrinterDriver -ErrorAction SilentlyContinue) { Get-PrinterDriver | Select-Object Name,Manufacturer,Version | Sort-Object Name | Format-Table -AutoSize } else { Write-Host '[ERROR] The PrintManagement module is not available.' }"
Call :MenuWait
Goto MainMenu

:RemoveDriver
Echo.
Echo  [INFO] Installed drivers:
Powershell -NoProfile -Command "Get-PrinterDriver | Select-Object -ExpandProperty Name | Sort-Object"
Echo.
Set "DRVNAME="
Set /P DRVNAME="  Enter the exact driver name: "
If Not Defined DRVNAME Goto MainMenu
Set "PT_DRV=!DRVNAME!"
Powershell -NoProfile -Command "if (-not (Get-PrinterDriver -Name $env:PT_DRV -ErrorAction SilentlyContinue)) { Write-Host '[ERROR] Driver not found.'; exit 1 }"
If ErrorLevel 1 Goto DriverNotFound
Rundll32 PrintUI.dll,PrintUIEntry /dd /m "!DRVNAME!" /q
Echo  [INFO] Driver removal was requested. Reboot if the driver is still listed.
Call :Log "Driver removal requested"
Call :MenuWait
Goto MainMenu

:DriverNotFound
Echo  [ERROR] Driver not found. Nothing was removed.
Call :MenuWait
Goto MainMenu

:AddTcpPrinter
Cls
Echo.
Echo  ==================== ADD A TCP/IP PRINTER ====================
Set "PRN_IP="
Set /P PRN_IP="  Printer IP address: "
If Not Defined PRN_IP Goto MainMenu
Set "PT_IP=!PRN_IP!"
Powershell -NoProfile -Command "$ip = $null; if (-not [System.Net.IPAddress]::TryParse($env:PT_IP, [ref]$ip)) { Write-Host '[ERROR] Invalid IP address.'; exit 1 }"
If ErrorLevel 1 (
    Call :MenuWait
    Goto MainMenu
)
Set "PORT_NAME="
Set /P PORT_NAME="  Port name [leave blank for IP_!PRN_IP!]: "
If Not Defined PORT_NAME Set "PORT_NAME=IP_!PRN_IP!"
Set "PRN_NAME="
Set /P PRN_NAME="  Printer name: "
If Not Defined PRN_NAME Goto MainMenu
Echo.
Echo  [INFO] Installed drivers:
Powershell -NoProfile -Command "Get-PrinterDriver | Select-Object -ExpandProperty Name | Sort-Object"
Echo.
Set "DRV_NAME="
Set /P DRV_NAME="  Driver name: "
If Not Defined DRV_NAME Goto MainMenu
Set "PT_PORT=!PORT_NAME!"
Set "PT_PRN=!PRN_NAME!"
Set "PT_DRV=!DRV_NAME!"
Powershell -NoProfile -Command "$ErrorActionPreference='Stop'; if (-not (Get-PrinterDriver -Name $env:PT_DRV -ErrorAction SilentlyContinue)) { Write-Host '[ERROR] Driver not found.'; exit 1 }; try { if (-not (Get-PrinterPort -Name $env:PT_PORT -ErrorAction SilentlyContinue)) { Add-PrinterPort -Name $env:PT_PORT -PrinterHostAddress $env:PT_IP -ErrorAction Stop }; if (-not (Get-Printer -Name $env:PT_PRN -ErrorAction SilentlyContinue)) { Add-Printer -Name $env:PT_PRN -DriverName $env:PT_DRV -PortName $env:PT_PORT -ErrorAction Stop }; Write-Host '[OK] Printer added.'; exit 0 } catch { Write-Host ('[ERROR] ' + $_.Exception.Message); exit 1 }"
If ErrorLevel 1 (
    Echo  [ERROR] The printer could not be added.
    Call :Log "ERROR: TCP/IP printer add failed"
) Else (
    Echo  [OK] Printer created. Verify it in Settings, Printers and scanners.
    Call :Log "TCP/IP printer added"
)
Call :MenuWait
Goto MainMenu

:MapPrinters
Cls
Echo.
Echo  ======================= MAP OR UNMAP A NETWORK PRINTER =======================
Echo  1^) Map a network printer
Echo  2^) Unmap a network printer
Set "MCHOICE="
Set /P MCHOICE="  Select [1-2]: "
If "!MCHOICE!"=="1" Goto MapOne
If "!MCHOICE!"=="2" Goto UnmapOne
Goto MainMenu

:MapOne
Echo.
Set "PRN_PATH="
Set /P PRN_PATH="  Network printer path, for example \\server\printer: "
If Not Defined PRN_PATH Goto MainMenu
Set "PT_PATH=!PRN_PATH!"
Powershell -NoProfile -Command "$ErrorActionPreference='Stop'; try { Add-Printer -ConnectionName $env:PT_PATH -ErrorAction Stop; Write-Host '[OK] Network printer mapped.'; exit 0 } catch { Write-Host ('[ERROR] ' + $_.Exception.Message); exit 1 }"
If ErrorLevel 1 (
    Call :Log "ERROR: network printer mapping failed"
    Call :MenuWait
    Goto MainMenu
)
Set "MAKE_DEFAULT="
Set /P MAKE_DEFAULT="  Set it as the default printer? (Y/N): "
If /I "!MAKE_DEFAULT!"=="Y" Call :SetDefaultPrinter "!PRN_PATH!"
Call :Log "Network printer mapped"
Call :MenuWait
Goto MainMenu

:UnmapOne
Echo.
Echo  [INFO] Installed printers:
Powershell -NoProfile -Command "if (Get-Command Get-Printer -ErrorAction SilentlyContinue) { Get-Printer | Select-Object -ExpandProperty Name | Sort-Object } else { Get-CimInstance Win32_Printer | Select-Object -ExpandProperty Name | Sort-Object }"
Echo.
Set "UNMAP_NAME="
Set /P UNMAP_NAME="  Enter the printer name to remove: "
If Not Defined UNMAP_NAME Goto MainMenu
Set "PT_UNMAP=!UNMAP_NAME!"
Powershell -NoProfile -Command "$ErrorActionPreference='Stop'; try { Remove-Printer -Name $env:PT_UNMAP -ErrorAction Stop; Write-Host '[OK] Printer removed.'; exit 0 } catch { Write-Host ('[ERROR] ' + $_.Exception.Message); exit 1 }"
If ErrorLevel 1 (
    Call :Log "ERROR: network printer removal failed"
) Else (
    Call :Log "Network printer removed"
)
Call :MenuWait
Goto MainMenu

:CollectDiagnostics
Cls
Echo.
Echo  ======================= COLLECT DIAGNOSTICS =======================
Set "OUTDIR=%DESKTOP%\Printer_Diagnostics_!DT!"
If Exist "!OUTDIR!" Set "OUTDIR=!OUTDIR!_!RANDOM!"
Md "!OUTDIR!" >nul 2>&1
If Not Exist "!OUTDIR!\" (
    Echo  [ERROR] Could not create the output folder.
    Echo          "!OUTDIR!"
    Call :MenuWait
    Goto MainMenu
)
Echo  [ACTION] Collecting data in: "!OUTDIR!"
Powershell -NoProfile -Command "if (Get-Command Get-Printer -ErrorAction SilentlyContinue) { Get-Printer | Format-Table -AutoSize | Out-String -Width 300 } else { Get-CimInstance Win32_Printer | Format-Table -AutoSize | Out-String -Width 300 }" > "!OUTDIR!\printers.txt" 2>nul
Powershell -NoProfile -Command "Get-PrinterDriver | Format-Table -AutoSize | Out-String -Width 300" > "!OUTDIR!\drivers.txt" 2>nul
Powershell -NoProfile -Command "Get-PrinterPort | Format-Table -AutoSize | Out-String -Width 300" > "!OUTDIR!\ports.txt" 2>nul
Powershell -NoProfile -Command "Get-HotFix | Sort-Object InstalledOn -Descending | Format-Table -AutoSize | Out-String -Width 300" > "!OUTDIR!\windows_updates.txt" 2>nul
Sc Query %SPOOLER_SERVICE% > "!OUTDIR!\spooler_service.txt" 2>&1
Reg Query "%REGISTRY_KEY%" > "!OUTDIR!\reg_print.txt" 2>&1
Reg Query "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Printers" /s > "!OUTDIR!\reg_printers_policy.txt" 2>&1
Wevtutil epl Microsoft-Windows-PrintService/Operational "!OUTDIR!\PrintService_Operational.evtx" >nul 2>&1
Wevtutil epl System "!OUTDIR!\System.evtx" /q:true /ow:true >nul 2>&1
Wevtutil epl Application "!OUTDIR!\Application.evtx" /q:true /ow:true >nul 2>&1
If Defined LOG_FILE Copy /Y "%LOG_FILE%" "!OUTDIR!\PrinterTools_Log.txt" >nul 2>&1
Echo  [ACTION] Creating ZIP archive...
Set "PT_DIAG=!OUTDIR!"
Powershell -NoProfile -Command "$ErrorActionPreference='Stop'; try { Compress-Archive -Path (Join-Path $env:PT_DIAG '*') -DestinationPath ($env:PT_DIAG + '.zip') -Force -ErrorAction Stop; exit 0 } catch { Write-Host ('[ERROR] ' + $_.Exception.Message); exit 1 }"
If ErrorLevel 1 (
    Echo  [WARNING] ZIP creation failed. The files are in:
    Echo            "!OUTDIR!"
) Else (
    Echo  [OK] Diagnostics bundle: "!OUTDIR!.zip"
)
Call :Log "Diagnostics bundle collected"
Call :MenuWait
Goto MainMenu

:Fix709
Cls
Echo.
Echo  ======================= FIX 0x00000709 =======================
Echo  This repairs the default printer registry key and permissions.
Echo.
Call :Log "Fix 0x00000709 started"
Reg Add "HKCU\Software\Microsoft\Windows NT\CurrentVersion\Windows" /v LegacyDefaultPrinterMode /t REG_DWORD /d 1 /f >nul 2>&1
If ErrorLevel 1 (
    Echo  [WARNING] Could not set LegacyDefaultPrinterMode.
) Else (
    Echo  [OK] LegacyDefaultPrinterMode = 1
)
Powershell -NoProfile -Command "$p='HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Windows'; try { $u=[System.Security.Principal.WindowsIdentity]::GetCurrent().Name; $acl=Get-Acl -Path $p -ErrorAction Stop; $rule=New-Object System.Security.AccessControl.RegistryAccessRule($u,'FullControl','ContainerInherit,ObjectInherit','None','Allow'); $acl.SetAccessRule($rule); Set-Acl -Path $p -AclObject $acl -ErrorAction Stop; Remove-ItemProperty -Path $p -Name 'Device','UserSelectedDefault' -ErrorAction SilentlyContinue; Write-Host '[OK] Registry permissions repaired.'; exit 0 } catch { Write-Host ('[ERROR] ' + $_.Exception.Message); exit 1 }"
If ErrorLevel 1 (
    Echo  [WARNING] Registry permission repair reported an error.
)
Echo.
Echo  [INFO] Installed printers:
Powershell -NoProfile -Command "if (Get-Command Get-Printer -ErrorAction SilentlyContinue) { Get-Printer | Select-Object Name,ShareName,DriverName,PortName,PrinterStatus | Format-Table -AutoSize } else { Get-CimInstance Win32_Printer | Select-Object Name,DriverName,PortName,Default | Format-Table -AutoSize }"
Echo.
Set "PRN_DEF="
Set /P PRN_DEF="  Default printer name [leave blank to skip]: "
If Defined PRN_DEF Call :SetDefaultPrinter "!PRN_DEF!"
Echo.
Echo  [INFO] Sign out and sign in again if the issue persists.
Call :Log "Fix 0x00000709 completed"
Call :MenuWait
Goto MainMenu

:Fix011b
Cls
Echo.
Echo  ======================= FIX 0x0000011b =======================
Echo  This error is caused by Windows security updates for PrintNightmare.
Echo.
Echo  [WARNING] This lowers RPC privacy protection. Use it only on trusted networks.
Echo.
Set "CONFIRM011B="
Set /P CONFIRM011B="  Proceed? (Y/N): "
If /I Not "!CONFIRM011B!"=="Y" Goto MainMenu
Call :Log "Fix 0x0000011b started"
Call :ApplyRpcFix
Echo  [ACTION] Restarting the Print Spooler...
Call :StopSpooler
Call :StartSpooler
If ErrorLevel 1 (
    Echo  [WARNING] The Print Spooler did not restart.
) Else (
    Echo  [OK] Fix applied. Try the network printer again.
)
Call :Log "Fix 0x0000011b completed"
Call :MenuWait
Goto MainMenu

:PointAndPrintHarden
Cls
Echo.
Echo  ======================= POINT AND PRINT HARDENING =======================
Echo  Restricts printer driver installation to administrators.
Echo  This helps prevent malicious driver installation.
Echo.
Set "PNP_KEY=HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Printers\PointAndPrint"
Reg Add "%PNP_KEY%" /v RestrictDriverInstallationToAdministrators /t REG_DWORD /d 1 /f >nul 2>&1
If ErrorLevel 1 (
    Echo  [ERROR] Could not set RestrictDriverInstallationToAdministrators.
) Else (
    Echo  [OK] RestrictDriverInstallationToAdministrators = 1
)
Reg Add "%PNP_KEY%" /v UpdatePromptSettings /t REG_DWORD /d 0 /f >nul 2>&1
If ErrorLevel 1 (
    Echo  [WARNING] Could not set UpdatePromptSettings.
) Else (
    Echo  [OK] UpdatePromptSettings = 0
)
Reg Add "%PNP_KEY%" /v NoWarningNoElevationOnInstall /t REG_DWORD /d 0 /f >nul 2>&1
If ErrorLevel 1 (
    Echo  [WARNING] Could not set NoWarningNoElevationOnInstall.
) Else (
    Echo  [OK] NoWarningNoElevationOnInstall = 0
)
Call :Log "Point and Print hardening applied"
Call :MenuWait
Goto MainMenu

:DriverIsolation
Cls
Echo.
Echo  ======================= PRINT DRIVER TIMEOUT =======================
Echo  Sets the splwow64 driver host timeout to 120 seconds.
Echo  Per-driver isolation is configured separately in Print Management.
Echo.
Reg Add "%REGISTRY_KEY%" /v SplWOW64TimeOutSeconds /t REG_DWORD /d 120 /f >nul 2>&1
If ErrorLevel 1 (
    Echo  [ERROR] Could not set SplWOW64TimeOutSeconds.
) Else (
    Echo  [OK] SplWOW64TimeOutSeconds = 120
)
Echo  [INFO] Restart the Print Spooler for the change to take effect.
Call :Log "Print driver timeout setting applied"
Call :MenuWait
Goto MainMenu

:RunTroubleshooter
Cls
Echo.
Echo  ======================= WINDOWS PRINTER TROUBLESHOOTER =======================
If /I "%OS_NAME%"=="Windows 11" (
    Echo  [INFO] Opening Settings, Printers and scanners...
    Start "" ms-settings:printers
) Else (
    If Exist "%SystemRoot%\System32\msdt.exe" (
        Echo  [INFO] Launching the built-in printer troubleshooter...
        Start "" "%SystemRoot%\System32\msdt.exe" /id PrinterDiagnostic
    ) Else (
        Echo  [INFO] Opening Settings, Printers and scanners...
        Start "" ms-settings:printers
    )
)
Call :Log "Windows printer troubleshooter opened"
Call :MenuWait
Goto MainMenu

:ResetSpoolPerms
Cls
Echo.
Echo  ======================= RESET SPOOLER FOLDER PERMISSIONS =======================
Echo  Resets permissions on "%SPOOL_QUEUE%" to system defaults.
Echo.
Call :Log "Spooler folder permission reset started"
Call :StopSpooler
Takeown /F "%SPOOL_QUEUE%" /R /A /D Y >nul 2>&1
Icacls "%SPOOL_QUEUE%" /reset /T /C >nul 2>&1
Icacls "%SPOOL_QUEUE%" /grant *S-1-5-18:F /T /C >nul 2>&1
Icacls "%SPOOL_QUEUE%" /grant *S-1-5-32-544:F /T /C >nul 2>&1
Icacls "%SPOOL_QUEUE%" /grant *S-1-3-0:F /T /C >nul 2>&1
Call :StartSpooler
If ErrorLevel 1 (
    Echo  [WARNING] The Print Spooler did not restart.
) Else (
    Echo  [OK] Permissions reset and spooler is running.
)
Call :Log "Spooler folder permissions reset"
Call :MenuWait
Goto MainMenu

:StatusDashboard
Cls
Echo.
Echo  ==========================================================================
Echo                        PRINTER STATUS DASHBOARD
Echo  ==========================================================================
Echo.
Echo   [SYSTEM]
Echo   -------------------------------------------------------------------------
Echo   OS: %OS_NAME%   Build %BUILD%
Echo   Computer: %COMPUTERNAME%
Echo   User: %USERNAME%
Echo   Architecture: %PROCESSOR_ARCHITECTURE%
Echo.
Echo   [PRINT SPOOLER]
Echo   -------------------------------------------------------------------------
Set "SPOOLER_STATE=UNKNOWN"
For /F "tokens=4" %%A In ('Sc Query %SPOOLER_SERVICE% 2^>nul ^| Find /I "STATE"') Do Set "SPOOLER_STATE=%%A"
If /I "!SPOOLER_STATE!"=="RUNNING" (
    Echo   Status: [OK] RUNNING
) Else (
    Echo   Status: [WARN] !SPOOLER_STATE!
)
Echo.
Echo   [INSTALLED PRINTERS]
Echo   -------------------------------------------------------------------------
Powershell -NoProfile -Command "if (Get-Command Get-Printer -ErrorAction SilentlyContinue) { $p = @(Get-Printer -ErrorAction SilentlyContinue); if ($p.Count -eq 0) { Write-Host '   No printers found' } else { $p | ForEach-Object { $s = if ($_.PrinterStatus -eq 'Normal') { '[OK]' } else { '[WARN]' }; Write-Host ('   ' + $s + ' ' + $_.Name) } } } else { $p = @(Get-CimInstance Win32_Printer -ErrorAction SilentlyContinue); if ($p.Count -eq 0) { Write-Host '   No printers found' } else { $p | ForEach-Object { Write-Host ('   ' + $_.Name) } } }"
Echo.
Echo   [PRINT QUEUE]
Echo   -------------------------------------------------------------------------
Set "QUEUE_COUNT=0"
If Exist "%SPOOL_QUEUE%\" (
    For %%A In ("%SPOOL_QUEUE%\*") Do Set /A QUEUE_COUNT+=1
)
If !QUEUE_COUNT! EQU 0 (
    Echo   [OK] Empty, no pending jobs
) Else (
    Echo   [WARN] !QUEUE_COUNT! pending files
)
Echo.
Echo   [REGISTRY]
Echo   -------------------------------------------------------------------------
Set "RPC_VALUE=Not set"
For /F "tokens=3" %%A In ('Reg Query "%REGISTRY_KEY%" /v %REGISTRY_VALUE% 2^>nul ^| Find /I "%REGISTRY_VALUE%"') Do Set "RPC_VALUE=%%A"
If /I "!RPC_VALUE!"=="0x0" (
    Echo   RpcAuthnLevelPrivacyEnabled: 0 [network fix applied]
) Else If /I "!RPC_VALUE!"=="Not set" (
    Echo   RpcAuthnLevelPrivacyEnabled: not set [default]
) Else (
    Echo   RpcAuthnLevelPrivacyEnabled: !RPC_VALUE!
)
Echo.
Echo   [NETWORK SHARING]
Echo   -------------------------------------------------------------------------
Sc Query LanmanServer 2>nul | Find /I "RUNNING" >nul
If ErrorLevel 1 (
    Echo   File and Printer Sharing service: [WARN] Not running
) Else (
    Echo   File and Printer Sharing service: [OK] Running
)
Echo.
Echo  ==========================================================================
Call :Log "Status dashboard opened"
Call :MenuWait
Goto MainMenu

:TestPrint
Cls
Echo.
Echo  ==========================================================================
Echo                            TEST PRINT PAGE
Echo  ==========================================================================
Echo.
Echo   [AVAILABLE PRINTERS]
Echo   -------------------------------------------------------------------------
Powershell -NoProfile -Command "if (Get-Command Get-Printer -ErrorAction SilentlyContinue) { Get-Printer | Select-Object -ExpandProperty Name } else { Get-CimInstance Win32_Printer | Select-Object -ExpandProperty Name }"
Echo.
Set "TEST_PRINTER="
Set /P TEST_PRINTER="   Printer name [blank for default]: "
If Not Defined TEST_PRINTER (
    For /F "delims=" %%A In ('Powershell -NoProfile -Command "$d = Get-CimInstance Win32_Printer | Where-Object { $_.Default -eq $true } | Select-Object -First 1; if ($d) { $d.Name }"') Do Set "TEST_PRINTER=%%A"
    If Not Defined TEST_PRINTER (
        Echo.
        Echo   [ERROR] No default printer is set. Enter a printer name.
        Call :MenuWait
        Goto MainMenu
    )
    Echo   Using default printer: "!TEST_PRINTER!"
)
Call :PrintTestPage "!TEST_PRINTER!"
Call :MenuWait
Goto MainMenu

:RestoreAllSettings
Cls
Echo.
Echo  ==========================================================================
Echo                      RESTORE ALL SETTINGS TO DEFAULTS
Echo  ==========================================================================
Echo.
Echo   This undoes the registry changes made by this tool:
Echo.
Echo   - RpcAuthnLevelPrivacyEnabled
Echo   - RpcUseNamedPipeProtocol
Echo   - ForceCSREMFDespooling
Echo   - Point and Print restrictions
Echo   - SplWOW64TimeOutSeconds
Echo   - LegacyDefaultPrinterMode
Echo.
Echo   [WARNING] Network printer problems may return after this.
Echo.
Set "CONFIRM_RESTORE="
Set /P CONFIRM_RESTORE="   Type YES to confirm: "
If /I Not "!CONFIRM_RESTORE!"=="YES" (
    Echo.
    Echo   [CANCELLED] No changes were made.
    Call :MenuWait
    Goto MainMenu
)
Call :Log "Restore all settings started"
Echo.
Echo   [ACTION] Restoring default settings...
Call :StopSpooler
Call :DeleteRegValue "%REGISTRY_KEY%" "%REGISTRY_VALUE%"
Call :DeleteRegValue "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Printers\RPC" "RpcUseNamedPipeProtocol"
Call :DeleteRegValue "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Printers" "ForceCSREMFDespooling"
Call :DeleteRegValue "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Printers\PointAndPrint" "RestrictDriverInstallationToAdministrators"
Call :DeleteRegValue "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Printers\PointAndPrint" "UpdatePromptSettings"
Call :DeleteRegValue "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Printers\PointAndPrint" "NoWarningNoElevationOnInstall"
Call :DeleteRegValue "%REGISTRY_KEY%" "SplWOW64TimeOutSeconds"
Call :DeleteRegValue "HKCU\Software\Microsoft\Windows NT\CurrentVersion\Windows" "LegacyDefaultPrinterMode"
Echo.
Echo   [ACTION] Restarting the Print Spooler...
Call :StartSpooler
If ErrorLevel 1 (
    Echo   [WARNING] The Print Spooler did not restart.
) Else (
    Echo   [OK] Spooler restarted.
)
Echo.
Echo  ==========================================================================
Echo   [OK] All tool settings were removed.
Echo   [INFO] A reboot may be required for full effect.
Echo  ==========================================================================
Call :Log "All tool settings restored"
Call :MenuWait
Goto MainMenu

:End
Call :Log "Session ended"
Echo.
Echo   Thank you for using Windows Printer Tools v%VERSION%
If Defined LOG_FILE Echo   Log saved to: "%LOG_FILE%"
Echo.
Exit /B 0

:: =============================[ Subroutines ]=================================

:Log
If Not Defined LOG_FILE Exit /B 0
>>"%LOG_FILE%" Echo [%DATE% %TIME%] %~1
Exit /B 0

:RequireAdmin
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
If "!IS_ADMIN!"=="1" Exit /B 0
Echo.
Echo  [INFO] Administrator rights are required. Requesting elevation...
Set "PT_SELF=%SCRIPT_PATH%"
Powershell -NoProfile -Command "try { Start-Process -FilePath $env:ComSpec -ArgumentList '/k', ('\"' + $env:PT_SELF + '\"') -Verb RunAs -ErrorAction Stop; exit 0 } catch { exit 1 }"
If Not ErrorLevel 1 Exit /B 2
Cls
Echo.
Echo  [ERROR] Administrator privileges are required.
Echo  Right-click this file and choose "Run as administrator".
Echo.
Pause
Exit /B 1

:DetectOS
Set "OS_NAME=Windows 10"
Set "BUILD=0"
Set "BUILD_NUM=0"
For /F "tokens=2,*" %%A In ('Reg Query "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion" /v CurrentBuildNumber 2^>nul ^| Find /I "CurrentBuildNumber"') Do Set "BUILD=%%B"
For /F "tokens=1 delims= " %%A In ("!BUILD!") Do Set "BUILD=%%A"
Set /A BUILD_NUM=BUILD 2>nul
If !BUILD_NUM! GEQ 22000 Set "OS_NAME=Windows 11"
Exit /B 0

:ResolveDesktop
Set "DESKTOP=%USERPROFILE%\Desktop"
For /F "tokens=2,*" %%A In ('Reg Query "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders" /v Desktop 2^>nul ^| Find /I "Desktop"') Do Set "DESKTOP=%%B"
Call Set "DESKTOP=%DESKTOP%"
If Not Exist "%DESKTOP%\" Set "DESKTOP=%USERPROFILE%\Desktop"
If Not Exist "%DESKTOP%\" Set "DESKTOP=%TEMP%"
Exit /B 0

:ResolveSpoolQueue
Set "SPOOL_QUEUE=%SystemRoot%\System32\spool\PRINTERS"
For /F "tokens=2,*" %%A In ('Reg Query "HKLM\SYSTEM\CurrentControlSet\Control\Print" /v DefaultSpoolDirectory 2^>nul ^| Find /I "DefaultSpoolDirectory"') Do If Not "%%B"=="" Set "SPOOL_QUEUE=%%B"
If "!SPOOL_QUEUE:~-1!"=="\" Set "SPOOL_QUEUE=!SPOOL_QUEUE:~0,-1!"
Exit /B 0

:InitLog
Set "DT="
For /F "delims=" %%I In ('Powershell -NoProfile -Command "Get-Date -Format yyyyMMdd_HHmmss" 2^>nul') Do Set "DT=%%I"
If Not Defined DT Set "DT=%DATE:~-4,4%%DATE:~-10,2%%DATE:~-7,2%_%TIME:~0,2%%TIME:~3,2%%TIME:~6,2%"
Set "DT=!DT: =0!"
Set "DT=!DT:/=!"
Set "DT=!DT::=!"
Set "DT=!DT:.=!"
Set "DT=!DT:,=!"
Set "LOG_FILE=%DESKTOP%\PrinterTools_Log_!DT!.txt"
Type Nul > "%LOG_FILE%" 2>nul
If Not Exist "%LOG_FILE%" Set "LOG_FILE=%TEMP%\PrinterTools_Log_!DT!.txt"
If Not Exist "%LOG_FILE%" Set "LOG_FILE="
Exit /B 0

:StopSpooler
Sc Stop %SPOOLER_SERVICE% >nul 2>&1
Set "SPOOLER_STOPPED=0"
For /L %%I In (1,1,15) Do (
    If "!SPOOLER_STOPPED!"=="0" (
        Sc Query %SPOOLER_SERVICE% 2>nul | Find /I "STOPPED" >nul
        If Not ErrorLevel 1 (
            Set "SPOOLER_STOPPED=1"
        ) Else (
            Ping -n 2 127.0.0.1 >nul 2>&1
        )
    )
)
If "!SPOOLER_STOPPED!"=="0" (
    Taskkill /F /IM spoolsv.exe >nul 2>&1
    Ping -n 2 127.0.0.1 >nul 2>&1
    Sc Query %SPOOLER_SERVICE% 2>nul | Find /I "STOPPED" >nul
    If Not ErrorLevel 1 Set "SPOOLER_STOPPED=1"
)
If "!SPOOLER_STOPPED!"=="1" Exit /B 0
Exit /B 1

:StartSpooler
Sc Config %SPOOLER_SERVICE% start= auto >nul 2>&1
Set "SPOOLER_STARTED=0"
For /L %%I In (1,1,5) Do (
    If "!SPOOLER_STARTED!"=="0" (
        Sc Query %SPOOLER_SERVICE% 2>nul | Find /I "RUNNING" >nul
        If ErrorLevel 1 Sc Start %SPOOLER_SERVICE% >nul 2>&1
        Ping -n 2 127.0.0.1 >nul 2>&1
        Sc Query %SPOOLER_SERVICE% 2>nul | Find /I "RUNNING" >nul
        If Not ErrorLevel 1 Set "SPOOLER_STARTED=1"
    )
)
If "!SPOOLER_STARTED!"=="1" Exit /B 0
Exit /B 1

:EnsureSpoolerDependencies
For %%S In (RPCSS DcomLaunch) Do (
    Sc Config %%S start= auto >nul 2>&1
    Sc Query %%S 2>nul | Find /I "RUNNING" >nul
    If ErrorLevel 1 Net Start %%S >nul 2>&1
)
Exit /B 0

:ClearQueueFiles
If Not Exist "%SPOOL_QUEUE%\" (
    Echo   [INFO] Spool folder not found.
    Exit /B 0
)
Del /F /Q /A "%SPOOL_QUEUE%\*" >nul 2>&1
Set "QUEUE_LEFT=0"
For %%A In ("%SPOOL_QUEUE%\*") Do Set /A QUEUE_LEFT+=1
If !QUEUE_LEFT! GTR 0 (
    Ping -n 2 127.0.0.1 >nul 2>&1
    Del /F /Q /A "%SPOOL_QUEUE%\*" >nul 2>&1
    Set "QUEUE_LEFT=0"
    For %%A In ("%SPOOL_QUEUE%\*") Do Set /A QUEUE_LEFT+=1
)
If !QUEUE_LEFT! EQU 0 (
    Echo   [OK] Print queue is empty.
    Call :Log "Print queue cleared"
) Else (
    Echo   [WARNING] !QUEUE_LEFT! files could not be deleted.
    Call :Log "WARNING: queue files remain after delete"
)
Exit /B 0

:RepairSpoolFile
Set "FILE_NAME=%~1"
Set "TARGET=%SYSTEM32_PATH%\%FILE_NAME%"
Set "BACKUP=%TARGET%.old"
Echo   - %FILE_NAME%
If Not Exist "%TARGET%" (
    If Exist "%BACKUP%" (
        Copy /Y "%BACKUP%" "%TARGET%" >nul 2>&1
        If ErrorLevel 1 (
            Echo     [ERROR] Could not restore %FILE_NAME% from backup.
            Call :Log "ERROR: could not restore file from backup"
        ) Else (
            Echo     [FIXED] Restored %FILE_NAME% from backup.
            Call :Log "Restored a spooler file from backup"
        )
        Goto :eof
    )
    If Exist "%SOURCE_PATH%%FILE_NAME%" (
        Copy /Y "%SOURCE_PATH%%FILE_NAME%" "%TARGET%" >nul 2>&1
        If ErrorLevel 1 (
            Echo     [ERROR] Could not copy replacement %FILE_NAME%.
            Call :Log "ERROR: could not copy replacement file"
        ) Else (
            Echo     [FIXED] Copied replacement %FILE_NAME%.
            Call :Log "Copied a replacement spooler file"
        )
        Goto :eof
    )
    Echo     [WARNING] %FILE_NAME% is missing and no backup was found.
    Call :Log "WARNING: a spooler file is missing with no backup"
    Goto :eof
)
Takeown /A /F "%TARGET%" >nul 2>&1
Icacls "%TARGET%" /grant *S-1-5-32-544:F >nul 2>&1
Icacls "%TARGET%" /grant *S-1-5-18:F >nul 2>&1
Echo     [OK] File present; permissions checked.
Call :Log "Spooler file present and permissions checked"
Exit /B 0

:ReplaceSpoolFile
Set "FILE_NAME=%~1"
Set "TARGET=%SYSTEM32_PATH%\%FILE_NAME%"
Set "BACKUP=%TARGET%.old"
Set "SOURCE=%SOURCE_PATH%%FILE_NAME%"
Echo   - %FILE_NAME%
If Not Exist "%TARGET%" (
    If Exist "%BACKUP%" (
        Ren "%BACKUP%" "%FILE_NAME%" >nul 2>&1
        If ErrorLevel 1 (
            Echo     [ERROR] Could not restore %FILE_NAME%.old before replacement.
            Set "REPLACE_FAILED=1"
            Exit /B 1
        )
        Echo     [INFO] Using %FILE_NAME%.old as the current original.
    )
)
If Exist "%BACKUP%" Del /F /Q "%BACKUP%" >nul 2>&1
If Exist "%TARGET%" (
    Takeown /A /F "%TARGET%" >nul 2>&1
    Icacls "%TARGET%" /grant *S-1-5-32-544:F >nul 2>&1
    Icacls "%TARGET%" /grant *S-1-5-18:F >nul 2>&1
    Ren "%TARGET%" "%FILE_NAME%.old" >nul 2>&1
    If ErrorLevel 1 (
        Echo     [ERROR] Could not rename %FILE_NAME%. It may be in use.
        Set "REPLACE_FAILED=1"
        Exit /B 1
    )
)
Copy /Y "%SOURCE%" "%TARGET%" >nul 2>&1
If ErrorLevel 1 (
    Echo     [ERROR] Could not copy %FILE_NAME%.
    If Exist "%TARGET%" Del /F /Q "%TARGET%" >nul 2>&1
    If Exist "%BACKUP%" Ren "%BACKUP%" "%FILE_NAME%" >nul 2>&1
    Set "REPLACE_FAILED=1"
    Exit /B 1
)
Echo     [OK] Replaced %FILE_NAME%.
Call :Log "Replaced a spooler binary"
Exit /B 0

:RollbackSpoolFiles
For %%F In (%FILES_TO_FIX%) Do (
    Set "TARGET=%SYSTEM32_PATH%\%%F"
    Set "BACKUP=!TARGET!.old"
    If Exist "!BACKUP!" (
        If Exist "!TARGET!" Del /F /Q "!TARGET!" >nul 2>&1
        Ren "!BACKUP!" "%%F" >nul 2>&1
        If ErrorLevel 1 (
            Echo   [ERROR] Could not restore %%F from backup.
        ) Else (
            Echo   [OK] Restored %%F from backup.
        )
    )
)
Call :Log "Spooler file rollback completed"
Exit /B 0

:SetDefaultPrinter
Set "PT_PRINTER=%~1"
Powershell -NoProfile -Command "$ErrorActionPreference='Stop'; $n=$env:PT_PRINTER; try { $p = Get-CimInstance Win32_Printer -ErrorAction SilentlyContinue | Where-Object { $_.Name -eq $n -or (($_.ServerName + '\' + $_.ShareName) -eq $n) } | Select-Object -First 1; if (-not $p) { Write-Host '[ERROR] Printer not found.'; exit 1 }; Invoke-CimMethod -InputObject $p -MethodName SetDefaultPrinter -ErrorAction Stop | Out-Null; $d = Get-CimInstance Win32_Printer -Filter 'Default=True' -ErrorAction SilentlyContinue; if ($d -and $d.Name -eq $p.Name) { Write-Host '[OK] Default printer set.'; exit 0 } else { Write-Host '[ERROR] The default printer was not changed.'; exit 1 } } catch { Write-Host ('[ERROR] ' + $_.Exception.Message); exit 1 }"
If ErrorLevel 1 (
    Call :Log "ERROR: failed to set default printer"
) Else (
    Call :Log "Default printer set"
)
Exit /B 0

:PrintTestPage
Set "PT_PRINTER=%~1"
Powershell -NoProfile -Command "$p = Get-CimInstance Win32_Printer -ErrorAction SilentlyContinue | Where-Object { $_.Name -eq $env:PT_PRINTER } | Select-Object -First 1; if (-not $p) { Write-Host '[ERROR] Printer not found.'; exit 1 }"
If ErrorLevel 1 (
    Call :Log "ERROR: test print printer not found"
    Exit /B 1
)
Echo   [ACTION] Sending a test page to: "%~1"
Rundll32 PrintUI.dll,PrintUIEntry /k /n "%~1"
If ErrorLevel 1 (
    Echo   [WARNING] The test page command reported an error.
    Call :Log "WARNING: test print command reported an error"
) Else (
    Echo   [OK] Test page sent. Check the printer for output.
    Call :Log "Test page sent"
)
Exit /B 0

:ApplyRpcFix
Reg Add "%REGISTRY_KEY%" /v %REGISTRY_VALUE% /t REG_DWORD /d 0 /f >nul 2>&1
If ErrorLevel 1 (
    Echo   [ERROR] Could not write %REGISTRY_VALUE%.
    Call :Log "ERROR: could not write the RPC registry value"
    Exit /B 1
)
Echo   [OK] %REGISTRY_VALUE% = 0
Call :Log "RPC registry value set to 0"
Exit /B 0

:ConfigureAdvancedSharing
Netsh AdvFirewall Firewall set rule group="File and Printer Sharing" new enable=Yes >nul 2>&1
If ErrorLevel 1 (
    Echo   [WARNING] Could not enable the File and Printer Sharing firewall group.
) Else (
    Echo   [OK] File and Printer Sharing firewall rules enabled.
)
Netsh AdvFirewall Firewall set rule group="Network Discovery" new enable=Yes >nul 2>&1
If ErrorLevel 1 (
    Echo   [WARNING] Could not enable the Network Discovery firewall group.
) Else (
    Echo   [OK] Network Discovery firewall rules enabled.
)
Sc Config LanmanServer start= auto >nul 2>&1
Sc Query LanmanServer 2>nul | Find /I "RUNNING" >nul
If ErrorLevel 1 Net Start LanmanServer >nul 2>&1
Sc Config FDResPub start= auto >nul 2>&1
Sc Query FDResPub 2>nul | Find /I "RUNNING" >nul
If ErrorLevel 1 Net Start FDResPub >nul 2>&1
Call :Log "Advanced sharing settings checked"
Exit /B 0

:FixWin11RPC
Echo   [INFO] Applying Windows 11 RPC compatibility settings...
Reg Add "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Printers\RPC" /v RpcUseNamedPipeProtocol /t REG_DWORD /d 1 /f >nul 2>&1
If ErrorLevel 1 (
    Echo    [WARNING] Could not set RpcUseNamedPipeProtocol.
) Else (
    Echo    [OK] RpcUseNamedPipeProtocol = 1
)
Reg Add "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Printers" /v ForceCSREMFDespooling /t REG_DWORD /d 0 /f >nul 2>&1
If ErrorLevel 1 (
    Echo    [WARNING] Could not set ForceCSREMFDespooling.
) Else (
    Echo    [OK] ForceCSREMFDespooling = 0
)
Call :Log "Windows 11 RPC settings applied"
Exit /B 0

:DeleteRegValue
Reg Delete "%~1" /v "%~2" /f >nul 2>&1
If ErrorLevel 1 (
    Echo    [--] %~2 was not set or was already removed.
) Else (
    Echo    [OK] Removed %~2
)
Exit /B 0

:MenuWait
Echo.
Pause
Exit /B 0
