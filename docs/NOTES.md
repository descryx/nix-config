# Notes

Tutors and working notes. Day-to-day commands are in [COMMANDS.md](COMMANDS.md).

## Filesystem labels (live hosts)

Filesystems are identified by label, not UUID, so no disk IDs live in the repo:
btrfs root `nixos`, ESP `boot`, plus data disks (`games`, `very-hard-drive`,
`ssd512`, `ssd240`). Check with `lsblk -o NAME,SIZE,FSTYPE,LABEL,UUID`.

```sh
sudo btrfs filesystem label /                          nixos   # root btrfs
sudo fatlabel /dev/disk/by-uuid/<ESP-UUID>             boot    # EFI; unmount /boot first
sudo btrfs filesystem label /dev/disk/by-uuid/<UUID>   ssd512  # data disk; unmount first
```

A mount's `device` change takes effect at boot: `nh os boot` then reboot, not
`nh os switch` (it remounts `/home` live and fails).

## New machine: SSH and git identity

```sh
ssh-keygen -t ed25519 -C "85964170+descryx@users.noreply.github.com"
eval "$(ssh-agent -s)" && ssh-add ~/.ssh/id_ed25519
cat ~/.ssh/id_ed25519.pub           # add to GitHub -> Settings -> SSH and GPG keys
ssh -T git@github.com
git config --global user.name "descryx"
git config --global user.email "85964170+descryx@users.noreply.github.com"
```

Before pushing, check no real email is in history: `git log --all --format='%ae'
| sort -u | grep -vE 'users\.noreply\.github\.com|noreply@github\.com'`. Anything
but the noreply address means do not push.

## t480 (evang)

- NixOS unstable again for now (a per-user stable split is undecided). It had
  been on 26.11 stable because unstable's libinput 1.33.0 hit a touchpad tap
  assertion (`tp_tap_handle_state`) that aborted KWin; stable had libinput
  1.31.3. That crash may return. The runbook is [EVANG.md](EVANG.md).

## Vivobook (lena)

- NixOS 26.11 stable with `linuxPackages_latest` (7.3). The 26.11 default kernel
  is 6.18 LTS, which has no MediaTek MT7902 driver; `hardware.enableRedistributableFirmware`
  provides the Wi-Fi/Bluetooth/GPU firmware.
- MT7902 is a single-antenna combo: 2.4 GHz Wi-Fi is unstable with Bluetooth on.
  Use a 5 GHz SSID. The 26.05 installer ISO is 6.18 and has no Wi-Fi; install over
  Ethernet, phone USB tethering or a USB dongle. The installed host gets 7.3.
- Filesystem labels are `nixos` and `boot`; there is no disko. The full install
  runbook is [FAMILY.md](FAMILY.md).
- SDDM: `descryx` is hidden from the greeter, lena is the only visible user;
  Plasma is the only session. Generations are limited to 5.
- Printer: Canon PIXMA TS5050 over 2.4 GHz Wi-Fi and USB; AirPrint printing,
  eSCL scanning through sane-airscan, gutenprint for the USB queue.

## Graphics programming tools

Installed for GLSL in nvim: `glsl_analyzer` (LSP) and the `glsl` tree-sitter
parser (nvim-treesitter compiles it on first start). Things to add when needed,
either in the dev bundle or a project flake:

- `glslang` (`glslangValidator`) / `shaderc` (`glslc`): validate and compile
  shaders; nvim-lint already ships a `glslc` linter definition.
- `renderdoc` (frame debugger), `apitrace` (OpenGL call tracer), `mesa-demos`
  (`glxinfo`, `eglinfo`, `glxgears`).
- Vulkan: `spirv-tools`, `spirv-cross`, `vulkan-validation-layers`
  (`vulkan-tools` is already on desk via the gaming module).
- `glslviewer`: live fragment-shader preview.
- `glm` (C++ math headers) goes in the project flake; `glad` is not in nixpkgs.

## Want to try

- Obsidian: declare basic settings (theme, vim mode, readable line length).
- Sops: decide later; no YubiKey owned yet. Goal is no password to manage.
- Nvim: try [nixCats-nvim](https://github.com/BirdeeHub/nixCats-nvim) against just
  keeping packages in systemPackages with a vanilla Lua config symlinked.
