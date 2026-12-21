# Sandbox Launcher

Opens **Windows Sandbox** set up the way you want it: memory, internet, shared folder, wallpaper, and apps already installed and configured, all picked in a Windows 11–style window.

Windows Sandbox is a disposable Windows that runs inside your PC. Everything that happens in it is gone when you close the window. It's great for trying out programs and suspicious files, or for browsing without leaving a trace.

<p align="center">
  <img src="docs/window.png" alt="Sandbox Launcher main window" width="420">
  <img src="docs/isolation.png" alt="Box showing how isolated the Sandbox is from the PC" width="420">
</p>

## Before downloading: does your PC have Sandbox?

Windows Sandbox only exists on **Windows 11 Pro, Enterprise or Education**. To check yours, open **Settings › System › About** and look at the **Edition** line.

- If it says **Home**, Sandbox doesn't exist on your Windows and this program won't work. If you install it anyway, the installer tells you and installs nothing.
- If it says **Pro**, **Enterprise** or **Education**, go ahead.

**Virtualization** must also be on. On most PCs it already is. To check, open Task Manager (Ctrl + Shift + Esc), go to **Performance › CPU** and see if "Virtualization" says **Enabled**. If it doesn't, the program explains what to do.

## Install in 3 steps

1. Download **`SandboxLauncher.zip`** from the [latest release](https://github.com/toybile/sandbox-launcher/releases/latest).
2. Right-click the ZIP, choose **Extract All** and open the extracted folder.
3. Double-click **`Install.cmd`**.

The installer opens by checking your PC: Windows 11, edition, virtualization and whether Windows Sandbox is turned on. If the PC can't run Sandbox, it tells you and installs nothing. If Sandbox is only turned off, it offers to turn it on: Windows asks for administrator permission and you need to restart the PC at the end. After that, look for **Sandbox Launcher** in the Start menu.

<p align="center"><img src="docs/installer.png" alt="Installer checking the PC" width="380"></p>

### "Windows protected your PC"

The first time, Windows may show a blue screen with this warning. It appears for any new program that doesn't have a paid digital signature yet, not because anything wrong was found. To continue, click **More info** and then **Run anyway**.

To avoid the warning, before extracting, right-click the ZIP, choose **Properties**, check **Unblock** and click **OK**.

## Is it safe?

- **The code is open.** Everything the program does is in the files on this page, as readable text (PowerShell). Nothing is compiled or hidden.
- **It doesn't need administrator rights to work.** It only asks once, if you choose to turn Windows Sandbox on, and Windows itself does that.
- **It installs only in your user folder** (`%LOCALAPPDATA%\Programs\Sandbox Launcher`), without touching the system.
- **It doesn't collect or send any of your data.** It only goes online to show app icons and, inside the Sandbox, to download the apps you picked, always from the official sites or through Microsoft's winget.
- **What runs in the Sandbox stays in the Sandbox.** The isolation box shows, as a percentage and in plain words, what each option opens between the Sandbox and your PC. To test a suspicious file, use the **Maximum** level.
- **It uninstalls completely.** Go to **Settings › Apps › Installed apps** and look for **Sandbox Launcher**.

## What it does

- **Ready-made presets** (Complete, Browse, Isolated), and you can save your own.
- **Isolation meter** (click it to see what each option opens), showing how separated the Sandbox is from your PC with the chosen options.
- **RAM, internet, graphics card and copy and paste**, on or off.
- **Shared folder** with the PC, writable or read-only.
- **Wallpaper**: the same as your PC's, the default one, or an image of your own.
- **Apps installed automatically**, in their latest version: Firefox, Chrome and WinRAR, and any other winget app through search (Brave, VLC, Python...). You choose which ones get pinned to the taskbar.
- **Apps from your PC**: add any program or installer, or let the launcher find the most relevant installed ones. Inside, it tries to download the app again through winget; if that fails, it uses the program's folder on your PC (read-only) or runs the installer.
- **Search** in the app list.
- **Languages**: English, Portuguese, Spanish, French, German and Italian (or the system one). The installer also speaks the Windows language.
- **Apps already configured**: browsers open straight on Google or DuckDuckGo, without welcome screens and without asking to become the default.
- **Microsoft cleanup** (each item is optional): hide Edge, clean taskbar, no tips and ads, Defender off.
- **Setup progress** shows in the window itself.
- **Clear notices** when the Sandbox can't open (Windows Home, Sandbox turned off or virtualization off), with what to do.

<p align="center"><img src="docs/enable.png" alt="Notice when Windows Sandbox is turned off" width="380"></p>

## Where things live

| What | Where |
|---|---|
| Program | `%LOCALAPPDATA%\Programs\Sandbox Launcher` |
| Your presets and last choice | `%LOCALAPPDATA%\Sandbox Launcher` |
| Shared folder (default, can be changed in the window) | `Documents\Sandbox Compartilhado` |
| Log of the last setup | `%USERPROFILE%\.sandbox-launcher\status\preparacao.log` |

## How it works

The window (`src/SandboxLauncher.ps1`, PowerShell + WPF) builds a `.wsb` file with the chosen options and opens the Sandbox. Inside, `src/prepare.ps1` runs at sign-in: it applies the wallpaper and the tweaks, downloads the apps from the official sites and configures them. It also writes its progress to a folder the window watches.

Windows Sandbox can't open a `.wsb` or share folders from inside `AppData`, so the `.wsb` and the folders handed to the Sandbox live in a hidden folder, `%USERPROFILE%\.sandbox-launcher`. To show progress even in Isolated mode, the Sandbox always gets that small writable folder. It only holds the status file and the log.

The UI text is written in Portuguese in the code; `src/languages.tsv` holds the translations into the other languages. New UI text needs a line there.

## License

MIT. See [LICENSE](LICENSE).
