# Common commands

Quick reference for this repo. Working notes are in [NOTES.md](NOTES.md);
architecture in [ARCHITECTURE.md](ARCHITECTURE.md).

`programs.nh` sets `NH_FLAKE=/home/descryx/nix-config`, so `nh` works from any
directory; it picks the config from the running hostname.

> **Laptop rule:** never run `nix flake update` (or change `flake.lock`) on `t480`
> or `vivobook`. Update on `desk`, then push and pull.

## Rebuild / switch

`nixos-rebuild` is replaced by `nh`:

| Command | Effect |
|---|---|
| `nh os switch` | build + activate now, and make it the boot default |
| `nh os boot` | build + make it the boot default (no live activation) |
| `nh os test` | build + activate now, not persisted to boot |
| `nh os build` | build only (no activation) |
| `nh os rollback` | roll back to the previous generation |
| `nh os info` | list system generations |

Run `nh` as your own user, never with `sudo`: it escalates with sudo itself and
refuses to run as root ("Don't run nh os as root"). This applies to `nh os boot`,
`nh os test` and `nh os rollback` too.

For filesystem/mount changes (`fileSystems` devices), use `nh os boot` then
reboot, not `nh os switch`: it tries to remount `/home` and `/` live and fails
with `failed to restart home.mount`.

Build parallelism is capped per host (`max-jobs` in `hosts/<host>/default.nix`,
`cores` in `modules/core/nix-settings.nix`) so a build cannot exhaust RAM. Build
without activating:

```sh
nix build .#nixosConfigurations.desk.config.system.build.toplevel
nix build .#nixosConfigurations.t480.config.system.build.toplevel
nix build .#nixosConfigurations.vivobook.config.system.build.toplevel
```

## Local image generation (desk)

ComfyUI runs on demand with Z-Image Turbo; nothing starts at boot.

```sh
comfy-models    # first run / after a model pin change: verify + download ~16.6 GB
comfy           # start ComfyUI with data in ~/ComfyUI and open the browser
comfy --gpu-only  # keep both models and text encoder in GPU VRAM
```

- `comfy-models` downloads the pinned Z-Image Turbo INT8 model, Qwen text
  encoder, VAE, FLUX.2 Klein 4B FP8 model and FLUX.2 VAE into `~/ComfyUI/models`
  outside the Nix store, then verifies each SHA-256. Re-running is safe;
  interrupted downloads resume.
- In ComfyUI choose the `Z-Image-Turbo Int8: Text to Image` template for
  text-to-image.
- For image editing (multi-reference / putting a person into another scene),
  choose a FLUX.2 Klein 4B image edit template and select
  `qwen_3_4b_fp8_mixed.safetensors` in its CLIPLoader node (the template asks
  for `qwen_3_4b.safetensors`, which is the same encoder).
- Model files are user data: `nix-collect-garbage` never removes them. To update,
  change `modelRevision` and the three hashes in
  `modules/optional/comfyui/system.nix`, add the file, and run `comfy-models`.
- ComfyUI can keep models in VRAM; stop it with Ctrl+C before Ollama or games.

## Stable host (Vivobook)

Vivobook is on 26.11 stable and uses `linuxPackages_latest` for the MT7902
Wi-Fi. Build it on desk before touching the laptop:

```sh
nix build .#nixosConfigurations.vivobook.config.system.build.toplevel
```

### Testing the config in a VM

The VM is the quickest way to see a desktop change without touching the laptop.
It builds the same config and auto-logs in as lena (VM-only setting):

```sh
cd /tmp/opencode
run="$(nix build --no-link --print-out-paths .#nixosConfigurations.vivobook.config.system.build.vm)/bin/run-vivobook-vm"
"$run"
```

- Run it from a scratch directory: QEMU writes `vivobook.qcow2` (20 GiB sparse)
  into the current directory. Delete it for a clean boot, or set `NIX_DISK_IMAGE`
  to another path.
- 4 GiB RAM, 4 cores, 20 GiB disk (`virtualisation.vmVariant` in
  `hosts/vivobook/default.nix`).
- Tests: Plasma start, SDDM and theme assets, Dolphin, Ghostty, the apps, the
  clock and calendar plugin UI, and evaluation/activation errors.
- Does not test: Wi-Fi and Bluetooth (MT7902), GPU, audio, suspend, the printer
  and scanner (no LAN multicast or USB passthrough in the VM), and Google OAuth
  (needs a real browser session). Those run on the laptop.

### Remote access

The Vivobook and t480 run sshd; desk does not, so the direction is always
desk -> laptop. It is key-only (`AllowGroups wheel`, no passwords), so only
`descryx` can connect; lena and evang have no authorized key, by design.
evang is not in `wheel`, so only `descryx` is eligible on both laptops.

Find the address on the laptop (`ip -4 -br addr show scope global`). The
Vivobook runs Avahi for the printer's mDNS discovery, but desk and t480 do not,
so `<host>.local` does not resolve from desk; use the IP for both laptops:

```sh
ssh descryx@<ip>                          # interactive; accept the host key once
ssh -o BatchMode=yes descryx@<ip> true     # connectivity check, no prompt
```

A command-only session gets no TTY, so `ssh host 'sudo ...'` fails with
"a password is required". Add `-t`:

```sh
ssh -t descryx@<ip> 'nh os switch'
```

Everyday scenarios:

- **Update the laptop**: edit and commit on desk, push, then
  `ssh -t descryx@<ip>`, `cd ~/nix-config`, `git pull`, `nh os switch`.
  Log lena out first; KDE reads her rc files at login.
- **Build on desk, install on the laptop** for long builds:
  `nix copy --to ssh-ng://descryx@<ip> "$(nix build --no-link --print-out-paths
  .#nixosConfigurations.vivobook.config.system.build.toplevel)"`, then run
  `nh os switch` on the laptop. It still evaluates, but everything is already in
  the store.
- **Files for lena**: `scp` them to `/tmp`, then
  `ssh -t descryx@<ip> 'sudo mv /tmp/x /home/lena/... && sudo chown -R
  lena:users /home/lena/...'`. `/home/lena` is 0700, so descryx cannot write
  there directly. rsync is not installed on the laptop.
- **Run something as lena**: `ssh -t descryx@<ip> 'sudo -u lena -i <command>'`,
  for example the opencode session import.
- **Her clipboard**: `wl-copy` has to run inside her session with her
  `XDG_RUNTIME_DIR` and `WAYLAND_DISPLAY`; the exact command is in
  [FAMILY.md](FAMILY.md).
- **Notify her desktop**: `ssh -t descryx@<ip> '~/nix-config/scripts/notify-lena.sh "Kaffeepause" "Zeit für eine Pause."'`.
  The script enters her session bus as her (sudo) and calls the notification
  service with busctl. She must be logged in; Do Not Disturb suppresses the
  popup but keeps the entry in the tray history.
- **Logs**: `ssh descryx@<ip> 'systemctl --failed; journalctl -b -p warning | tail'`.
- **If remote access is down**: Ctrl+Alt+F3 on the laptop gives a text console
  for descryx; her Plasma session stays on its own VT.
- **From outside the LAN**: not configured. There is no VPN and no port
  forwarding, and port 22 should not be exposed.

Terminal type: ssh from Ghostty sends `TERM=xterm-ghostty`. The laptop installs
`ghostty.terminfo`, so that entry exists and zsh can redraw the line, clear/less
work, and Delete/arrows are bound. On a host without it the symptoms are odd:
Backspace deletes in the shell's buffer but the display does not change, so it
looks dead; `clear` says `unknown terminal type`; `bindkey '^[[3~'` is undefined.
`export TERM=xterm-256color` fixes the session immediately.

Kitty protocol leak: if keys turn into text like `...u` or `04;6u` instead of
acting, a TUI (opencode, nvim) left the terminal in the Kitty keyboard protocol,
which zsh does not understand (bash does). Reset with `printf '\033[<100u'` or
open a fresh Ghostty window; the protocol is per surface and a clean one starts
in legacy mode.

The key is the one committed in `hosts/vivobook/default.nix`; a second desk or
recovery key is added there, never by appending to the laptop's
`authorized_keys` (NixOS rewrites that file on activation).

## Nextcloud

Use Nextcloud in the browser/app on the desktop. There is no FUSE mount:
rclone's WebDAV mount was slower and less reliable than the web UI.

`nextcloud-client` is no longer pulled in by `my.storage`. Do not use the Linux
desktop client's virtual-files folder for the account root: OpenVFS hydration
changes file mtimes and re-uploads unchanged files
([nextcloud/desktop#11392](https://github.com/nextcloud/desktop/issues/11392)),
which reorders the phone's Photos timeline.

### Lena's Vivobook

lena gets a Chrome app window ("Nextcloud" on her Desktop and in the app
launcher) plus a one-way upload of `Documents`:

- `users/lena/nextcloud.nix` defines the `nextcloud-app` wrapper and the
  desktop entry. It runs `google-chrome --app=<instance URL>`, opening
  Nextcloud without tabs or an address bar; the URL is read from her rclone
  config, so no instance or account details live in the repo.
- Create a separate app password in her account, then run `rclone config` as
  lena with the URL `https://<instance>.your-storageshare.de/remote.php/dav/files/<HER-USER>/`
  and remote name `storage-share`. This writes
  `/home/lena/.config/rclone/rclone.conf` (mode 600). Both the app launcher
  and the upload timer read it. Do not commit it.
- Test with `rclone lsd storage-share:` and `rclone about storage-share:`; the
  latter shows the 350 GB quota.
- `users/lena/nextcloud.nix` enables `my.nextcloudUpload` for `Documents`. It
  runs `rclone copy --update`, so it uploads new or newer files only. It never
  downloads content and never deletes remote files. A local delete leaves the
  cloud copy; a rename leaves the old remote copy too.
- The timer and a manual run:

```sh
systemctl --user list-timers nextcloud-upload.timer
systemctl --user start nextcloud-upload.service
journalctl --user -u nextcloud-upload.service -b
```

Dolphin thumbnails come from the KDE thumbnailers listed in
`users/lena/nextcloud.nix`; there is no Xfconf/Thunar setting to manage anymore.

### Evang's t480

`users/evang/nextcloud.nix` uses the same `nextcloud-app` wrapper and desktop
file pattern for evang's own account:

- As evang, create an app password and run `rclone config` with the URL
  `https://<instance>.your-storageshare.de/remote.php/dav/files/<HER-USER>/`
  and remote name `storage-share`; this writes
  `/home/evang/.config/rclone/rclone.conf` (mode 600). Do not commit it.
- Test with `rclone lsd storage-share:` and `rclone about storage-share:`.
- `modules/services/nextcloud-upload/home.nix` uploads `Pictures`,
  `Opencode-Documents`, `Documents`, `Projects` and `Downloads` one-way to
  `storage-share:Computer/<folder>` (`rclone copy --update`; never downloads or
  deletes remote files). `.tools/**` is excluded (screenshots and helper
  temp files stay local). `/home/evang/Projects` is created by home activation.
- Manual run: `systemctl --user start nextcloud-upload.service`; check with
  `systemctl --user list-timers nextcloud-upload.timer` and
  `journalctl --user -u nextcloud-upload.service -b`.

## Umbriel config

`modules/desktop/umbriel/config/umbriel/` is live-symlinked to
`~/.config/umbriel`, so edits apply without a rebuild. Check a file before
relying on it:

```sh
umbriel config validate
umbriel layers    # layer namespaces for the blur rules
umbriel windows   # app ids for the window rules
```

The niri module stays installed. The two sessions share Noctalia's config and
state; `niri-zoomd` is gated on `NIRI_SOCKET`, so it only runs under niri.

### Desktop mode (mouse)

`umbriel-mode` flips the running session between this keyboard setup and a
mouse-friendly one: stacking layout, title bars and both Noctalia bars (the
`default` bar stays and the `Mouse` bar appears).
It is bound to `Mod+Shift+M`, and the same thing works from a shell:

```sh
umbriel-mode            # toggle
umbriel-mode mouse      # stacking + taskbar
umbriel-mode keys       # back to this config
umbriel-mode status     # what is actually applied
```

The compositor side is runtime state, not a file edit: `umbriel config set`
overrides `layout.mode` and `input.focus.follows_mouse` in memory. They survive
config reloads and disappear when Umbriel exits, so `config/umbriel/` always
keeps the scrolling setup as its default. Title bars are not toggled separately:
`window-rules.toml` gives stacking workspaces `title_bar = "on"`, and kitty and
Ghostty get `forced` because they run frameless (`hide_window_decorations` and
`window-decoration = none`). An app that still shows no bar in mouse mode needs
to join that rule.

Umbriel draws the title bar above the window's content origin. The conversion
to floating on a layout switch positions the content without that offset, so a
window that was full height, or remembered at the top, came back with its bar
behind the Noctalia bar. `umbriel-mode` repairs those windows on every switch
by moving them through the placement path that keeps the bar reachable, and
re-remembers the corrected position. Drag, drop zones, maximize and new windows
were never affected.

The bar side is Noctalia's `Mouse` bar, a full-width bottom strip with the
`taskbar` widget, clock, tray and system widgets, shown in addition to the
`default` bar. The mode owns each bar's `enabled` flag through
`noctalia msg config-set bar.<name>.enabled`, not `bar-hide`: hiding only
changes the running instances, so it races bar creation at login and is lost
whenever a bar is recreated. `enabled` is persistent config state, a disabled
bar is never instantiated, and its widgets do not run. Mouse mode enables both
bars; keyboard mode leaves `default` enabled and disables `Mouse`.

`umbriel-mode sync-bars` reads the live `layout.mode` and applies the matching
bars, falling back to the keyboard bar when there is no Umbriel socket (niri or
a TTY). Noctalia's `[hooks] started` calls it first, so a mid-session Noctalia
restart follows the mode that is actually running. The dock is not part of the
mode. Run `umbriel-mode keys` before `scripts/noctalia-export.sh` so the
baseline stays keyboard-first (`default` on, `Mouse` off); `sync-bars` fixes the
running bars at login either way.


### Community shaders

Only the selected community animations are vendored in
`modules/desktop/umbriel/config/umbriel/shaders/community/`; `shaders.toml`
includes the four preset files. The current selection is:

| Preset | Slot |
| --- | --- |
| `panel-glide` | `animation.layers` |
| `arcane.smuggled-signal` | `animation.scratchpad` |
| `tv-glitch` | `animation.windows_in` and `animation.windows_out` |
| `workspace-wipe` | `animation.workspaces` (with `style = "reveal"`) |

`umbriel effects` lists the available presets. To change the selection, use the
Noctalia **Umbriel Shaders** plugin, then transfer the generated
`noctalia-shaders.toml` selectors into `animation.toml` and trim the vendored
directories. The plugin's generated file is deliberately not included: it
downloads its own copies and would duplicate these presets.

For a quick temporary override:

```sh
umbriel config set animation.windows_in.effect "'tv-glitch'"
umbriel config unset animation.windows_in.effect
```

`umbriel config validate` checks includes and preset names but does not compile
GLSL; inspect the compositor log and the screen for shader errors.

Audio-reactive presets such as `spectrum`, `music-radiance`, `music-smoke` and
`speaker-ripple` need Noctalia's Umbriel audio provider. Enable it in Noctalia's
settings and re-run `scripts/noctalia-export.sh` if you want it in the tracked
baseline.

## Checks

Checks are a commit/finish gate, not a per-edit ritual: iterate first, then run
the set that covers the change. Docs-only edits need
`./scripts/check-docs-paths.sh`; Nix/module/host edits need `nix fmt` and
`./scripts/check-systems.sh`; add `nix flake check` for new, removed or renamed
modules, flake inputs or `flake.lock` changes. The pre-commit hooks already run
nixfmt, deadnix, statix, check-docs-paths, secrets and TOML checks on commit.

`nix flake check` evaluates all hosts and builds the pre-commit check, but does
not instantiate the systems. For derivation-time errors (e.g. a moved path):

```sh
./scripts/check-systems.sh   # all hosts, one nix eval each
```

`nix fmt` formats Nix files (treefmt: nixfmt + deadnix). `.envrc` loads the dev
shell via direnv and its `shellHook` installs the git hooks (nixfmt, deadnix,
statix, check-toml, detect-private-keys, noctalia-scrub, ripsecrets,
check-docs-paths). Run them by hand with `nix develop -c pre-commit run
--all-files`. After changing `git-hooks.nix`, run `direnv reload` (or re-enter
`nix develop`) before committing so the generated `.pre-commit-config.yaml`
symlink points at the new hook configuration instead of the stale store path.

Docs are checked the same way - it fails when a doc names a repo path that no
longer exists:

```sh
./scripts/check-docs-paths.sh   # README.md, AGENTS.md, docs/*.md
```

## KDE profiles (lena and evang)

lena exists only on the Vivobook; evang exists only on t480, where Plasma is
enabled for her while descryx keeps Umbriel. Desk does not run Plasma. Validate
lena's profile with `nix build
.#nixosConfigurations.vivobook.config.system.build.vm` and the VM (it autologs in
as lena) instead of installing Plasma on desk. Evang's home-manager environment
is temporarily disabled on t480 (commented out in `flake.nix`) while t480 is
used by descryx on unstable; re-enable it before validating her profile with
`nix build .#nixosConfigurations.t480.config.system.build.toplevel`.

Files: `users/lena/plasma.nix` and `users/evang/plasma.nix` hold the high-level
plasma-manager options; their `plasma-desktop.nix` holds captured session
settings; `users/lena/theme.nix` packages lena's Fluent global theme, Win11
color scheme/icons, Bibata cursors and Kuro splash. Dolphin
is lena's file manager, and Ghostty uses native KDE decorations
(`my.ghostty.windowDecorations`). Evang has Ghostty's default config, bash as
her shell, and Ghostty as KDE's default terminal. Home-manager generations are
per user, the system generation is shared with descryx. No password is stored in
the repo.

### Editing KDE live

Plasma-manager is the source of truth, but the GUI is the fastest way to find a
setting: change it live, export the change, merge it, switch. Settings changed in
System Settings survive a switch anyway (the writer only updates the keys
declared in Nix and preserves the rest, because `overrideConfig` is off), but
they are not reproducible and are lost on a reinstall. Capture what is worth
keeping.

The loop, on the machine with the session (Vivobook for lena), from the repo,
as descryx (`ssh -t` from desk for the `sudo` prompt):

```sh
./scripts/kde-export.sh save     # baseline; right after a switch
# change ONE thing in lena's Plasma session
./scripts/kde-export.sh diff | cat
```

For evang on t480, run the same script as descryx with `KDE_EXPORT_USER=evang`
and merge the result into `users/evang/plasma-desktop.nix`:

```sh
KDE_EXPORT_USER=evang ./scripts/kde-export.sh save
# change ONE thing in evang's Plasma session
KDE_EXPORT_USER=evang ./scripts/kde-export.sh diff | cat
```

`save` snapshots the files rc2nix reads into `~/.cache/kde-export/base`; `diff`
takes a second snapshot, renders both with rc2nix pinned to `flake.lock`, and
prints a unified diff. The first run downloads and builds rc2nix.

Merge the `+` lines on desk, in `users/lena/plasma-desktop.nix`:

- `shortcuts.*` -> `shortcuts.<group>.<action> = "key";` or a list.
- `configFile.*` -> `configFile."<file>"."<section>"."<key>" = value;`, under the
  existing entry for that file.
- If the file is generated from a high-level option, change the option instead.
  `kxkbrc` comes from `input.keyboard.layouts`, so layout display names belong in
  `plasma.nix`; a `configFile` entry for the same file fights the option.
- Drop: `"kwin/$InverseAction"` (KWin's built-in inverse table; never compact it
  into `shortcuts.kwin`, which only accepts action -> key bindings), activity
  UUIDs, screen/output IDs, Dolphin, Logitech, generated `kwinrulesrc` rules.

Adding a file to `configFile` for the first time is safe: the writer reads the
existing file and only sets the declared keys. That changes if `overrideConfig`
is ever enabled - it deletes the listed files and rebuilds them from Nix, so
undeclared keys would then vanish.

What the export does not cover: the panel/bar
(`plasma-org.kde.plasma.desktop-appletsrc`), screen layout, and KWin window rules
(`kwinrulesrc`). Those stay live. A panel is only reproducible with
`programs.plasma.panels`, which rebuilds the appletsrc on activation and
therefore discards live panel edits; do that deliberately once the layout is
settled, not while iterating.

Then the normal cycle:

```sh
# desk
nix fmt
nix flake check
./scripts/check-systems.sh
./scripts/check-docs-paths.sh
git commit -am "..."   # or split
git push
```

```sh
# laptop
cd ~/nix-config
git pull
nh os switch
```

Log lena out and back in afterwards: `kcminputrc`, `kxkbrc`, shortcuts and
look-and-feel are read at login. Then run `save` again so the baseline includes
what you just merged, otherwise the next `diff` repeats it.

### Gotchas

- Do not run the script with `sudo`. It elevates internally; under `sudo` the home
  is `/root`, so it finds no baseline.
- `git diff` on the laptop is expected to be empty. The export lives in
  `~/.cache/kde-export`, not in the repo.
- Over `ssh` from Ghostty, `TERM=xterm-ghostty` has no terminfo entry for
  descryx on the laptop, and git's pager fails with `unknown terminal type`. Use
  `git --no-pager diff` or `export TERM=xterm-256color`.
- The repo on the laptop is read-only in practice: edit and commit on desk, pull
  and switch on the laptop. Never update `flake.lock` there.

## Navigation

```sh
tree -C -L 2 modules    # the module tree
```

`desmod` fuzzy-picks a `modules/<category>/<feature>/` (fd + fzf) and `cd`s there;
`desmodv` opens the pick in nvim, `desmody` in yazi.

## Commit messages

Format: `type(scope): summary`, lowercase imperative with no trailing period.
`scope` is where the change is (`modules/<category>/<name>`, `flake`, `hosts`,
`docs`); add a body when the why isn't obvious. Types: `feat`, `fix`, `chore`,
`refactor`, `docs` (plus `perf`, `style`, `test`, `build`, `ci`, `revert`). Use
`feat`/`fix` if a user can tell something changed, otherwise `chore`/`refactor`.

## Noctalia config & secrets

The tracked baseline `modules/desktop/noctalia/config/noctalia/noctalia-config.toml`
sits under the app-managed `~/.local/state/noctalia/settings.toml` (per-machine GUI
overrides and the plugin API keys, which stay outside the repo).

After changing Noctalia in the GUI, regenerate the baseline with the wrapper (do
not redirect `export merged` by hand):

```sh
./scripts/noctalia-export.sh             # export -> scrub -> check -> write
./scripts/noctalia-export.sh --dry-run   # diff only
```

`scripts/noctalia-scrub.sh` strips credential fields and the write is refused if a
sensitive field remains; `ripsecrets` is the catch-all scanner.

## Updating pinned packages

Custom packages are exposed as `packages.<system>` in `flake.nix`, so they build
and update without touching a host:

```sh
nix build .#niri-zoom                   # the package alone
nix develop -c nix-update niri-zoom --flake --version=branch   # new rev + hash
```

`nix-update` is in the dev shell. It finds the `.nix` file through the
derivation's `src` and rewrites `version`, `rev` and `hash` in place; check the
result with `nix build .#<name>` before the usual checks. Packages whose upstream
has no releases (commit-tracked ones) need `--version=branch`, and packages with
non-standard URLs need `--url`.

Doing it by hand, change `rev` and `version` together, then let the build tell you
the hash:

```sh
nix store prefetch-file --unpack --json https://github.com/<owner>/<repo>/archive/<rev>.tar.gz
```

`fetchFromGitHub` takes either `rev` or `tag`, not both (current nixpkgs enforces
this), and its `hash` is the sha256 of the *unpacked* tree - the `--unpack` flag
above is what makes the two tools agree.

Upstream meson projects with `auto` options get `-Dauto_features=enabled` from
nixpkgs, so a missing optional library is a hard configure error rather than a
silently disabled feature. Pin what the package should ship in `mesonFlags`
instead of relying on `auto`.
