{ ... }: {

  my = {
    flatpak.enable = true;
    kde.enable = true;

    # SDDM opens on evang's Plasma session; descryx stays visible and keeps
    # Umbriel as a selectable session.
    sddm.preselectUser = "evang";
    sddm.preselectSession = "Plasma (Wayland)";

    # Not on the laptop: disk space and build time. The toggles exist so the
    # desktop can keep them without a hostname check inside the modules.
    dev.godot.enable = false;
    desktopApps.davinciResolve.enable = false;
  };

  services = {
    displayManager.defaultSession = "plasma";

    # German default at SDDM too; US stays available via Alt+Shift.
    xserver.xkb = {
      layout = "de,us";
      model = "pc105";
      options = "grp:alt_shift_toggle";
    };

    # Maintenance access from desk, same key-only policy as the Vivobook.
    openssh = {
      enable = true;
      settings = {
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
        PermitRootLogin = "no";
        AllowGroups = [ "wheel" ];
      };
    };
  };

  imports = [
    ./hardware-configuration.nix
    ./graphics.nix
    ./batt-tresh.nix
    ../../users/evang/system.nix
  ];

  networking.hostName = "t480";

  # Maintenance access from desk, uses openssh above.
  users.users.descryx.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGfUDJME1dmYwWrlaX+pIQgp23oX/m9aezWSvFKZhBZu"
  ];

  # 4-core laptop: keep build parallelism low so it stays responsive and avoids
  # swapping (`cores` is shared, in modules/core/nix-settings.nix). Raise if it
  # turns out to have headroom (unverified - tune to taste).
  nix.settings.max-jobs = 2;

  environment.sessionVariables = {
    MOZ_ENABLE_WAYLAND = "1";
    NIXOS_OZONE_WL = "1";
  };
}
