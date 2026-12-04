# FastTrackPanel: M-Audio Fast Track Pro on Windows 11 and Windows 10

English | [Portugues (Brasil)](README.pt-BR.md) | Website: <https://raimundos54.github.io/FastTrackPanel/>

A free, open-source tool for the **M-Audio Fast Track Pro** USB audio interface on **Windows 11** and **Windows 10**.
It fixes the **muffled sound after Windows starts**, manages the Fast Track Pro's channels and default devices, and
can switch the interface between **M-Audio's driver** and **Windows' built-in USB Audio driver** (and back).

**[Download FastTrackPanel-Setup.exe](https://github.com/RAIMUNDOS54/FastTrackPanel/releases/latest/download/FastTrackPanel-Setup.exe)**
(120 KB, no administrator rights) or the
[portable zip](https://github.com/RAIMUNDOS54/FastTrackPanel/releases/latest/download/FastTrackPanel-portable.zip).

![FastTrackPanel window](docs/screenshot.png)

## Is there a Windows 11 driver for the M-Audio Fast Track Pro?

No official one. M-Audio's last Fast Track Pro package is **6.1.11** with driver **5.10.0.5142**
(`MAudioFastTrackPro.sys`, 2015), made for Windows 10. It installs and runs on Windows 11, but many owners report
problems with it. FastTrackPanel works around the most common one and gives you a way out of the others.

## Problems this helps with

| Symptom | What FastTrackPanel does |
|---|---|
| **Muffled, "underwater", dull or distorted sound right after Windows starts or after logon** | Fixes it automatically 30 s after every logon, the same as unticking and re-ticking the output in the M-Audio Panel, without opening it. |
| **Sound only comes back after disabling and enabling the Fast Track Pro in its control panel** | The **Reset output** button and the automatic reset do that for you, and check it worked. |
| **Sound turns muffled later, in the middle of a song, video or movie** | Press **Ctrl+Alt+F** anywhere: the same reset, without opening anything (Start-menu shortcut "Reset Fast Track Pro output"). |
| **Blue screen (BSOD) naming `MAudioFastTrackPro.sys`** (`DRIVER_IRQL_NOT_LESS_OR_EQUAL`, `IRQL_NOT_LESS_OR_EQUAL`, `DRIVER_POWER_STATE_FAILURE`), often under heavy load | **Driver...** moves the interface to Windows' own driver, so the old driver is not loaded at all. |
| **Windows Security > Memory integrity cannot be turned on because of an incompatible M-Audio driver** | Same: with Windows' driver the M-Audio package is removed (a copy is kept to switch back). |
| **Outputs or inputs missing, wrong default device after a reboot** | Turn channels on or off and set the default output and input in one window. |

FastTrackPanel does not patch or replace M-Audio's driver. It uses it as installed, or Windows' own driver.

## Download and install

1. Install M-Audio's Fast Track Pro driver from M-Audio's website, if it is not installed yet.
2. Run [FastTrackPanel-Setup.exe](https://github.com/RAIMUNDOS54/FastTrackPanel/releases/latest/download/FastTrackPanel-Setup.exe).
   It installs for your user only (`%LOCALAPPDATA%\Programs\FastTrackPanel`). Windows SmartScreen may warn about an
   unknown publisher, because the program is not code-signed yet: choose *More info*, then *Run anyway*.
3. Keep "Fix the muffled sound automatically after logon" ticked.

Checksums are in `SHA256SUMS.txt` on the [release page](https://github.com/RAIMUNDOS54/FastTrackPanel/releases/latest).
Uninstall from Settings > Apps. One 64 KB program, no driver, no service; the Visual Basic 6 runtime it needs ships
with Windows.

## Use

| Control | What it does |
|---|---|
| Channels | Every Fast Track Pro channel Windows shows. Unticking one disables it (Windows Sound panel > Disable). |
| Default output / Default input | Makes that channel the Windows default (all roles). |
| Reset the output automatically after logon | Adds or removes a shortcut in your Startup folder that runs `FastTrackPanel.exe /reset /delay 30`. |
| Reset output | Does the reset now. **Ctrl+Alt+F** does it from anywhere. |
| Driver... | Switches between M-Audio's driver and Windows' driver (see below). |
| M-Audio... / Sound... | Opens the M-Audio Panel / the Windows Sound panel. |

With M-Audio's driver, channels turned off in the M-Audio Panel do not exist for Windows, so they are not listed.

### How the reset works

Since 1.0.8 FastTrackPanel talks to M-Audio's driver directly, with the same driver call the M-Audio Panel makes
through its helper program, so no window opens and nothing is clicked. It reads the channels and the sample rate
from the driver, turns off only the output that is on (Outputs 1 & 2 or Outputs 3 & 4), waits until Windows reports
it gone, turns it back on, waits until it is back and sets the default output and input again. It ends with exactly
the channels and sample rate it found, and never changes the sample rate. Results go to `FastTrackPanel.log`
beside the exe; `FastTrackPanel.exe /status` shows what the driver reports without changing anything.

While audio is streaming the driver should not get channel changes (the M-Audio Panel locks its controls then), so
the reset changes nothing and says so: pause playback and press Ctrl+Alt+F again. Programs that capture the PC's
sound keep the output streaming even when nothing plays, for example remote-desktop tools such as RustDesk. (Earlier
workarounds were removed because with M-Audio's driver they could leave the sound broken until Windows restarted:
moving playback away and disabling the output in 1.0.4, and a software device restart in 1.0.6. When the sound is
lost and the reset does not bring it back, restart Windows.)

### M-Audio's driver or Windows' driver?

| | M-Audio's driver | Windows' USB Audio driver |
|---|---|---|
| Muffled sound after startup | yes (FastTrackPanel fixes it) | no |
| Crashes from `MAudioFastTrackPro.sys` | possible | no |
| Bit depth / sample rate | 24-bit, up to 96 kHz | 16-bit, 44.1 kHz output |
| ASIO, M-Audio Panel | yes | no (ASIO4ALL or FlexASIO can add ASIO) |
| Outputs | 1/2 and 3/4 (S/PDIF) | 1/2 and 3/4 (S/PDIF follows 3/4) |
| Voice recording, our test | fuller | thinner (about 6 dB more 8-12 kHz) |

**Driver...** saves M-Audio's driver package to `%LOCALAPPDATA%\FastTrackPanel\M-Audio driver` before removing
it, so you can switch back at any time. Windows asks for administrator permission; sound stops for about a minute.
Close Audition, your DAW and other audio programs first. If Windows cannot unload the old driver at once, it asks
for a restart; open FastTrackPanel once afterwards (or let the logon reset run) and it enables the new channels and
restores the default output and input. Details go to `%LOCALAPPDATA%\FastTrackPanel\driver-switch.log`.

### Command line

Results are written to `FastTrackPanel.out` beside the exe.

```
FastTrackPanel.exe /list                     channels, states, defaults, endpoint ids
FastTrackPanel.exe /reset [/delay <s>]       the output reset (M-Audio's driver)
FastTrackPanel.exe /install | /uninstall     automatic reset after logon on / off
FastTrackPanel.exe /driver windows | maudio  driver switch (asks for administrator permission)
FastTrackPanel.exe /enable <id> | /disable <id> | /default <id>
```

### Channel names

M-Audio's driver names its channels "Line 1/2" and "S/PDIF"; Windows' driver calls every channel "Analog
Connector". FastTrackPanel shows the M-Audio Panel's wording for both. To rename one, copy
`FastTrackPanel.ini.example` to `FastTrackPanel.ini` (ids from `/list`).

## Donate

FastTrackPanel is free. If it saved your Fast Track Pro, you can support it through
**[PayPal](https://www.paypal.com/donate/?business=punkore8%40gmail.com&no_recurring=0&item_name=FastTrackPanel&currency_code=USD)**
(punkore8@gmail.com). In Brazil, Pix is in the [Portuguese README](README.pt-BR.md#doações).

## Build

Visual Basic 6 (SP6) and NSIS 3: `powershell -NoProfile -File build.ps1 -Release` builds `FastTrackPanel.exe`,
`dist\FastTrackPanel-Setup.exe`, `dist\FastTrackPanel-portable.zip` and `dist\SHA256SUMS.txt`. Source files must
keep Windows (CRLF) line endings (`.gitattributes`); VB6 cannot load a form file with LF only.

## Notes

- Not affiliated with or endorsed by inMusic Brands (M-Audio) or Avid. M-Audio and Fast Track are their trademarks,
  used here only to say which hardware this tool is for.
- FastTrackPanel does not include or modify any M-Audio file. The reset needs M-Audio's own driver package and
  Panel, installed from M-Audio.
- Enabling, disabling and default devices use `IPolicyConfig`, the undocumented interface the Windows Sound panel
  itself uses; a future Windows version could change it.
- License: [MIT](LICENSE).

Keywords: M-Audio Fast Track Pro Windows 11 driver, Fast Track Pro Windows 10, Fast Track Pro not working, muffled
sound, distorted sound, no sound after reboot, MAudioFastTrackPro.sys blue screen, BSOD, memory integrity
incompatible driver, M-Audio control panel disable enable, S/PDIF output, USB audio interface.
