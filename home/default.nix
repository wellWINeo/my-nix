{
  lib,
  pkgs,
  ...
}:

with lib;

{
  imports = [
    ./themes
    ./coding-agents
    ./software/alacritty
    ./software/buildin-cli
    ./software/kaiten-cli
    ./software/neovim
    ./tmux.nix
  ];

  options.shellPath = mkOption {
    type = types.str;
    default =
      if pkgs.stdenv.hostPlatform.isDarwin then "/opt/homebrew/bin/fish" else "${pkgs.fish}/bin/fish";
    description = "Path to the fish shell binary. Override if fish is installed outside of Nix (e.g. Homebrew on Intel Mac: /usr/local/bin/fish).";
  };

  config = {
    home.username = "o__ni";
    home.homeDirectory = if pkgs.stdenv.hostPlatform.isDarwin then "/Users/o__ni" else "/home/o__ni";
    home.stateVersion = "26.05";

    programs.home-manager.enable = true;
  };
}
