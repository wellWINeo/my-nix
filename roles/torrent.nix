# transmission

{
  config,
  pkgs,
  lib,
  ...
}:
with lib;

let
  torrentUser = "torrent";
  mediaGroup = "media";
  cfg = config.roles.torrent;
  baseDir = "/mnt/storage/Public/Torrents";
  rpcPort = 9091;
  # Transmission 4.1.4 matches RPC source addresses with glob wildcards only
  # (tr_wildmat), not CIDR. The Tailscale CGNAT range 100.64.0.0/10 spans the
  # second octet 64..127, so enumerate exactly those 64 patterns. Adjacent
  # octets (100.63.*, 100.128.*) are intentionally NOT matched.
  tailnetV4Patterns = map (n: "100.${toString n}.*") (lib.range 64 127);
  rpcWhitelist = lib.concatStringsSep "," (
    [
      "127.0.0.1"
      "192.168.0.*"
    ]
    ++ tailnetV4Patterns
  );
in
{
  options.roles.torrent.enable = mkEnableOption "Enable Transmission";

  config = mkIf cfg.enable {
    environment.systemPackages = with pkgs; [ transmission_4 ];

    users.groups.${mediaGroup} = { };
    users.users.${torrentUser} = {
      isNormalUser = false;
      isSystemUser = true;

      group = mediaGroup;
    };

    services.transmission = {
      enable = true;
      package = pkgs.transmission_4;
      # Keep peer-port opening unchanged; only the global RPC-port opening is
      # disabled. RPC is opened per-interface (end0/tailscale0) below.
      openFirewall = true;
      openRPCPort = false;
      downloadDirPermissions = "777";
      user = torrentUser;
      group = "media";
      settings = {
        incomplete-dir = "${baseDir}/Incomplete";
        download-dir = "${baseDir}/Downloads";
        # Direct RPC listener stays IPv4-only. Remote IPv6 clients reach the
        # Web UI through the dual-stack Nginx proxy, not a direct IPv6 RPC.
        rpc-bind-address = "0.0.0.0";
        rpc-whitelist = rpcWhitelist;
        rpc-host-whitelist = "torrent.home,nixpi.ts";
        umask = "002";
        speed_limit_down_enabled = true;
        speed_limit_down = 15 * 1024;
        speed_limit_up_enabled = true;
        speed_limit_up = 1024;
      };
    };

    # Direct RPC (IPv4) only on the LAN and Tailscale interfaces (nixpi).
    networking.firewall.interfaces = {
      end0.allowedTCPPorts = [ rpcPort ];
      tailscale0.allowedTCPPorts = [ rpcPort ];
    };

    services.nginx.virtualHosts."torrent.home" = {
      serverAliases = [ "nixpi.ts" ];
      forceSSL = false;
      enableACME = false;
      # Dual-stack listeners so tailnet IPv6 clients can reach the proxy even
      # though the Transmission RPC upstream is IPv4-only.
      listen = [
        {
          addr = "0.0.0.0";
          port = 80;
        }
        {
          addr = "[::]";
          port = 80;
        }
      ];
      locations."/" = {
        # IPv4 loopback upstream (not "localhost") to match the IPv4-only RPC
        # listener and avoid an IPv6 ::1 resolution mismatch.
        proxyPass = "http://127.0.0.1:${toString rpcPort}";
        extraConfig = ''
          allow 127.0.0.1;
          allow ::1;
          allow 192.168.0.0/24;
          allow 100.64.0.0/10;
          allow fd7a:115c:a1e0::/48;
          deny all;
          proxy_set_header Host $host;
        '';
      };
    };
  };
}
