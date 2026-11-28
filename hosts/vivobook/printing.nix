{
  config,
  lib,
  pkgs,
  ...
}:
{
  # Canon PIXMA TS5050. `hardware.printers` recreates both queues on activation,
  # so this survives updates and is not a one-off lpadmin.
  #
  # WLAN: AirPrint/IPP Everywhere, driverless. The URI is what `lpinfo -v`
  # printed once Avahi was up; it names the DNS-SD service, so a new DHCP address
  # does not break the queue. `model = "everywhere"` makes lpadmin fetch the
  # printer's IPP attributes and build the PPD from them, so the printer must be
  # awake during the activation that creates this queue.
  #
  # USB: gutenprint fallback. It marks the TS5050 driver EXPERIMENTAL; if output
  # is unusable, the fallback is the proprietary cnijfilter2 (TS5000 series PPD).
  hardware.printers = {
    ensurePrinters = [
      {
        name = "Canon_TS5050";
        description = "Canon PIXMA TS5050";
        location = "USB";
        deviceUri = "usb://Canon/TS5000%20series?serial=0770D6&interface=1";
        model = "gutenprint.${lib.versions.majorMinor (lib.getVersion pkgs.gutenprint)}://bjc-PIXMA-TS5050/expert";
        ppdOptions.PageSize = "A4";
      }
    ]
    ++ lib.optional config.my.printing.network.enable {
      name = "Canon_TS5050_WLAN";
      description = "Canon PIXMA TS5050 (Wi-Fi)";
      location = "WLAN";
      deviceUri = "dnssd://Canon%20TS5000%20series._ipp._tcp.local/?uuid=00000000-0000-1000-8000-00BBC1D8E557";
      model = "everywhere";
    };

    ensureDefaultPrinter =
      if config.my.printing.network.enable then "Canon_TS5050_WLAN" else "Canon_TS5050";
  };

  # hardware.printers runs ensure-printers on every activation, and the
  # driverless WLAN queue makes lpadmin query the printer (model =
  # "everywhere"), so a switch with the printer off fails the activation. The
  # queue and PPD persist, so move the unit off the activation path and re-assert
  # it from a timer after boot instead: nh os switch never needs the printer.
  # A new machine or a deleted queue still needs one run with the printer on
  # (`sudo systemctl start ensure-printers`, or a reboot with it on).
  systemd.services.ensure-printers.wantedBy = lib.mkForce [ ];
  systemd.timers.ensure-printers = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "2min";
      Unit = "ensure-printers.service";
    };
  };
}
