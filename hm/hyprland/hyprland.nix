{ config, lib, pkgs, ... }:

let
  first = outputs: lib.optionalString (outputs != [ ]) (lib.head outputs);
  center = first config.monitors.center;
  inherit (config.monitors) tv;

  # Workspaces pinned to a monitor, with the one new windows land on when
  # nothing else claims them. Hosts that leave a monitor unset get no rules
  # for it: a rule with an empty monitor would pin the workspace to nothing.
  pin =
    monitor: default: workspaces:
    lib.optionals (monitor != "") (
      map (
        workspace:
        { inherit workspace monitor; } // lib.optionalAttrs (workspace == default) { default = true; }
      ) workspaces
    );

  # exec keeps the pid hyprland spawned, so the exec_cmd workspace rule still
  # matches the window that eventually opens.
  waitForVpn = "${pkgs.wait-for-pyroeis}/bin/wait-for-pyroeis";
in
{
  wayland.windowManager.hyprland = {
    enable = true;
    configType = "lua";
    package = null;
    portalPackage = null;

    settings = {
      monitor = map (output: {
        inherit output;
        mode = "preferred";
        position = "auto";
        scale = 1;
        mirror = center;
      }) config.monitors.mirror;

      workspace_rule =
        pin center "1" [ "1" "2" "3" ]
        ++ pin (first config.monitors.right) "9" [ "8" "9" ]
        ++ pin tv "7" [ "7" ];

      config = {
        input.follow_mouse = 1;

        general = {
          gaps_in = 5;
          gaps_out = 10;
          resize_on_border = true;
          border_size = 1;
          "col.active_border" = "rgba(6a9fb5ff)";
          "col.inactive_border" = "rgba(00000000)";
          # Master switch only: nothing tears until a window also carries the
          # `immediate` rule below.
          allow_tearing = true;
        };

        decoration = {
          rounding = 4;
          inactive_opacity = config.appearance.opacity;
          blur = {
            enabled = true;
            size = 3;
            passes = 2;
          };
        };

        animations.enabled = true;

        dwindle = {
          force_split = 2;
          preserve_split = true;
        };

        ecosystem.no_update_news = true;
      };

      animation = [
        {
          leaf = "workspaces";
          enabled = true;
          speed = 6;
          bezier = "default";
        }
      ];

      window_rule = [
        {
          # Rocket League. Tearing lets a finished frame reach the panel without
          # waiting for the next refresh, which is the only way frames rendered
          # above 60 buy anything on a 60 Hz panel. It engages only while the
          # window is fullscreen and the game outruns the refresh rate, so it
          # stays inert until the game's own VSync is off. Steam names Proton
          # game windows steam_app_<appid>; widen this with one rule per game.
          match.class = "steam_app_252950";
          immediate = true;
        }
        {
          match.tag = "code";
          opacity = 0.98;
        }
        {
          match.class = "feishin";
          suppress_event = "maximize";
        }
        {
          match.class = "tablet-buttons";
          float = true;
          pin = true;
          size = "180 140";
          move = "100%-190 100%-260";
        }
      ];
    };

    extraConfig = ''
      local bind, dsp, exec = hl.bind, hl.dsp, hl.dsp.exec_cmd
      local repeating = { repeating = true }

      -- Active border colour derived from the wallpaper, see border-colour.nix.
      -- Absent until that unit has run once; the colour in general stands then.
      local ok, border = pcall(dofile, "${config.xdg.stateHome}/hypr/border-colour.lua")
      if ok and type(border) == "table" and border.active then
        hl.config({ general = { ["col.active_border"] = border.active } })
      end

      -- Overshoot animation for windows, matching caelestia's own popups
      hl.curve("windowSpring", { type = "spring", mass = 0.8, stiffness = 170, dampening = 19 })
      hl.animation({ leaf = "windows", enabled = true, speed = 7, spring = "windowSpring" })

      hl.on("hyprland.start", function()
        hl.exec_cmd("[workspace 9 silent] ${waitForVpn} thunderbird")
        hl.exec_cmd([[[workspace 9 silent] element-desktop --password-store="gnome-libsecret"]])
        hl.exec_cmd("[workspace 9 silent] ${waitForVpn} feishin")
        hl.exec_cmd("[workspace 1 silent] ghostty")
      end)

      -- The TV shows whatever it is asked for: a workspace already up on
      -- another monitor swaps over to it instead of focus jumping there, and
      -- the desk pulls a workspace back from the TV the same way.
      local tv = "${tv}"
      local function onTv(monitor)
        return tv ~= "" and monitor ~= nil and monitor.name == tv
      end
      local function focusWorkspace(ws)
        local target = hl.get_workspace(ws)
        local swap = onTv(hl.get_active_monitor()) or (target ~= nil and onTv(target.monitor))
        hl.dispatch(dsp.focus({ workspace = ws, on_current_monitor = swap }))
      end

      -- To the TV and back, for when the cursor is not already over there.
      bind("SUPER + t", function()
        if onTv(hl.get_active_monitor()) then
          hl.dispatch(dsp.focus({ monitor = "${center}" }))
        elseif tv ~= "" and hl.get_monitor(tv) then
          hl.dispatch(dsp.focus({ monitor = tv }))
        end
      end)

      for i = 1, 9 do
        local ws = tostring(i)
        bind("SUPER + " .. ws, function() focusWorkspace(ws) end)
        bind("SUPER + SHIFT + " .. ws, dsp.window.move({ workspace = ws }))
      end

      -- vim keys double up on the arrows
      local directions = {
        left = "left", right = "right", up = "up", down = "down",
        h = "left", l = "right", k = "up", j = "down",
      }
      for key, dir in pairs(directions) do
        bind("SUPER + " .. key, dsp.focus({ direction = dir }))
        bind("SUPER + SHIFT + " .. key, dsp.window.move({ direction = dir }))
        bind("SUPER + CTRL + " .. key, dsp.window.move({ into_group = dir }))
      end

      -- Apps
      bind("SUPER + return", exec("ghostty"))
      bind("SUPER + d", dsp.global("caelestia:launcher"))
      bind("SUPER + n", dsp.global("caelestia:sidebar"))
      bind("SUPER + g", exec("MOZ_ENABLE_WAYLAND=1 firefox"))
      bind("SUPER + SHIFT + g", exec("MOZ_ENABLE_WAYLAND=1 firefox-vpn"))
      bind("SUPER + SHIFT + Q", dsp.window.close())
      bind("SUPER + ALT + L", exec("caelestia-shell ipc call lock lock"))
      bind("SUPER + ALT + S", exec("(caelestia-shell ipc call lock lock & systemctl suspend -i)"))

      -- Layout / floating / fullscreen
      bind("SUPER + q", dsp.layout("togglesplit"))
      bind("SUPER + v", function()
        hl.dispatch(dsp.window.float({ action = "toggle" }))
        hl.dispatch(dsp.window.center())
      end)
      bind("SUPER + f", dsp.window.fullscreen({ action = "toggle" }))
      bind("SUPER + SHIFT + f", dsp.window.fullscreen_state({ internal = -1, client = 2 }))
      bind("SUPER + mouse:272", dsp.window.drag(), { mouse = true })

      -- Groups
      bind("SUPER + CTRL + g", dsp.group.toggle())
      bind("SUPER + CTRL + w", dsp.group.next())
      bind("SUPER + CTRL + e", dsp.window.move({ out_of_group = true }))

      -- Media, brightness through caelestia so the OSD shows
      bind("XF86AudioRaiseVolume", exec("wpctl set-volume -l 1.2 @DEFAULT_AUDIO_SINK@ 2%+"), repeating)
      bind("XF86AudioLowerVolume", exec("wpctl set-volume @DEFAULT_AUDIO_SINK@ 2%-"), repeating)
      bind("XF86AudioMute", exec("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"))
      bind("XF86AudioMicMute", exec("wpctl set-mute @DEFAULT_SOURCE@ toggle"))
      bind("XF86MonBrightnessUp", dsp.global("caelestia:brightnessUp"), repeating)
      bind("XF86MonBrightnessDown", dsp.global("caelestia:brightnessDown"), repeating)
      bind("XF86Calculator", exec("ghostty --title=popup -e calc"))
      bind("SUPER + SHIFT + s", exec("grimblast copy area"))
    '';
  };

  assertions = [
    {
      assertion = config.monitors.mirror == [ ] || center != "";
      message = "monitors.mirror needs a center monitor to mirror.";
    }
  ];
}
