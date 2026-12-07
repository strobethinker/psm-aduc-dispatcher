# CyberArk PSM Dispatcher – Active Directory Users and Computers (ADUC)

AutoIt dispatcher for a CyberArk PSM connection component that opens **ADUC (dsa.msc)** using a vaulted AD account's network credentials (the same as `runas /netonly`). It then gives the MMC process ID to PSM so the session is recorded and monitored.

## Getting the file onto the PSM server (no copy and paste)

Copying and pasting through a remote console (Skytap, RDP, and so on) often turns straight quotes into smart quotes (`" "`), which breaks AutoIt. Download the raw file directly on the PSM server instead:

```powershell
Invoke-WebRequest -UseBasicParsing `
  -Uri "https://raw.githubusercontent.com/strobethinker/psm-aduc-dispatcher/main/PSM-ADUC-Dispatcher.au3" `
  -OutFile "C:\Program Files (x86)\CyberArk\PSM\Components\PSM-ADUC-Dispatcher.au3"
```

## Build

1. Install AutoIt (with SciTE/Aut2Exe) on the PSM server.
2. Make sure `PSMGenericClientWrapper.au3` (shipped with PSM in the `Components` folder) is in the same folder as the script.
3. Compile `PSM-ADUC-Dispatcher.au3` to `PSM-ADUC-Dispatcher.exe` (x86 is fine, because the script turns off WOW64 redirection to start the 64-bit MMC).

## Connection component (PVWA)

- **Client Dispatcher:** `"{PSMComponentsFolder}\PSM-ADUC-Dispatcher.exe" "{PSMComponentsFolder}"`
- **Client Invoker:** `ClientDispatcher`
- Add the component to the platform of your AD domain account.
- Account properties used: `Username`, `Password`, `Address` (domain FQDN).

## AppLocker (PSM hardening)

Add these to `PSMConfigureAppLocker.xml` and run `PSMConfigureAppLocker.ps1`:

```xml
<Application Name="PSM-ADUC-Dispatcher" Type="Exe" Path="C:\Program Files (x86)\CyberArk\PSM\Components\PSM-ADUC-Dispatcher.exe" Method="Hash" />
<Application Name="MMC" Type="Exe" Path="C:\Windows\System32\mmc.exe" Method="Publisher" />
```

The RSAT AD DS tools (`RSAT-ADDS-Tools`) must be installed on the PSM server so that `dsa.msc` is present.
