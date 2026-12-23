_: {
  programs.plasma = {
    enable = true;

    # KDE's default terminal: Ghostty with its shipped default config.
    configFile.kdeglobals.General = {
      TerminalApplication = "ghostty";
      TerminalService = "com.mitchellh.ghostty.desktop";
    };
  };
}
