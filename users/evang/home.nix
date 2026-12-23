{ pkgs, ... }:
{
  # Curated profile like users/lena, not descryx's import-everything root.
  # Ghostty's shared module is deliberately not imported: evang keeps
  # Ghostty's own default config, and its shell is bash in system.nix.
  imports = [
    ../../lib/user-options.nix
    ../../modules/apps/zen/home.nix
    ../../modules/apps/learnharness/home.nix
    ../../modules/apps/nvim/home.nix
    ../../modules/apps/easyeffects/home.nix
    ./plasma.nix
    ./plasma-desktop.nix
  ];

  home = {
    username = "evang";
    homeDirectory = "/home/evang";
    stateVersion = "26.05";
  };

  my = {
    # Store copies instead of live symlinks to the owner's repo.
    dotfiles.live = false;

    # Install Easy Effects and its service, but let the app manage
    # ~/.config/easyeffects itself. Do not link or track the owner's config.
    easyeffects.manageConfig = false;
  };

  xdg = {
    enable = true;
    userDirs = {
      enable = true;
      createDirectories = true;
    };
  };

  home.packages = with pkgs; [
    libreoffice-qt
    opencode-desktop
    # The desktop package ships no CLI; install both with no config yet.
    opencode
    telegram-desktop
    localsend
    bibata-cursors
    prismlauncher
    ghostty
    # Runtime helpers for the shared nvim config (pickers and Wayland clipboard).
    ripgrep
    fd
    wl-clipboard
  ];
}
