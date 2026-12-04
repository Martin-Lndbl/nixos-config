{ pkgs, ... }:
let
  # The CLX-3170 rejects splix's QPDL ("please use the proper driver"); it
  # needs Samsung's own SPL-C filter. nixpkgs bakes the filter's store path
  # into the PPDs, which turns stale once the path is garbage collected, so
  # keep the plain `pstosplc` name: cups resolves it via ServerBin, where
  # every driver's filters are linked.
  samsungDriver = pkgs.samsung-unified-linux-driver.overrideAttrs { ppdFileCommands = [ ]; };
in
{
  services.printing = {
    enable = true;
    drivers = [ samsungDriver ];
  };

  hardware.printers.ensurePrinters = [
    {
      name = "Samsung_CLX-3170";
      description = "Samsung CLX-3170";
      deviceUri = "dnssd://Samsung%20CLX-3170%20Series%20(Farblaser)._printer._tcp.local/";
      model = "samsung/CLX-3170.ppd";
    }
    {
      # driverless; a generic Epson PPD makes it print blank pages
      name = "EPSON_ET_5850_Series";
      description = "EPSON ET-5850";
      deviceUri = "dnssd://EPSON%20ET-5850%20Series._ipp._tcp.local/?uuid=cfe92100-67c4-11d4-a45f-dccd2f808445";
      model = "everywhere";
    }
  ];
  hardware.printers.ensureDefaultPrinter = "Samsung_CLX-3170";
  services.avahi = {
    enable = true;
    nssmdns4 = true;
    openFirewall = true;
  };
}
