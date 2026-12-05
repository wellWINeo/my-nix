# Samba share with wsdd and avahi

{
  config,
  pkgs,
  lib,
  ...
}:
with lib;

let
  cfg = config.roles.share;
in
{

  options.roles.share = {
    hostname = mkOption { type = types.str; };
    enable = mkEnableOption "Enable SMB share";
    enableTimeMachine = mkEnableOption "Enable TimeMachine on SMB";
  };

  config = mkIf cfg.enable {
    environment.systemPackages = with pkgs; [
      samba
      nssmdns
    ];

    services.samba = {
      enable = true;
      # Global openings are disabled; SMB ports are opened only on the LAN
      # (end0) and Tailscale (tailscale0) interfaces below.
      openFirewall = false;
      settings = {
        global = {
          workgroup = "WORKGROUP";
          security = "user";
          "server string" = cfg.hostname;
          "netbios name" = cfg.hostname;
          # Explicit allowlist: loopback, LAN, and the exact Tailscale CGNAT
          # v4/v6 prefixes. Everything else (including non-loopback IPv6) is
          # denied by the catch-all "hosts deny" below.
          "hosts allow" = "127.0.0.1 ::1 192.168.0. 100.64.0.0/10 fd7a:115c:a1e0::/48";
          "hosts deny" = "ALL";
          "client min protocol" = "NT1";
          "server min protocol" = "NT1";
          "map to guest" = "Bad User";
          "guest account" = "nobody";
        };

        Backups = mkIf cfg.enableTimeMachine {
          comment = "Backups share";
          path = "/mnt/storage/Backups";
          "valid users" = "o__ni";
          public = "no";
          writeable = "yes";
          "force user" = "o__ni";
          "fruit:aapl" = "yes";
          "fruit:time machine" = "yes";
          "vfs objects" = "catia fruit streams_xattr";
        };

        Public = {
          comment = "Public share";
          path = "/mnt/storage/Public";
          browseable = "yes";
          "read only" = "no";
          "guest ok" = "yes";
          "create mask" = "0666";
          "directory mask" = "0777";
        };

        Homes = {
          comment = "Home directories";
          path = "/mnt/storage/Homes/%S";
          "valid users" = "%S";
          browseable = "yes";
          writable = "yes";
          "create mask" = "0600";
          "directory mask" = "0700";
          "force create mode" = "0600";
          "force directory mode" = "0700";
          "fruit:aapl" = "yes";
          "fruit:time machine" = "yes";
          "vfs objects" = "catia fruit streams_xattr";
        };
      };
    };

    services.samba-wsdd = {
      enable = true;
      discovery = true;
      openFirewall = true;
    };

    services.avahi.extraServiceFiles = {
      smb = ''
        <?xml version="1.0" standalone='no'?>
        <!DOCTYPE service-group SYSTEM "avahi-service.dtd">
        <service-group>
          <name replace-wildcards="yes">%h</name>
          <service>
            <type>_smb._tcp</type>
            <port>445</port>
          </service>
          <service>
            <type>_device-info._tcp</type>
            <port>0</port>
            <txt-record>model=TimeCapsule8,119</txt-record>
          </service>
          <service>
            <type>_adisk._tcp</type>
            <txt-record>dk0=adVN=TimeMachine,adVF=0x82</txt-record>
            <txt-record>sys=waMa=0,adVF=0x100</txt-record>
          </service>
        </service-group>
      '';
    };

    networking.firewall.extraCommands = ''
      iptables -t raw -A OUTPUT -p udp -m udp --dport 137 -j CT --helper netbios-ns
    '';

    # SMB/NetBIOS ports only on the LAN and Tailscale interfaces (nixpi).
    networking.firewall.interfaces = {
      end0 = {
        allowedTCPPorts = [
          139
          445
        ];
        allowedUDPPorts = [
          137
          138
        ];
      };
      tailscale0 = {
        allowedTCPPorts = [
          139
          445
        ];
        allowedUDPPorts = [
          137
          138
        ];
      };
    };
  };
}
