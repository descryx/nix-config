{ pkgs, ... }: {
  programs.plasma = {
    enable = true;

    input.keyboard = {
      layouts = [
        {
          layout = "de";
          displayName = "Ger";
        }
        {
          layout = "ru";
          displayName = "Rus";
        }
        {
          layout = "us";
          displayName = "Eng";
        }
      ];
      options = [ "grp:alt_shift_toggle" ];
    };

    workspace = {
      # The Fluent look-and-feel is patched in theme/fluent-kde.nix to use the
      # Win11 color scheme/icons, Breeze style, Bibata cursor and Kuro splash.
      # Applying it as a whole keeps the global theme coherent and avoids the
      # look-and-feel resetting individual components.
      lookAndFeel = "com.github.vinceliuice.Fluent-round-dark";

      # The image list is deliberately not managed: pick it once in Desktop
      # Settings -> Wallpaper -> Slideshow. Only the plugin and the interval are
      # declarative.
      wallpaperCustomPlugin = {
        plugin = "org.kde.slideshow";
        config.General = {
          SlideInterval = 24 * 60 * 60;
          FillMode = 2; # preserveAspectCrop
        };
      };
    };

    # Plasma reads its language from plasma-localerc, not from LANG inherited
    # through the shell. Both keys are needed: Formats for dates/numbers,
    # Translations for the UI strings.
    configFile = {
      "plasma-localerc" = {
        Formats.LANG = "de_DE.UTF-8";
        Translations.LANGUAGE = "de";
      };

      # de and ru are the two layouts the Alt+Shift cycle reaches. us stays in
      # the list as a spare layout: KWin reads LayoutLoopCount (see the keyboard
      # KCM's keyboardsettings.kcfg) and leaves everything after the first two
      # out of the cycle. It remains reachable from the layout indicator menu
      # and from the private Ctrl+Alt+Shift+D toggle in modules/apps/layout-fix.
      "kxkbrc"."Layout".LayoutLoopCount = 2;
    };

    # Command shortcuts for modules/apps/layout-fix. plasma-manager turns these
    # into actions of plasma-manager-commands.desktop in kglobalshortcutsrc, the
    # same mechanism as the cheatsheet shortcut. kglobalaccel reads them at
    # login, so a change needs one logout/login.
    hotkeys.commands = {
      layout-fix = {
        name = "Layout-Fix";
        comment = "Markierten oder kopierten Text zwischen Deutsch und Russisch umwandeln";
        keys = [ "Ctrl+Alt+U" ];
        command = "${pkgs.layout-fix}/bin/layout-fix --paste";
      };
      layout-us = {
        name = "Layout-Hilfe (US)";
        comment = "US-Tastaturbelegung ein- und ausschalten";
        keys = [ "Ctrl+Alt+Shift+D" ];
        command = "${pkgs.layout-fix}/bin/layout-us";
      };
    };
  };
}
