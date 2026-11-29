# Vivobook runbook (lena)

This is the maintenance runbook for the ASUS Vivobook 16 M1605YA. Architecture is
in [ARCHITECTURE.md](ARCHITECTURE.md); everyday commands are in
[COMMANDS.md](COMMANDS.md).

## Machine and users

- NixOS 26.05 stable, `linuxPackages_latest` (7.3) for the MediaTek MT7902
  Wi-Fi/Bluetooth, `hardware.enableRedistributableFirmware = true`.
- KDE Plasma 6, only Wayland session, no niri/umbriel/noctalia.
- `lena`: daily user, KDE, non-wheel, home-manager profile.
- `descryx`: maintenance account, wheel, SSH key, zsh, no home-manager profile.
  Hidden from SDDM on this host with `services.displayManager.hiddenUsers`, so
  lena is the only visible user and the theme's index-0 default.
- Generations: keep 5 system generations (`configurationLimit` and
  `nh clean --keep 5`). No btrfs snapshot service.
- Printer: Canon PIXMA TS5050 over 2.4 GHz Wi-Fi (AirPrint printing, eSCL
  scanning) and USB as the fallback.
- NumLock at the SDDM greeter: SDDM's `Numlock=on` only works with its X11
  greeter. Vivobook runs the Wayland greeter under KWin, which reads
  `[Keyboard] NumLock` from `/var/lib/sddm/.config/kcminputrc` (0 = on).
  `modules/desktop/sddm/system.nix` writes that key with a oneshot before the
  display manager; lena's own `kcminputrc` uses the same value.

## Before installing

1. Back up everything from Windows to the exFAT USB. Mark OneDrive folders
   "Always keep on this device" before copying; BitLocker volumes must be
   decrypted from Windows first. Shut Windows down fully, not Fast Startup.
2. Copy that USB to desk before reusing it as the installer. Desk has space on
   `/home`, `/mnt/games` and `/mnt/very-hard-drive`. The same USB can then be
   written with the NixOS 26.05 ISO. Ventoy is the alternative if you need the
   ISO and data on one USB.
3. The 26.05 installer ISO uses the 6.18 kernel and has no MT7902 driver. Use
   Ethernet, phone USB tethering or a USB Wi-Fi dongle during install. The
   installed host gets 7.3 and the firmware.
4. Confirm the repo has `hosts/vivobook` and `nixosConfigurations.vivobook`, and
   that the stable build/VM test has passed on desk.

## OpenCode and LearnHarness data from Windows

OpenCode on Windows uses the XDG-style path, not `%LOCALAPPDATA%`:

```text
C:\Users\<user>\.local\share\opencode\
  opencode.db
  opencode.db-wal
  opencode.db-shm
  auth.json        <- secret; prefer re-login
  snapshot\
  tool-output\
  shell\
  repos\
```

`opencode debug paths` confirms the exact path. Quit OpenCode before copying the
database. The portable option is `opencode session export <id>` on Windows and
`opencode session import` on NixOS.

On NixOS the data belongs in `~/.local/share/opencode`, the config in
`~/.config/opencode`, and optional state in `~/.local/state/opencode`. After
copying, `chown -R lena:users` if the files land under lena's account. Do not put
`auth.json` on an unencrypted USB unless you accept the risk; sign in again on
the target.

Version note: 26.05 stable still ships `opencode-desktop` 1.15.10, which cannot
read a 2.x database. `users/lena/home.nix` therefore takes 2.2.6 (the version
desk runs) from the unstable input. It is the only unstable package on this
host; do not "fix" it back to the stable one without exporting her sessions
first.

LearnHarness is an Electron AppImage. Launch it once after install to see which
directory it creates (`~/.config/learnharness` or `~/.config/LearnHarness`), then
replace that directory with the Windows data folder. Documents go to
`/home/lena/Documents`, `Pictures`, etc., followed by
`sudo chown -R lena:users /home/lena/...`.

## Install

Work from the NixOS 26.05 installer with a network connection.

1. Partition the target NVMe. Confirm the device first (`lsblk -o
   NAME,SIZE,MODEL,SERIAL,FSTYPE`); the Windows disk is the one with the
   Microsoft/EFI partitions. Then, with the repo's label-based layout (no LUKS,
   no swap):

   ```sh
   DISK=/dev/nvme0n1   # verify before every destructive command below
   sgdisk --zap-all "$DISK"
   sgdisk -n1:0:+1G -t1:ef00 -c1:boot  "$DISK"
   sgdisk -n2:0:0   -t2:8300 -c2:nixos "$DISK"
   mkfs.fat -F32 -n boot "${DISK}p1"
   mkfs.btrfs -L nixos "${DISK}p2"
   mount "${DISK}p2" /mnt
   btrfs subvolume create /mnt/@{,@home,@nix,@log}
   umount /mnt
   ```

   The labels are case-sensitive because `hardware-configuration.nix` uses
   `/dev/disk/by-label/boot` and `/dev/disk/by-label/nixos`. Check with
   `sudo blkid`; `mkfs.fat` keeps `boot` lowercase, but if it comes out as
   `BOOT` fix it with `sudo fatlabel "${DISK}p1" boot`.

2. Mount the subvolumes under `/mnt` in the order the configuration expects:

   ```sh
   mount -o subvol=@ "${DISK}p2" /mnt
   mkdir -p /mnt/{home,nix,var/log,boot}
   mount -o subvol=@home "${DISK}p2" /mnt/home
   mount -o subvol=@nix  "${DISK}p2" /mnt/nix
   mount -o subvol=@log  "${DISK}p2" /mnt/var/log
   mount "${DISK}p1" /mnt/boot
   lsblk -f   # expect nixos on /mnt/{,home,nix,var/log} and boot on /mnt/boot
   ```
3. `hosts/vivobook/hardware-configuration.nix` is already the real file for
   this machine and is what the installed system boots with. Generating a
   fresh one is optional: `nixos-generate-config --root /mnt --no-filesystems
   --show-hardware-config` prints it. Diff it against the committed file and
   only adopt module lists that are missing; keep the label-based
   `fileSystems` by hand.
4. Clone this repo on the live system, `git add` the generated hardware file
   (the flake cannot see untracked files), and run:

   ```sh
   nixos-install --flake /path/to/repo#vivobook --root /mnt
   ```

5. Reboot. Set passwords with `sudo passwd lena` and `sudo passwd descryx`.
   `descryx` is hidden from SDDM but can log in over SSH or a TTY; its password
   is for `sudo`.
6. SSH from desk with the committed public key. Verify Wi-Fi on 5 GHz, Bluetooth,
   suspend/resume, internal microphone, touchpad and the webcam.

## Printer and scanner

The printing module enables CUPS, gutenprint and SANE. `my.printing.network`
adds Avahi (mDNS discovery) and the `sane-airscan` backend (eSCL and WSD), and
keeps cups-browsed off because both queues are declared in
[`hosts/vivobook/printing.nix`](../hosts/vivobook/printing.nix):

| Queue | Path | Driver |
| --- | --- | --- |
| `Canon_TS5050_WLAN` (default) | AirPrint/IPP Everywhere over Wi-Fi | driverless (`model = "everywhere"`) |
| `Canon_TS5050` | USB | gutenprint |

`hardware.printers` would run `lpadmin` on every activation, and the Wi-Fi queue
makes it query the printer at that moment, so a switch with the printer off
would fail the activation. The queue and PPD persist, so the host moves that
unit off the activation path (`wantedBy = mkForce []`) and re-asserts it from
`ensure-printers.timer` two minutes after boot. `nh os switch` therefore never
needs the printer.

A new machine, or a deleted CUPS queue, still needs one run with the printer on:
power it on and run `sudo systemctl start ensure-printers`, or boot with it on
and wait two minutes. A boot with the printer off leaves one failed unit in
`systemctl --failed`; it does not affect existing queues or printing.

The TS5050 is 2.4 GHz only, so its Wi-Fi network is the 2.4 GHz side of the
router; the laptop stays on 5 GHz. Both must be the same LAN with client/AP
isolation off, and the 2.4 GHz network needs WPA2 (the printer has no WPA3). The
queue uses the discovered DNS-SD name, so a new DHCP address does not break it.
The values below came from these commands; re-run them if the queue ever has to
be rebuilt:

```sh
lpinfo -v | grep -i dnssd
avahi-browse -rt _ipp._tcp
airscan-discover
scanimage -L
```

- Printing service: `dnssd://Canon%20TS5000%20series._ipp._tcp.local/?uuid=00000000-0000-1000-8000-00BBC1D8E557`
- Printer host name: `D8E557000000.local`, address 192.168.178.29 (DHCP)

Scanning needs no queue: `sane-airscan` finds `_uscan._tcp` over mDNS, so
`scanimage -L` lists `airscan:e0:Canon TS5000 series`. Skanpage shows the same
device twice, `airscan:e0:...` and `escl:https://<ip>:443`: sane-airscan ships an
`escl` alias next to `airscan` and both drive the same scanner. Pick the
`airscan:` entry - it selects eSCL/WSD itself and its name has no DHCP address in
it. Scanning over USB through sane-pixma still works with the cable in.

Print a test page and scan once with Skanpage once the queue exists. The
driverless PPD already defaults to A4 (`lpoptions -p Canon_TS5050_WLAN -l` shows
`*A4`), so the WLAN queue sets no `ppdOptions`. To revert the Wi-Fi path, turn
`my.printing.network.enable` off: the USB queue stays and `Canon_TS5050_WLAN` has
to be removed once with `lpadmin -x Canon_TS5050_WLAN`, because
`hardware.printers` never deletes queues.

Gutenprint marks the TS5050 driver EXPERIMENTAL; that now only affects the USB
queue. If its output is unacceptable, `cnijfilter2` has only the generic TS5000
series PPD.

## Wrong-layout text (Deutsch ↔ Russisch)

lena cycles between `de` and `ru` with Alt+Shift. The US layout is deliberately
not configured: KWin 6.6's Wayland path cycles every entry in `LayoutList` and
does not implement the "spare layouts" feature from the KDE handbook, so a third
layout could not be kept out of the cycle behind a private shortcut.

Typing in the wrong layout is fixed with one action:

- select the text (mouse or `Ctrl+A`) and press `Ctrl+Alt+U`. The tool sends
  Ctrl+C to the focused app, reads the copied selection, converts it and sends
  Ctrl+V, so the selection is replaced in place. It does not depend on the
  PRIMARY selection, which is why keyboard selections work too.
- the synthetic keys go through `dotool`/uinput (KWin does not implement the
  Wayland virtual-keyboard protocol), so the module loads `uinput` and grants
  the active session access through udev. A `dotoold` user service keeps the
  virtual input device alive so a hotkey does not pay the device setup cost;
  without it the script falls back to a slower one-shot `dotool`.
- apps match Ctrl+C/Ctrl+V by keysym, so the tool switches to the German layout
  through KWin's `org.kde.KeyboardLayouts` D-Bus interface for those keys and
  restores the original layout afterwards.
- do not use the hotkey in a terminal: Ctrl+C is SIGINT there.
- if nothing is selected or the app does not copy on Ctrl+C, the notification
  says `Keine neue Auswahl kopiert` and nothing is pasted. Kate's "Smart Copy
  Cut" option is turned off in `users/lena/plasma.nix`, otherwise Ctrl+C with no
  selection would copy the whole current line and the tool would paste it.
- the **Layout-Fix** menu entry converts the clipboard only; press Ctrl+C first,
  then paste the result with Ctrl+V.
- a notification shows the direction and the first characters. A 1.2-second
  debounce stops a held shortcut from converting and pasting repeatedly. The
  steps are logged to `$XDG_RUNTIME_DIR/layout-fix.log` for troubleshooting.

Direction is detected from the text: Cyrillic becomes German, Latin becomes
Russian.

| Wrong | Fixed | Direction |
| --- | --- | --- |
| `ысржт` | `schön` | RU → DE |
| `руддщ` | `hello` | RU → DE |
| `ghbdtn` | `привет` | DE → RU |
| `schön` | `ысржт` | DE → RU |

The mapping follows physical keys, so a German `z` becomes Russian `н` and a
German `y` becomes `я`; punctuation follows the key too (German `?` becomes
Russian `_`). Only the standard `de` and `ru` (winkeys) layouts are mapped; a
variant would need a regenerated table.

The shortcut is declared in [`users/lena/plasma.nix`](../users/lena/plasma.nix)
and needs one logout/login after a change, because kglobalaccel reads it at
startup. lena can rebind it in System Settings -> Shortcuts.

## Apps, mail and calendar

lena's profile ships Parley (vocabulary trainer), Drawy (infinite whiteboard) and
Thunderbird (mail, calendar and contacts). Drawy is not in nixpkgs, so it lives
in `modules/apps/` and reaches the hosts through the flake overlay.

Thunderbird is the PIM. Accounts are added in the GUI because the credentials do
not belong in the repo:

- Google: Account Settings -> Add Mail Account -> enter the address; Thunderbird
  opens the Google OAuth page and asks for the mail, calendar and contacts
  scopes. The Google calendar then appears in the Calendar tab.
- Yahoo: the same flow; current Thunderbird supports Yahoo OAuth for mail,
  calendar and address book.
- mail.ru: choose IMAP/SMTP and use an app password created in the mail.ru
  security settings. Mail works; calendar support is not assumed.

Tokens and passwords live in `~/.thunderbird`, which is live state and not in
the repo. When an account is removed, revoke its token or app password at the
provider as well.

PDFs open in Zen by default, because its pdf.js viewer can fill form fields that
Okular cannot (Okular is still installed for plain reading). Zen's own desktop
entry does not claim `application/pdf`, so `users/lena/default-apps.nix` installs
a hidden `zen-pdf.desktop` wrapper and makes it the PDF handler.

KDE PIM (Akonadi, kdepim-runtime, kdepim-addons, Merkuro) is off:
`my.kdePim.enable = false` on this host. The Plasma Digital Clock therefore has
no PIM Events plugin (that plugin came from kdepim-addons); it shows date and
time only, and the calendar lives in Thunderbird. The old Akonadi Google
resource and its KWallet entries can be removed or left; nothing in the repo
uses them anymore.

The wallpaper is Plasma's built-in slideshow plugin. Nix sets the plugin and a
three-day interval; pick the images once in Desktop Settings -> Wallpaper ->
Slideshow. The image list lives in the Plasma applet config, not in this repo, so
it survives rebuilds. Plasma's UI only offers up to 24 hours in its interval
field; do not change it there, or run `nh os switch` afterwards to restore the
three-day value.

## Spickzettel

`users/lena/cheatsheet.nix` generates a German keybinding sheet at
`~/.local/share/spickzettel/spickzettel.pdf` and binds it to `Meta+H` through
plasma-manager. WeasyPrint turns the HTML built from the Nix lists into an A4
PDF at build time; Okular opens it in its own window (`--unique`, so repeating
Meta+H reuses it). The PDF is dark for on-screen reading, so printing it uses a
lot of toner; ask for a light variant if it needs to go on paper. `Strg+P`
prints from Okular. Edit the lists in that file, not the installed PDF. Plasma
applies the hotkey on the next login, not during the rebuild. `Meta+F1` was not
used because lena's captured KWin config already has it on "Switch to Desktop 1".
The sheet calls the Windows key "Super"; KDE's own shortcut syntax only knows it
as `Meta`.

## Updates

Only desk touches `flake.lock`:

```sh
cd /home/descryx/nix-config
nix flake update nixpkgs-stable home-manager-stable
nix flake check
./scripts/check-systems.sh
# test the stable VM, then commit and push
```

On Vivobook:

```sh
cd /home/descryx/nix-config
git pull
nh os switch
```

Never run `nix flake update` or edit `flake.lock` on Vivobook or t480. To avoid a
long laptop build, build the toplevel on desk and `nix copy --to
ssh-ng://descryx@vivobook <path>` first. Roll back from the systemd-boot menu or
with `nh os rollback`.

## Caveats

- MT7902 Wi-Fi and Bluetooth share one antenna; 2.4 GHz Wi-Fi is unstable with
  Bluetooth on. Use a 5 GHz SSID for the laptop. The TS5050 is 2.4 GHz only, so
  Wi-Fi printing depends on the 2.4 GHz side of the router: both bands must be
  one LAN with client isolation off. The USB queue still works without any
  Wi-Fi.
- The look is the Fluent Round Dark global theme from the GPL upstream repo.
  Its look-and-feel defaults are patched to use the Win11 color scheme and
  icons, Breeze Plasma style, Bibata cursors and the Kuro OLED splash. The
  Windows wallpaper, Kvantum widget style and Win10 cursor are not used; the
  wallpaper is the Plasma slideshow.
- The installer ISO has no MT7902 driver; the installed system does.
- No snapshots: keep an external backup for documents. The system generations
  are for rollback, not for data. The disk is deliberately not LUKS-encrypted,
  like the other hosts; the laptop is the one that leaves the house, so the
  backup is what protects the data.
