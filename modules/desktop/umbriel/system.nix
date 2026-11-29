{
  inputs,
  config,
  lib,
  ...
}:
{
  # The upstream module installs Umbriel, registers its Wayland session, enables
  # xdg-desktop-portal-umbriel and provides the systemd user unit. Umbriel ships
  # its own Xwayland wrapper, so this deliberately does not use
  # xwayland-satellite (that stays in modules/desktop/niri).
  imports = [ inputs.umbriel.nixosModules.default ];

  config = lib.mkIf config.my.umbriel.enable {
    programs.umbriel.enable = true;

    # Umbriel used to ship a portal config that mapped the Secret portal to
    # gnome-keyring, which pulled the daemon in transitively. After the 27.05
    # bump it no longer does, and without `org.freedesktop.secrets` Chrome
    # cannot decrypt its cookie/password store and the Nextcloud client cannot
    # read its token. Enable it explicitly: this adds the daemon, its D-Bus
    # services, the Secret portal and `login.enableGnomeKeyring`, which SDDM
    # inherits through `auth substack login`.
    services.gnome.gnome-keyring.enable = true;
  };
}
