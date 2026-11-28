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

      # KTextEditor's Smart Copy/Cut copies the current line when Ctrl+C is
      # pressed without a selection. The layout-fix hotkey uses Ctrl+C to grab
      # the selection; with this off, a stray press with no selection leaves the
      # clipboard alone and the tool correctly reports "no new selection".
      "katerc"."KTextEditor View"."Smart Copy Cut" = false;
    };

    # Command shortcut for modules/apps/layout-fix. plasma-manager turns this
    # into an action of plasma-manager-commands.desktop in kglobalshortcutsrc,
    # the same mechanism as the cheatsheet shortcut. kglobalaccel reads it at
    # login, so a change needs one logout/login.
    hotkeys.commands = {
      layout-fix = {
        name = "Layout-Fix";
        comment = "Markierten Text zwischen Deutsch und Russisch umwandeln";
        keys = [ "Ctrl+Alt+U" ];
        command = "${pkgs.layout-fix}/bin/layout-fix --paste";
      };
    };
  };
}
