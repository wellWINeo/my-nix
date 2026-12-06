{
  config,
  lib,
  pkgs,
  ...
}:
with lib;

let
  cfg = config.roles.mail;
  mailHostname = "mail.${cfg.hostname}";

  # helper to create a signature config to avoid duplication
  signatureFor = sig: {
    private-key = sig.privateKey;
    domain = cfg.hostname;
    selector = sig.selector;
    headers = [
      "From"
      "To"
      "Cc"
      "Date"
      "Subject"
      "Message-ID"
      "Organization"
      "MIME-Version"
      "Content-Type"
      "In-Reply-To"
      "References"
      "List-Id"
      "User-Agent"
      "Thread-Topic"
      "Thread-Index"
    ];
    algorithm = sig.algorithm;
    canonicalization = "relaxed/relaxed";
    set-body-length = false;
    report = false;
  };
in
{
  options.roles.mail = {
    enable = mkEnableOption "Enable mail server with stalwart";

    sslCertificatesDirectory = mkOption {
      type = types.path;
      description = "Path to ssl certificates for nginx";
    };

    hostname = mkOption {
      type = types.str;
      description = "Mail hostname";
    };

    sesSmtpUsername = mkOption {
      type = types.str;
      description = "AWS SES SMTP username; the password is loaded from a protected file";
    };

    metrics.enable = mkEnableOption "Stalwart native Prometheus metrics";
  };

  config = mkIf cfg.enable {
    roles.backup.paths = [ "/var/lib/stalwart-mail" ];
    services.stalwart = {
      enable = true;
      # pkgs.stalwart is a warning alias for stalwart_0_15; use the package directly.
      package = pkgs.stalwart_0_15;
      openFirewall = false;
      # TODO: migrate /var/lib/stalwart-mail → /var/lib/stalwart on the server,
      # then remove dataDir pin and update store.rocksdb.path + backup path
      dataDir = "/var/lib/stalwart-mail";
      stateVersion = "26.05";
      settings = {

        lookup.default.hostname = cfg.hostname;

        server = {
          hostname = mailHostname;
          tls = {
            enable = true;
            implicit = true;
          };

          listener = {
            smtp = {
              bind = "0.0.0.0:25";
              protocol = "smtp";
            };

            submission = {
              bind = "0.0.0.0:587";
              protocol = "smtp";
              tls.enable = true;
            };

            submissions = {
              bind = "0.0.0.0:465";
              protocol = "smtp";
              tls.enable = true;
            };

            imap = {
              bind = "0.0.0.0:993";
              protocol = "imap";
              tls = {
                enable = true;
                implicit = true;
              };
              parse.allow-invalid-tag = true;
            };

            management = {
              bind = [ "127.0.0.1:10080" ];
              protocol = "http";
              tls.enable = false;
            };
          };
        };

        store.rocksdb = {
          type = "rocksdb";
          path = "/var/lib/stalwart-mail";
        };

        directory.internal = {
          type = "internal";
          store = "rocksdb";
        };

        storage = {
          data = "rocksdb";
          fts = "rocksdb";
          blob = "rocksdb";
          lookup = "rocksdb";
          directory = "internal";
        };

        tracer.stdout = {
          type = "stdout";
          level = "trace";
          ansi = false;
          enable = true;
        };

        authentication."fallback-admin" = {
          user = "admin";
          secret = "%{file:/etc/nixos/secrets/stalwart-admin-password}%";
        };

        certificate.default = {
          cert = "%{file:${cfg.sslCertificatesDirectory}/fullchain.pem}%";
          private-key = "%{file:${cfg.sslCertificatesDirectory}/key.pem}%";
        };

        webadmin.auto-update = false;
        webadmin.resource = "file:///opt/stalwart-webadmin/webadmin.zip";

        spam-filter.rule.LOCAL_ACYL_SENDER = {
          scope = "any";
          condition = "if_then(matches('(?i)^.+@([^.@]+[.])*acyl[.]ru$', from), 'LOCAL_ACYL_SENDER', false)";
        };
        spam-filter.list.scores.LOCAL_ACYL_SENDER = 10.0;

        signature.ed25519 = signatureFor {
          privateKey = "%{file:/etc/nixos/secrets/dkim.privkey}%";
          selector = "default";
          algorithm = "ed25519-sha256";
        };

        signature.rsa = signatureFor {
          privateKey = "%{file:/etc/nixos/secrets/dkim.rsa.privkey}%";
          selector = "rsa";
          algorithm = "rsa-sha256";
        };

        auth = {
          dkim = {
            verify = "relaxed";
            sign = [
              {
                "if" = "listener != 'smtp' && is_local_domain('*', rcpt_domain)";
                "then" = "['ed25519','rsa']";
              }
              {
                "if" = "listener != 'smtp'";
                "then" = "['rsa']";
              }
              { "else" = false; }
            ];
          };

          spf.verify = {
            ehlo = [
              {
                "if" = "listener = 'smtp'";
                "then" = "relaxed";
              }
              { "else" = "disable"; }
            ];
            mail-from = [
              {
                "if" = "listener = 'smtp'";
                "then" = "relaxed";
              }
              { "else" = "disable"; }
            ];
          };

          arc = {
            seal = "ed25519";
            verify = "relaxed";
          };

          dmarc = {
            verify = [
              {
                "if" = "listener = 'smtp'";
                "then" = "relaxed";
              }
              { "else" = "disable"; }
            ];
          };
        };

        queue = {
          route = {
            local.type = "local";
            ses = {
              type = "relay";
              address = "email-smtp.eu-north-1.amazonaws.com";
              port = 2587;
              protocol = "smtp";
              auth = {
                username = cfg.sesSmtpUsername;
                secret = "%{file:/etc/nixos/secrets/smtp-relay-password}%";
              };
              tls = {
                implicit = false;
                allow-invalid-certs = false;
              };
            };
          };

          strategy = {
            route = [
              {
                "if" = "is_local_domain('*', rcpt_domain)";
                "then" = "'local'";
              }
              { "else" = "'ses'"; }
            ];
            tls = "'ses'";
          };

          tls.ses = {
            starttls = "require";
            mta-sts = "disable";
            dane = "disable";
            allow-invalid-certs = false;
          };
        };
      }
      // optionalAttrs cfg.metrics.enable {
        metrics.prometheus.enable = true;
      };

    };

    roles.observability.scrapeJobs = mkIf cfg.metrics.enable (mkAfter [
      {
        name = "stalwart";
        target = "127.0.0.1:10080";
        metricsPath = "/metrics/prometheus";
      }
    ]);

    users.users.stalwart.uid = 993;
    users.groups.stalwart.gid = 991;
    users.users.stalwart.extraGroups = [ "web" ];

    networking.firewall.allowedTCPPorts = [
      25
      465
      587
      993
    ];

    services.nginx = {
      virtualHosts = {
        ${mailHostname} = {
          forceSSL = true;
          enableACME = false;
          sslCertificate = "${cfg.sslCertificatesDirectory}/fullchain.pem";
          sslCertificateKey = "${cfg.sslCertificatesDirectory}/key.pem";
          locations."= /metrics/prometheus".return = "404";
          locations."/" = {
            proxyPass = "http://127.0.0.1:10080";
          };
        };
      };
    };
  };
}
