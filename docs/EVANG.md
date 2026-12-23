# t480 runbook (evang)

Maintenance notes for evang's profile on the ThinkPad T480. Architecture is in
[ARCHITECTURE.md](ARCHITECTURE.md); everyday commands are in
[COMMANDS.md](COMMANDS.md).

## Machine and accounts

- NixOS 26.11 stable, same `nixpkgs-stable` and `home-manager-stable` inputs as
  the Vivobook. t480 moved off unstable because libinput 1.33.0's touchpad tap
  assertion crashed KWin; stable has libinput 1.31.3.
- `sshd` is enabled key-only (`AllowGroups wheel`, no passwords, no root login)
  for `descryx` from desk. evang has no authorized key; remove her temporary
  `wheel` at handover so only descryx remains eligible.
- KDE Plasma 6 (`my.kde.enable = true`) is enabled for evang. descryx stays
  visible at SDDM and keeps Umbriel as a selectable session.
- SDDM preselects `evang` (`my.sddm.preselectUser`) and `Plasma (Wayland)`
  (`my.sddm.preselectSession`); descryx is not hidden.
- `evang`: normal user, bash shell, `networkmanager` group, and temporary
  `wheel` for configuring/ricing. At handover remove `wheel`, switch, and
  log out or reboot before checking `id evang` and `sudo`.
- No password is stored in the repo. Set a temporary one locally with
  `sudo passwd evang` after the switch and replace it at handover.

## Profile

`users/evang/home.nix` is a curated profile, not descryx's import-everything
root. It imports nvim (store copy of the owner's config), zen, learnharness,
Easy Effects and Plasma. Packages include Ghostty, LibreOffice Qt, OpenCode
CLI and desktop, Telegram, LocalSend, Prism Launcher, ripgrep, fd and
wl-clipboard. Captured Plasma settings go in `users/evang/plasma-desktop.nix`: shortcuts,
theme and accent keys, fonts, cursor/TrackPoint input, Ghostty as default
terminal, window decoration, splash, KFileDialog and OSD preferences. The
NothingPlasmaDark/Eleven-Dark theme assets and the active global
LookAndFeelPackage selection under `~/.local/share`/`~/.config`, the panel
layout/desktop widgets, wallpaper and display/kscreen scale deliberately stay
live; they survive rebuilds while `/home/evang` persists but need re-applying
after a reinstall.

- Ghostty uses its shipped default config; `modules/apps/ghostty` is not
  imported. KDE's default terminal is Ghostty via `users/evang/plasma-desktop.nix`,
  and `bibata-cursors` provides the selected cursor theme.
- OpenCode has no configuration yet; Rails setup comes later as a separate
  step.
- Easy Effects uses `my.easyeffects.manageConfig = false`, so its config is
  app-managed under `~/.config/easyeffects` and never linked to the owner's
  repo config.
- Sober (`org.vinegarhq.Sober`) comes from the shared Flatpak module.
  `com.actualbudget.actual` was removed from that module. After switching, run
  `sudo systemctl start flatpak-managed-install` (or reboot), confirm
  `flatpak list --system` no longer lists Actual Budget, then delete
  `~/.var/app/com.actualbudget.actual` on any account that still has it.

## Ricing KDE

Log in as evang on t480, select Plasma, and change settings in the GUI. To
capture them, run from the repo root as descryx (not inside evang's session):

```sh
KDE_EXPORT_USER=evang ./scripts/kde-export.sh save
# change ONE thing in evang's Plasma session
KDE_EXPORT_USER=evang ./scripts/kde-export.sh diff | cat
```

Merge the useful `+` lines into `users/evang/plasma-desktop.nix` (already
imported from `users/evang/home.nix`), run the checks, and switch. Plasma-manager
keeps undeclared settings across switches; the export is what makes them
reproducible.

## Handover checklist

1. Remove `"wheel"` from `extraGroups` in `users/evang/system.nix`.
2. Run `nix fmt`, `nix flake check`, `./scripts/check-systems.sh`,
   `./scripts/check-docs-paths.sh`; switch on t480.
3. Log evang out or reboot so the old supplementary groups are gone, then
   confirm `id evang` has no `wheel` and `sudo` is refused.
4. Set her real password locally with `sudo passwd evang`.
5. Confirm `descryx` is still visible and can select Umbriel if maintenance
   is needed. t480 runs key-only sshd for descryx; if networking or sshd is
   unavailable, recovery is through a TTY.
