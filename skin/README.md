# PC Monitor skin for PhoneBox

This fork is **[PhoneBox](https://github.com/ersinkoc/phonebox) by Ersin Koç (MIT)** with the look and name of
[PC Monitor](https://github.com/WattsBR/PC-Monitor). It is an **unofficial** build, maintained by André Bueno Fleury.
Every feature is PhoneBox's. Report bugs in features to PhoneBox. Report bugs in the look to this fork.

## How it works

The `main` branch is PhoneBox's `main`, plus this `skin/` folder and the fork's own workflow. No PhoneBox file is
edited in git, so a new PhoneBox version merges without conflicts.

`skin/apply.ps1` runs on the working copy before the build:

| Kind | Where | What |
|---|---|---|
| Replaced files | `skin/files/**` | The tray and settings icon (`phonebox.ico`), the panel icons, and the web app manifest. |
| Added files | `skin/files/**` | `skin-pcmonitor.css` (the Default theme in PC Monitor colours) and the Geist fonts (OFL). |
| Anchored edits | `skin/edits.json` | Titles and the name shown to people, plus the credit in the settings header. Also the default accent colour, and the update repository (`buenofleury/phonebox`). |

Each anchored edit names the exact text it replaces and how many times that text must occur. If PhoneBox changes it,
`apply.ps1` stops and names the edit, so nothing half-skinned gets built.

```powershell
skin/apply.ps1 -Check   # only verify the anchors; writes nothing
skin/apply.ps1          # apply (running it again changes nothing)
skin/apply.ps1 -Reset   # restore PhoneBox's files from git
```

## What stays PhoneBox

Internal names are not changed. That covers the `PhoneBoxAgent` executable, the `%APPDATA%\PhoneBox` folder, ports
8765/8766, cookies, the API, and the help texts that say what PhoneBox does. Updates and community add-ons keep
working as a result. It also means this build and the official PhoneBox cannot run on the same computer.

## Credits

PhoneBox: Copyright (c) Ersin Koç, MIT License (see `LICENSE`). Geist and Geist Mono: The Geist Project Authors,
SIL Open Font License 1.1 (`android/app/src/main/assets/www/fonts/OFL-Geist.txt` after the skin is applied).
