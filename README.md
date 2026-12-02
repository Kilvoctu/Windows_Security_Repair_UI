# Windows Security (Repair UI)

A standalone replacement dashboard for **Microsoft Defender Antivirus** for when the
Windows Security UI is broken or unusable while Defender itself still functions.

Self-contained into a single PowerShell script with a dark-themed UI.

![Screenshot](screenshot.png)

I made this because my Windows Security UI never loads, nothing I've tried fixed it, and I'm not going to reinstall Windows.<br>
This script talks to Defender and Windows APIs through public interfaces (`Get-MpComputerStatus`, `Get-MpPreference`, 
`Get-NetFirewallProfile`, `Get-ProcessMitigation`, `MpCmdRun.exe`, ...).<br>


## Setup

1. Have Windows 10/11 and Windows PowerShell 5.1 (built into Windows).
2. Microsoft Defender Antivirus is running.
3. Download `DefenderUI.ps1`.
4. Put it in a folder you can write to.
5. Run it and approve the UAC prompt.

> **Troubleshooting:** if Windows refuses to run the script (*"running scripts is
> disabled on this system"*), run `powershell -ExecutionPolicy Bypass -File .\DefenderUI.ps1`
> or use the included `Launch Repair UI.bat`.

Close the window when done; settings are saved on close.


## Features

- **Home**: "Security at a glance" status cards, click a card to jump to that area
- **Virus & threats**: quick / full / custom / offline scans, signature updates, threat list with per-threat removal, exclusions manager, ransomware protection (Controlled Folder Access), scheduled scans, all protection toggles
- **Firewall & network**: per-profile switches with active-network display, block-all-incoming, rules table (filter / enable / disable / delete / create), restore defaults
- **App & browser control**: SmartScreen (apps & files, Edge, Store), PUA blocking, exploit protection with system and per-program mitigation editing
- **Device security**: memory integrity (HVCI), vulnerable driver blocklist, Credential Guard / VBS status, Secure Boot, TPM


## Notes

- A settings file (`DefenderUI.settings.json`) is created next to the script to remember window preferences.
- **Tamper Protection** may block some setting changes, noted in the activity log.
- The **Offline scan** button reboots the PC into Defender Offline.
- This is not a fix for a broken `SecurityHealthService`.
- Fully offline. All actions run locally against your PC's Microsoft Defender.
- I tested most, but not every single feature.

## License

MIT License, Copyright (c) 2026 Kilvoctu — see [LICENSE](LICENSE).
