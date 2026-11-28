{ config, lib, ... }:
let
  cfg = config.my.layoutFix;
in
{
  config = lib.mkIf cfg.enable {
    # The converter pastes the result itself after the hotkey. On KDE Wayland
    # the only working path is the Linux input layer (wtype needs a Wayland
    # protocol KWin does not implement), so dotool needs /dev/uinput.
    boot.kernelModules = [ "uinput" ];

    # Give the active local session write access to /dev/uinput without
    # permanent group membership; systemd's seat rules consume the uaccess tag.
    # static_node keeps the node present before the module is first opened.
    services.udev.extraRules = ''
      SUBSYSTEM=="misc", KERNEL=="uinput", TAG+="uaccess", OPTIONS+="static_node=uinput"
    '';
  };
}
