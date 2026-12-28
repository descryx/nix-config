# nix-config

My personal, flake-based [NixOS](https://nixos.org) + [home-manager](https://github.com/nix-community/home-manager)
config for my machines and family users. Inputs are pinned in `flake.lock`;
dotfiles are symlinked out of the store so they stay editable, while second
users get store copies so their config never depends on my home directory.

<img src="screenshots/showcase.webp" width="100%" alt="Umbriel with Noctalia on the desk machine">

<details>
  <summary>Neovim setup</summary>
  <br>
  <p align="center">
    <img src="screenshots/nvim.webp" width="100%" alt="Neovim configuration">
  </p>
</details>

| Device | Hostname | Hardware | Config |
|--------|----------|----------|--------|
| Desktop | `desk` | NVIDIA + Intel | [`hosts/desk/`](hosts/desk/) |
| Laptop  | `t480` | ThinkPad T480 (Intel) | [`hosts/t480/`](hosts/t480/) |
| Laptop (lena) | `vivobook` | ASUS Vivobook 16 M1605YA (AMD) | [`hosts/vivobook/`](hosts/vivobook/) |

| User | Where | Session |
|------|-------|---------|
| `descryx` | desk, t480, vivobook (SSH/console only) | Umbriel + Noctalia (niri kept) |
| `lena` | vivobook | KDE Plasma |
| `evang` | t480 (home env disabled for now) | KDE Plasma |

## How to use

Prerequisites: NixOS unstable with flakes enabled for `desk` and `t480`; the
Vivobook host uses NixOS 26.11 stable. All need [direnv](https://direnv.net)
and nix-direnv.

**Dotfiles only.** Every feature keeps its config in
`modules/<category>/<feature>/config/`; browse `modules/*/*/config/` and copy what
you need. Most of it assumes [Niri](https://github.com/YaLTeR/niri) or
[Umbriel](https://github.com/noctalia-dev/umbriel) with
[Noctalia](https://github.com/noctalia-dev/noctalia), and several files hardcode
`/home/descryx` paths.

**One piece.** `modules/` is grouped by category, one folder per feature, holding
any of `system.nix`, `home.nix` and `config/`. Copy the folder and import the
file(s) you need.

**Whole config.** Set your values in [`local.nix`](local.nix), adjust
`hardware-configuration.nix`, then rebuild with `nh os switch`. For a new machine,
start from [`hosts/_template/`](hosts/_template/) - a manual-install template
(there is no disko integration).

**Just looking.** How it all fits together is in
[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md), commands in
[docs/COMMANDS.md](docs/COMMANDS.md), the Vivobook runbook in
[docs/FAMILY.md](docs/FAMILY.md), the t480/evang runbook in
[docs/EVANG.md](docs/EVANG.md), credits in [docs/CREDITS.md](docs/CREDITS.md).

## AI assistance & scope

Parts of this were written with an AI assistant ([opencode](https://opencode.ai)),
mostly for learning and tedious refactoring. It is a personal project tuned to
specific hardware and shared as is: no warranty, and you will need to adapt it.

## License

MIT, see [`LICENSE`](LICENSE). This covers the Nix configuration only; bundled
third-party configs and assets keep their own licenses (see
[docs/CREDITS.md](docs/CREDITS.md)).
