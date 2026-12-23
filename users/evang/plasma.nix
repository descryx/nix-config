_: {
  programs.plasma = {
    enable = true;

    # The active global LookAndFeelPackage, panel layout, wallpaper, display
    # scale and downloaded NothingPlasmaDark/Eleven-Dark theme assets stay
    # live. The individual components are declared in plasma-desktop.nix so
    # plasma-manager does not re-apply the global theme and reset them.
  };
}
