{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.layoutFix;
in
{
  config = lib.mkIf cfg.enable {
    # The converter copies the selection and pastes the result after the
    # hotkey. On KDE Wayland the only working path is the Linux input layer
    # (wtype needs a Wayland protocol KWin does not implement), so dotool needs
    # /dev/uinput.
    boot.kernelModules = [ "uinput" ];

    # Give the active local session write access to /dev/uinput without
    # permanent group membership. The filename must sort before systemd's
    # 73-seat-late.rules, which is the rule that turns TAG+="uaccess" into an
    # ACL; services.udev.extraRules lands in 99-local.rules and is too late.
    services.udev.packages = [
      (pkgs.writeTextDir "lib/udev/rules.d/70-uinput-uaccess.rules" ''
        SUBSYSTEM=="misc", KERNEL=="uinput", TAG+="uaccess", OPTIONS+="static_node=uinput"
      '')
    ];
  };
}
