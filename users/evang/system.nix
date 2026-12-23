{ pkgs, ... }:
{
  # The password is not stored here. Set a temporary one with `sudo passwd
  # evang` after the switch, and replace it at handover.
  #
  # wheel is temporary while ricing KDE; remove it from extraGroups before
  # handing the laptop over. networkmanager is for the Plasma network applet.
  users.users.evang = {
    isNormalUser = true;
    description = "Evang";
    shell = pkgs.bashInteractive;
    extraGroups = [
      "wheel"
      "networkmanager"
    ];
  };
}
