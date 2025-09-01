# Windows Printer Tools (Spooler64)

A collection of Windows printer maintenance and troubleshooting utilities packaged as batch scripts. Focused on fixing spooler issues, sharing, drivers, ports, mapping, and common errors like 0x00000709.

## Features

- Full Spooler Repair (stop service, fix permissions, backup DLL/EXE, RPC reg fix, sharing config, restart)
- Clear Print Queue and Restart Spooler
- Apply RPC Authentication registry fix (`RpcAuthnLevelPrivacyEnabled=0`)
- Replace System32 spooler binaries from `Spooler64` folder
- List printers and set default printer
- Backup/Restore printers via PrintBRM
- Driver management (list/remove)
- Create TCP/IP port and add printer
- Map/Unmap network printers (\\server\printer)
- Diagnostics bundle (printers/drivers/ports + event logs zipped to Desktop)
- Fix 0x00000709 default printer error

## Requirements

- Windows 10/11 (Administrator privileges required)
- PowerShell available in PATH (default on modern Windows)
- Optional: PrintBRM (`C:\Windows\System32\spool\tools\PrintBrm.exe`) for backup/restore

## Project Layout

- `PrinterTools.bat` – Launcher that opens the main tool in a new window
- `Spooler64/PrinterTools.bat` – Main menu-driven tool and all features
- `Spooler64/` – Optional replacement binaries (`win32spl.dll`, `localspl.dll`, `spoolsv.exe`)

## Quick Start

1. Right-click `PrinterTools.bat` → Run as administrator
2. In the menu, choose the needed action (numbers shown on screen)
3. Follow prompts; most actions display progress and results

## Common Tasks

- Fix printer sharing/connection issues: choose `1) Full Spooler Repair`
- Clear stuck jobs: choose `2) Clear Print Queue` or `3) Restart Spooler`
- Apply only RPC fix: choose `4) Apply RPC Auth Reg Fix only`
- Replace spooler binaries: put files into `Spooler64\` then choose `5`
- Set default printer: choose `6` (also included inside option `12`)
- Backup/Restore printers: choose `7` (creates/restores `.printerExport`)
- Driver list/remove: choose `8`
- Add TCP/IP printer: choose `9`
- Map or unmap network printers: choose `10`
- Collect diagnostics zip on Desktop: choose `11`
- Fix error 0x00000709: choose `12` (repairs HKCU default printer settings)

## Notes & Tips

- Always run as Administrator for best results.
- Some operations may be blocked by antivirus or EDR; temporarily allow if needed.
- After full repairs or 0x00000709 fix, a sign-out/in or reboot can help.
- For `PrintBRM` backup/restore, logs are written to the Desktop.

## Troubleshooting

- Window closes unexpectedly: the launcher now opens a persistent window. Run `PrinterTools.bat` as admin.
- ". was unexpected at this time.": the script avoids this, but if seen, share the last two printed lines to pinpoint the failing block.
- 0x00000709 persists: ensure you set a valid default printer name, then sign out/in.
- Network printers won't map: verify `\\server\printer` path, credentials, and that File/Printer Sharing and Network Discovery are enabled.

## Safety

- The tool backs up critical spooler files as `.old` before changes.
- Registry changes target printer-related keys and are minimal/reversible.
- Diagnostics include event logs and printer configuration; review before sharing.

## License

Internal utility script. Adapt as needed for your environment.

---

**Copyright © 2024 [github.com/zelsaddr](https://github.com/zelsaddr)**
