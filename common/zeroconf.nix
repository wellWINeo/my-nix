{ lib, config, ... }:
with lib;

let
  cfg = config.roles.zeroconf;
in
{
  options.roles.zeroconf = {
    enable = mkEnableOption "Enable Zeroconf";
  };

  config = mkIf cfg.enable {
    services.avahi = {
      enable = true;
      nssmdns4 = true;
      nssmdns6 = true;
      settings = {
        server = {
          use-ipv4 = true;
          use-ipv6 = true;
        };
        publish = {
          disable-publishing = false;
          disable-user-service-publishing = false;
          publish-addresses = true;
          publish-domain = true;
          publish-hinfo = true;
        };
      };
    };
  };
}
