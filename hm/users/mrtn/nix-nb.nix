{
  pkgs,
  lib,
  config,
  ...
}:

let
  # Follows the accelerometer and turns the panel, finger touch and pen with
  # it. iio-hyprland cannot do this here: it drives `hyprctl keyword`, which
  # the Lua config rejects, so the transforms go through `hyprctl eval`.
  # Re-declaring the monitor needs all its settings, hence the lookup.
  panel = lib.findFirst (
    m: lib.elem m.output config.monitors.center
  ) null config.wayland.windowManager.hyprland.settings.monitor;

  toLua = lib.generators.toLua { multiline = false; };

  rotate = transform: ''
    hl.monitor(${toLua (panel // { inherit transform; })})
    hl.config(${
      toLua {
        input.touchdevice = { inherit transform; };
        input.tablet = { inherit transform; };
      }
    })
  '';

  orientations = {
    normal = 0;
    left-up = 1;
    bottom-up = 2;
    right-up = 3;
  };

  autoRotate = pkgs.writeShellScript "auto-rotate" ''
    ${pkgs.iio-sensor-proxy}/bin/monitor-sensor --accel | while read -r line; do
      case "$line" in
        ${lib.concatStrings (
          lib.mapAttrsToList (name: transform: ''
            *"orientation changed: ${name}") lua=${lib.escapeShellArg (rotate transform)} ;;
          '') orientations
        )}
        *) continue ;;
      esac
      hyprctl eval "$lua" >/dev/null
    done
  '';
in
{
  imports = [ ./secrets.nix ];

  home.packages = with pkgs; [
    prismlauncher
    iio-sensor-proxy
    wvkbd
  ];

  systemd.user.services.auto-rotate = {
    Unit = {
      Description = "Rotate screen and touch input with the accelerometer";
      PartOf = [ "hyprland-session.target" ];
      After = [ "hyprland-session.target" ];
    };
    Service = {
      ExecStart = autoRotate;
      Restart = "on-failure";
      # the system hyprctl, matching the running compositor
      Environment = "PATH=/run/current-system/sw/bin";
    };
    Install.WantedBy = [ "hyprland-session.target" ];
  };

  wayland.windowManager.hyprland.extraConfig = ''
    hl.bind("SUPER + ALT + K", hl.dsp.exec_cmd(
      [[sh -c 'pkill -x wvkbd-mobintl || wvkbd-mobintl -L 250 &']]))
  '';

  appearance.fontSize = 12;
  monitors.center = [ "eDP-1" ];
  monitors.above = [ "DP-1" ];

  wayland.windowManager.hyprland.settings.monitor =
    map (output: {
      inherit output;
      mode = "3840x2160@60";
      position = "0x0";
      scale = 1;
    }) config.monitors.above
    ++ map (output: {
      inherit output;
      mode = "1920x1080@60";
      position = "960x2160";
      scale = 1;
    }) config.monitors.center
    ++ [
      {
        output = "";
        mode = "preferred";
        position = "auto";
        scale = 1;
        mirror = lib.head config.monitors.center;
      }
    ];
}
