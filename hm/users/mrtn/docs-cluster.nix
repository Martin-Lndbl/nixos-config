# Bootstrapping a node that has never been switched -- the activation script
# picks the generation profile out of the environment, so the directory has to
# exist before the first run:
#
#   mkdir -p /scratch/mrtn/.local/state/nix/profiles
#   XDG_STATE_HOME=/scratch/mrtn/.local/state \
#     nix run nixpkgs#home-manager -- switch --flake ~/.config/nixos-config

{
  config,
  lib,
  pkgs,
  ...
}:
let
  scratch = "/scratch/${config.home.username}";
in
{
  imports = [ ../headless.nix ];

  home.packages = with pkgs; [
    claude-code
  ];

  services.ssh-agent.enable = true;

  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
    settings."*".addKeysToAgent = "yes";
  };

  xdg = {
    enable = true;
    userDirs.enable = false;
    userDirs.createDirectories = false;
    cacheHome = "${scratch}/.cache";
    configHome = "${scratch}/.config";
    dataHome = "${scratch}/.local/share";
    stateHome = "${scratch}/.local/state";
  };

  home.file =
    lib.genAttrs
      [
        ".bashrc"
        ".bash_profile"
        ".profile"
        ".ssh/config"
      ]
      (name: {
        target = "${scratch}/${name}";
      });
}
