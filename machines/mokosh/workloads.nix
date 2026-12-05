{ ... }:

let
  domainName = "uspenskiy.su";
  domainNames = {
    primary = domainName;
    secondary = "uspenskiy.tech";
  };
  secrets = import ../../secrets;
in
{
  imports = [ ../../roles ];

  ###
  # Roles
  ###
  roles.hardened.enable = true;

  roles.observability = {
    enable = true;
    agent.enable = true;
    baseDomain = domainNames.secondary;
    remoteAgents = [
      { host = "veles"; }
      { host = "stribog"; }
      { host = "buyan"; }
      { host = "nixpi"; }
    ];
    remoteScrapeJobs = [
      {
        name = "coredns";
        host = "nixpi";
        port = 9153;
      }
    ];
  };

  services.tailscale = {
    enable = true;
    openFirewall = true;
    authKeyFile = "/etc/nixos/secrets/tailscale-auth-key";
    extraUpFlags = [ "--login-server=https://headscale.uspenskiy.tech" ];
    extraSetFlags = [ "--accept-dns=true" ];
  };

  # Mokosh enrolls through its own public Headscale endpoint. Avoid racing the
  # first auth-key submission against the local control plane and reverse proxy.
  systemd.services.tailscaled-autoconnect = {
    after = [
      "headscale.service"
      "nginx.service"
    ];
    wants = [
      "headscale.service"
      "nginx.service"
    ];
    serviceConfig = {
      Restart = "on-failure";
      RestartSec = "30s";
    };
  };

  roles.vpn = {
    enable = true;
    hostname = "headscale.${domainNames.secondary}";
    certificateDirectory = "/var/lib/acme/${domainNames.secondary}";
    publicIPv4 = secrets.ip.mokosh.address;
  };

  roles.mail = {
    enable = true;
    sesSmtpUsername = "AKIA24W5D4SLV6PQJEVU";
    sslCertificatesDirectory = "/var/lib/acme/${domainName}";
    hostname = domainName;
  };

  roles.webmail = {
    enable = false;
    baseDomain = domainName;
    jmapServerUrl = "https://mail.${domainName}";
    sessionSecretFile = "/etc/nixos/secrets/bulwark-session-secret";
  };

  roles.letsencrypt = {
    enable = true;
    domains = [
      domainNames.primary
      domainNames.secondary
    ];
  };

  roles.vault = {
    enable = true;
    baseDomain = domainNames.secondary;
    enableWeb = true;
  };

  roles.calibre = {
    enable = true;
    baseDomain = domainNames.secondary;
  };

  roles.readeck = {
    enable = true;
    baseDomain = domainNames.secondary;
  };

  roles.anytype-mcp = {
    enable = true;
    baseDomain = domainNames.secondary;
  };

  roles.rss = {
    enable = true;
    hub.enable = true;
    baseDomain = domainNames.secondary;
    summarizer = {
      enable = true;
      llmApiKeyFile = "/etc/nixos/secrets/miniflux-llm-api-key";
      minifluxApiKey = secrets.miniflux.apiKey;
      dailyTargetFeedId = 57;
      weeklySourceFeedId = 57;
      weeklyTargetFeedId = 58;
      monthlySourceFeedId = 58;
      monthlyTargetFeedId = 63;
    };
  };

  roles.backup = {
    enable = true;
    repository = "s3:s3.eu-north-1.amazonaws.com/backups-748861777047-eu-north-1-an/mokosh";
    passwordFile = "/etc/nixos/secrets/restic-password";
    environmentFile = "/etc/nixos/secrets/restic-env";
  };

}
