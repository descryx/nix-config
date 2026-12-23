{ pkgs, ... }:
{
  # The password is not stored here; set it locally with `sudo passwd evang`.
  # Evang is deliberately not in wheel (no sudo). networkmanager is for the
  # Plasma network applet.
  users.users.evang = {
    isNormalUser = true;
    description = "Evang";
    shell = pkgs.bashInteractive;
    extraGroups = [
      "networkmanager"
    ];
  };
}
