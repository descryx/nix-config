# t480 runbook (evang)

Maintenance notes for evang's profile on the ThinkPad T480. Architecture is in
[ARCHITECTURE.md](ARCHITECTURE.md); everyday commands are in
[COMMANDS.md](COMMANDS.md).

## Machine and accounts

- NixOS unstable, same `nixpkgs` and `home-manager` inputs as desk. t480 was
  on 26.11 stable because unstable libinput 1.33.0's touchpad tap assertion
  crashed KWin; it is back on unstable for now, so that crash may return until
  a per-user (evang stable) split is set up.
- `sshd` is enabled key-only (`AllowGroups wheel`, no passwords, no root login)
  for `descryx` from desk. evang has no authorized key and is not in `wheel`;
  only descryx remains eligible.
- KDE Plasma 6 (`my.kde.enable = true`) is enabled for evang. descryx stays
  visible at SDDM and keeps Umbriel as a selectable session.
- SDDM preselects `evang` (`my.sddm.preselectUser`) and `Plasma (Wayland)`
  (`my.sddm.preselectSession`); descryx is not hidden.
- `evang`: normal user, bash shell, `networkmanager` group only; not in
  `wheel`, so no `sudo`.
- Her home-manager environment is temporarily disabled on t480 (the
  `homeUsers.evang` entry in `flake.nix` is commented out) so t480 rebuilds
  only build descryx's environment. Her account, password, `/home/evang` files
  and the Plasma session stay; re-add the entry to build her environment again.
- No password is stored in the repo. Set her password locally with
  `sudo passwd evang`.

## Profile

`users/evang/home.nix` is a curated profile, not descryx's import-everything
root. It imports nvim (store copy of the owner's config), zen, learnharness,
Easy Effects and Plasma. Packages include Ghostty, LibreOffice Qt, OpenCode
CLI and desktop, Google Chrome (also used for the Nextcloud web app), Telegram,
LocalSend, Prism Launcher, ripgrep, fd and wl-clipboard. Captured Plasma
settings go in `users/evang/plasma-desktop.nix`: shortcuts,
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
- Keyboard: `users/evang/plasma.nix` declares `de` first and `us` second, so
  Plasma starts in German with US available (existing `Meta+Alt+K` next and
  `Meta+Alt+L` last-used shortcuts). `hosts/t480/default.nix` sets the system
  X11 layout to `de,us` with `grp:alt_shift_toggle`, so SDDM starts in German
  with US available too. The TTY console stays US for recovery. Log out and
  back in after switching for `kxkbrc`/XKB changes to apply.
- OpenCode is configured in `users/evang/opencode.nix` (imported from
  `users/evang/home.nix`) with `users/evang/office-helper.py`. It pins
  `opencode-go/deepseek-v4.1-flash`: `policies` deny every other provider and
  the other `opencode-go` catalog models are disabled. Built-in coding agents,
  MCP servers, plugins, skills, formatters/LSP and sharing are off/disabled.
  File tools are confined to `/home/evang/Opencode-Documents`
  (`external_directory` denied) and the only allowed shell commands are
  `opencode-office` and `opencode-look`. `opencode-desktop` provides the app; the CLI is also
  installed. The global `~/.config/opencode/AGENTS.md` is generated from
  `programs.opencode.context` and only holds the non-personal workspace guard:
  if the active project/working directory is not
  `/home/evang/Opencode-Documents`, the agent must use no tools and tell evang
  in German to call descryx. The desktop app's selected project is app-managed
  state, so open the workspace once as evang on t480; if the app is ever in
  another project, that global guard refuses work.
- `opencode-look` is a consent-gated, look-only screenshot helper built in
  `users/evang/opencode.nix` from `users/evang/look-helper.py`,
  `users/evang/look-confirm.cpp`, Spectacle and `kdotool`. Commands: no
  arguments for whole screen, `list` for open windows,
  `window <app or title>` to match one window, or `window-id <id>` for an exact
  window. It shows a German Ja/Nein dialog with **Nein** as the default (title
  and question match the live `AGENTS.md`/`anleitung.md`), removes any previous
  screenshot before asking, activates and restores windows itself, and writes
  only `.tools/look/screen.png` (mode 600, directory 700). The model
  `opencode-go/deepseek-v4.1-flash` accepts image input, so the agent reads that
  PNG with `read`. Screenshots are local-only and `.tools/**` is excluded from
  the Nextcloud upload. The agent has `websearch`/`webfetch` only, not an
  interactive browser. `fuer_den_bruder.md` is one notes file with
  `Problems / uncertain` and `Change requests` sections; the helper should be
  Evang's direct guide and not require her to read `anleitung.md`.
- Live files in `/home/evang/Opencode-Documents` are not in git: `AGENTS.md`
  (personal helper prompt in English, requiring German replies), `anleitung.md`
  (German guide), `fuer_den_bruder.md` (notes for descryx) and the folders
  `eingang`, `fertig`, `recherche`, `archiv`, `aussortiert`, `.tools`.
  Home-manager only creates the empty folders, so the live files survive
  rebuilds. Permissions deny editing `eingang/**`, `AGENTS.md`,
  `.opencode/**` and `.tools/**`; `opencode-office` also refuses output paths
  in `eingang/`, so originals stay read-only in practice, not only by prompt.
  The helper is Evang's guide directly; `anleitung.md` is optional reference.
- OpenCode credentials are per-user and stay outside the repo. Connect
  OpenCode Go once as evang in the app. `opencode-office convert <input>
  <format> [output] [--force]` converts HTML/CSV/Office files inside the
  workspace with an isolated LibreOffice profile under `.tools/`, validates
  paths and refuses symlinks escaping the workspace, files open in
  LibreOffice, and output paths inside eingang/.
- Nextcloud: `users/evang/nextcloud.nix` mirrors lena's setup, with a Chrome
  app window (`Nextcloud` in the app launcher and on the Desktop) whose URL is
  read from evang's own `~/.config/rclone/rclone.conf` remote `storage-share`.
  No account URL, username or password is in the repo; create the rclone
  config as evang (mode 600). `my.nextcloudUpload` uploads `Pictures`,
  `Opencode-Documents`, `Documents`, `Projects` and `Downloads` one-way to
  `storage-share:Computer/<folder>` (`rclone copy --update`, no download and
  no remote delete; timer every 15 minutes after a 5 minute startup delay).
  `.tools/**` is excluded, so OpenCode screenshots and helper temp files never
  upload. `/home/evang/Projects` is created by home-manager activation; the
  other folders come from XDG user dirs and the OpenCode workspace activation.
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

1. Run `nix fmt`, `nix flake check`, `./scripts/check-systems.sh`,
   `./scripts/check-docs-paths.sh`; switch on t480.
2. Log evang out or reboot so any old supplementary groups are gone, then
   confirm `id evang` has no `wheel` and `sudo` is refused.
3. Set her real password locally with `sudo passwd evang`.
4. Confirm `descryx` is still visible and can select Umbriel if maintenance
   is needed. t480 runs key-only sshd for descryx; if networking or sshd is
   unavailable, recovery is through a TTY.
5. Log in as evang, open OpenCode Desktop and select
   `/home/evang/Opencode-Documents` as the project once, then reopen the app to
   confirm it remembers it. Connect OpenCode Go once (`/connect`) and confirm
   only `opencode-go/deepseek-v4.1-flash` is selectable, a different project
   triggers the German call-your-brother refusal, and `opencode-office`
   converts a test HTML/CSV file inside the workspace. The personal
   `AGENTS.md`, `anleitung.md` and `fuer_den_bruder.md` are live files on t480,
   not in git.
6. As evang, create the Nextcloud rclone config (`storage-share`, mode 600),
   then start `nextcloud-upload.service` manually once and confirm the five
   folders appear under `Computer/` in her Nextcloud files. Confirm German is
   the default layout in Plasma and at SDDM, with US still switchable.
