# Windows Printer Tools (Spooler64) v2.2

The **Ultimate Windows Printer Troubleshooting Utility** - A comprehensive collection of printer maintenance, repair, and diagnostic tools for Windows 10 and 11.

## What changed in v2.2

- Fixed the missing `ApplyRpcFix` label. Full Spooler Repair step 4 and option 4 now apply `RpcAuthnLevelPrivacyEnabled=0` instead of failing with "cannot find the batch label".
- Backup/Restore now invoke PrintBRM through PowerShell and verify the backup file and the PrintBRM log. This avoids a PrintBRM failure where it returns exit code 0, creates no backup, and logs an error, which the old check reported as success.
- Windows 10/11 detection now reads the real build number, so option 5 uses the correct OS folder and Windows 11 fixes actually run.
- Full Spooler Repair is non-destructive: it never renames a system file without a replacement. It also restores `win32spl.dll.old`, `localspl.dll.old`, and `spoolsv.exe.old` when a previous run left a system file missing.
- Binary replacement checks the source files first, backs up each original to `.old`, verifies the spooler starts, and rolls back automatically on failure. It refuses to run on non-x64 Windows (ARM64 or 32-bit).
- Every menu option is reachable again. Driver removal, for example, was previously skipped because a command ran unconditionally after the menu choice.
- The tool checks elevation reliably (`fltmc`, `net session`, or integrity level) and requests UAC elevation itself.
- Logging works when the Desktop is redirected (for example OneDrive) and no longer depends on WMIC, which is removed in newer Windows 11 builds.
- User input is passed to PowerShell through environment variables, so printer names and paths with quotes or spaces are handled safely.
- Clear Print Queue waits for the spooler to stop and deletes hidden, system, and read-only spool files too.

## ✨ Features

### Quick Actions
| Option | Feature | Description |
|--------|---------|-------------|
| 18 | **Status Dashboard** | Real-time health check of spooler, printers, queue, and registry |
| 19 | **Test Print** | Send test page to any printer |
| 20 | **Restore All Settings** | Undo all registry modifications made by this tool |

### Repair & Fix
| Option | Feature | Description |
|--------|---------|-------------|
| 1 | Full Spooler Repair | Non-destructive repair of the spooler, queue, permissions, registry, and sharing |
| 2 | Clear Print Queue | Stop the spooler, remove stuck jobs, and verify the queue is empty |
| 3 | Restart Spooler | Quick service restart with status verification |
| 4 | RPC Registry Fix | Apply RpcAuthnLevelPrivacyEnabled=0 |
| 5 | Replace Binaries | Auto-selects Windows 10/11 binaries, keeps `.old` backups, and rolls back on failure |
| 12 | Fix 0x00000709 | Default printer error fix |
| 13 | Fix 0x0000011b | Network printer error (PrintNightmare workaround) |

### Management
| Option | Feature | Description |
|--------|---------|-------------|
| 6 | List/Set Default | View printers and change default |
| 7 | Backup/Restore | Export/Import via PrintBRM with detailed logging |
| 8 | Driver Management | List or remove printer drivers |
| 9 | Add TCP/IP Printer | Create port and add network printer |
| 10 | Map/Unmap Network | Connect to \\\\server\\printer shares |

### Security & Diagnostics
| Option | Feature | Description |
|--------|---------|-------------|
| 11 | Diagnostics Bundle | Collect logs, registry, updates into ZIP |
| 14 | Point-and-Print Hardening | Prevent malicious driver installation |
| 15 | Driver Timeout | Set the splwow64 driver host timeout to 120 seconds |
| 16 | Windows Troubleshooter | Launch built-in troubleshooter |
| 17 | Reset Folder Perms | Fix corrupted spool folder ACLs |

## 🔧 Requirements

- Windows 10 or Windows 11 (x64)
- **Administrator privileges**. The tool requests UAC elevation automatically; right-click → Run as administrator also works.
- PowerShell (included in Windows)

## 📁 Project Structure

```
PrinterTools/
├── PrinterTools.bat           # Launcher
├── README.md                  # This file
└── Spooler64/
    ├── PrinterTools.bat       # Main tool (20 options)
    ├── Windows 10/            # Win10 replacement binaries
    │   ├── PrinterTools.bat   # Compatibility shim for the main tool
    │   ├── win32spl.dll
    │   ├── localspl.dll
    │   └── spoolsv.exe
    └── Windows 11/            # Win11 replacement binaries
        ├── win32spl.dll
        ├── localspl.dll
        └── spoolsv.exe
```

## 🚀 Quick Start

1. Double-click `PrinterTools.bat` (approve the UAC prompt) or right-click → **Run as administrator**
2. Select option **18** (Status Dashboard) to see system health
3. Choose the appropriate fix from the menu

## 💡 Common Scenarios

| Problem | Solution |
|---------|----------|
| Can't print anything | Option 1 (Full Repair) |
| Print jobs stuck | Option 2 (Clear Queue) |
| Network printer won't connect | Option 13 (Fix 0x0000011b) |
| Can't set default printer | Option 12 (Fix 0x00000709) |
| Need to verify fix worked | Option 19 (Test Print) |

## 🔒 Safety

- ✅ All actions logged to `Desktop\PrinterTools_Log_*.txt` (falls back to `%TEMP%` if the Desktop is unavailable)
- ✅ Binary replacement keeps each original as a `.old` backup and rolls back when the spooler fails to start
- ✅ Full Spooler Repair restores `.old` backups when a system file is missing
- ✅ Security warnings before risky operations
- ✅ Service stop/start is verified instead of assumed

## 📝 License

Internal utility script. Adapt as needed for your environment.

---
