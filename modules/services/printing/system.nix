{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.printing;
in
{
  config = lib.mkIf cfg.enable {
    services = {
      printing = {
        enable = true;
        drivers = [ pkgs.gutenprint ];

        # services.printing.browsed defaults to services.avahi.enable, so
        # enabling Avahi would add cups-browsed and with it a second,
        # auto-created queue for the same printer. The queue is declared in
        # hosts/<host>/ instead, so keep cups-browsed out of the picture and
        # the print dialog free of duplicates.
        browsed.enable = lib.mkIf cfg.network.enable false;
      };

      # Network printing and scanning: the TS5050 prints via AirPrint/IPP
      # Everywhere and scans via eSCL, and both are discovered over mDNS, so
      # Avahi does the discovery for CUPS and sane-airscan. No vendor driver is
      # needed on this path; the printer's own IPP attributes become the PPD.
      avahi = lib.mkIf cfg.network.enable {
        enable = true;
        # CUPS resolves the printer's .local host name through this. IPv6 is
        # left off on purpose: most responders only register IPv4 and the IPv6
        # lookup adds a timeout first.
        nssmdns4 = true;
        # UDP 5353 on the LAN. The module default is already true; stated so
        # the firewall change is visible here.
        openFirewall = true;
      };
    };

    hardware.sane = {
      # sane-pixma is part of sane-backends and covers the TS5000 series over
      # USB.
      enable = true;

      # eSCL and WSD backend for network scanners. The printer is reachable as
      # a client; no inbound port has to be opened (unlike Canon BJNP, which
      # hardware.sane.openFirewall would cover).
      extraBackends = lib.mkIf cfg.network.enable [ pkgs.sane-airscan ];
    };
  };
}
