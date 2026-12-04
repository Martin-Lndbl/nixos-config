{ lib, ... }:

let
  inherit (lib) mkOption types;
  monitors =
    side:
    mkOption {
      description = "IDs of the ${side} monitors";
      type = types.listOf types.str;
      default = [ ];
    };
in
{
  options.monitors = {
    center = monitors "center";
    left = monitors "left";
    right = monitors "right";
    above = monitors "above";
    below = monitors "below";
    mirror = mkOption {
      description = "IDs of monitors mirroring the center screen";
      type = types.listOf types.str;
      default = [ ];
    };
    tv = mkOption {
      description = "ID of the TV";
      type = types.str;
      default = "";
    };
  };
}
