{
  config,
  lib,
  pkgs,
  ...
}:
with lib;

{
  programs.gnupg.agent = {
    enable = true;
    pinentryPackage = pkgs.pinentry-curses;
  };

  environment.systemPackages = with pkgs; [
    gnumake
    pinentry-curses
  ];

  # common nginx settings
  services.nginx = mkIf config.services.nginx.enable {
    group = "web";

    recommendedBrotliSettings = true;
    recommendedGzipSettings = true;
    recommendedOptimisation = true;

    virtualHosts.default = {
      locations."/nginx_status_page" = {
        extraConfig = ''
          stub_status on;
          allow 127.0.0.1;
          deny all;
        '';
      };
      extraConfig = ''
        access_log syslog:server=unix:/dev/log;
      '';
    };
  };

  networking.firewall.checkReversePath = mkDefault "strict";

  # nginx ports
  networking.firewall.allowedTCPPorts = mkIf config.services.nginx.enable [
    80
    443
  ];

  users.users = mkIf config.services.nginx.enable { nginx.uid = 60; };

  users.groups.web = {
    gid = 995;
    members =
      optional config.services.nginx.enable "nginx"
      ++ optional (config.security.acme.certs != { }) "acme";
  };

  services.openssh.enable = true;
}
