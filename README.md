# my-nix

Personal NixOS configuration repository for managing multiple machines and standalone Home Manager configs using Nix Flakes (NixOS 26.11 stable). Home Manager follows its independently pinned rolling inputs.

## Machines

| Hostname | Hardware | Specs | Purpose |
|----------|----------|-------|---------|
| `mokosh` | VPS | 1 CPU, 2GB RAM | Main server — website, mail, VPN, vault, blog, RSS, calibre, backup |
| `veles` | VPS | 1 CPU, 1GB RAM (RU) | Xray relay, stream-forwarder to mokosh |
| `stribog` | VPS | 2GB RAM | Xray relay, stream-forwarder to mokosh |
| `buyan` | VPS | 1 CPU, 1GB RAM (NL) | Xray server (entry point) |
| `nixpi` | Raspberry Pi 4 | Home server | Media, NAS, DNS, DHCP, photos, torrent |
| macOS | MacBook Pro | — | Standalone home-manager configs (alacritty, neovim, tmux, coding agents) |

## Directory Structure

```
├── flake.nix                # Main flake — all NixOS + home-manager configs
├── flake.lock               # Locked dependency versions
├── Makefile                 # Common operations (unlock, deploy, check)
├── machines/                # Per-machine NixOS configs (three-file layout)
│   ├── mokosh/              # Main VPS
│   ├── veles/               # Russian relay VPS
│   ├── stribog/             # Second relay VPS
│   ├── buyan/               # Netherlands entry VPS
│   └── nixpi/               # Raspberry Pi 4
├── roles/                   # Reusable service modules (auto-discovered)
│   ├── default.nix          # Auto-discovers all roles recursively
│   ├── blog.nix             # Writefreely blog
│   ├── vault.nix            # Vaultwarden password manager
│   ├── media.nix            # Media server
│   ├── backup.nix           # Backup (restic to S3)
│   ├── letsencrypt.nix      # ACME certificate management
│   ├── photos.nix           # Photo management (Immich)
│   ├── share.nix            # File sharing (SMB/Timemachine)
│   ├── torrent.nix          # Torrent client
│   ├── personal-website.nix # Static personal website
│   ├── communication/       # Mail server
│   ├── network/             # Proxy/VPN roles
│   │   ├── sing-box/        #   client + server
│   │   ├── xray/            #   server + relay + client
│   │   ├── sni-router.nix   #   SNI-based routing
│   │   └── stream-forwarder.nix
│   ├── reading/             # Reading apps
│   │   ├── calibre.nix
│   │   ├── readeck.nix
│   │   └── rss/             #   miniflux + RSSHub + summarizer + backup
│   └── router/              # Home router roles
│       ├── dhcp.nix
│       ├── dns.nix
│       └── nginx.nix        #   home nginx with PAC proxy
├── common/                  # Shared configs and utilities
│   ├── server.nix           # Base server setup (SSH, GPG, nginx defaults)
│   ├── hardened.nix         # Security hardening (fail2ban)
│   ├── filter-proxy-users.nix # Filter singBox users by hostname
│   ├── zeroconf.nix         # Avahi/mDNS
│   ├── btrfs-balance.nix    # Periodic btrfs balance
│   ├── define-media-user.nix # Media user/group
│   ├── sqlite-backup.nix    # SQLite backup utility
├── hardware/                # Hardware-specific configs
│   ├── vm.nix               # Virtual machine setup
│   └── rpi4.nix             # Raspberry Pi 4 setup
├── home/                    # Home-manager modules (macOS)
│   ├── default.nix          # Base home config
│   ├── themes/              # Global theme system (one-dark, one-half-light)
│   ├── software/            # App configs (alacritty, neovim)
│   ├── coding-agents/       # Coding agent asset deployment (claude, shared .agents for opencode/Codex)
│   └── tmux.nix             # Tmux config
├── users/                   # NixOS user definitions
│   └── o__ni/
├── overlays/                # Global nixpkgs overlays
│   └── default.nix
├── secrets/                 # Encrypted secrets (gitignored)
│   ├── secrets.json.gpg     # Encrypted JSON secrets
│   ├── locked.tar.gpg       # Encrypted file secrets
│   └── secrets.dummy.json   # Placeholder secrets for CI/agents
├── assets/                  # Static assets for services
└── docs/                    # Documentation and plans
```

### Coding-agent assets

- Shared opencode/Codex instructions: `~/.agents/AGENTS.md`
- Shared opencode/Codex skills: `~/.agents/skills/`
- Claude instructions and skills: `~/.claude/`
- Harness-specific agent definitions remain under their native directories.

On DodoBook, `software.kaiten-cli.enable` installs the `kaiten` command and
`kaiten-cli-heavy-data`, `kaiten-cli-metrics`, and `kaiten-cli-mutations` in the
shared `~/.agents/skills` directory. Other consumers of that shared directory
can discover these skills too. Configure Kaiten profiles and tokens privately,
outside Nix.

On DodoBook, `software.buildin-cli.enable` installs the pinned `buildin`
executable and the `buildin-cli` skill in the shared `~/.agents/skills`
directory, where Pi and Codex can discover it. Other consumers of that shared
directory can discover the skill too.
Keep Buildin credentials private and outside Nix. Update the CLI's Nix package
version/hash and the skill's flake lock revision independently; do not use
`buildin update` for the immutable Nix installation.

This repository does not currently manage custom command files. OpenCode and
Codex use different custom-agent formats, so agent definitions are not moved to
a shared `.agents/agents/` directory.

## Vulnerability remediation status

The daily vulnerability workflow scans buildtime CycloneDX SBOMs for all NixOS hosts on native x86_64 and aarch64 runners, combines the per-host evidence into complete architecture reports, then periodically reconciles marker-keyed GitHub Issues on `main`. Each Issue body preserves the scan snapshot from first detection or its last substantive update; unchanged findings do not cause daily Issue writes. This has not been live-verified. Coverage is limited to buildtime derivation-closure SBOM/Grype findings, not runtime presence or complete security coverage; OSV is intentionally skipped and vulnix/Nix patch autodetection are unavailable for SBOM input. See [`docs/vulnerability-remediation.md`](docs/vulnerability-remediation.md).

## Prerequisites

- Nix with flakes enabled
- GPG for secrets management

## Quick Start

```bash
# Enter development shell (provides nixfmt, nixd)
nix develop

# Unlock secrets (requires GPG key)
make unlock

# For CI/agents without GPG — use dummy secrets
make setup-dummy-secrets

# Check flake validity
make check

# Deploy to current machine (NixOS)
make switch

# Apply home-manager config (macOS)
make apply:home
```

## Operations

- [Manage Cloudflare DNS declaratively](docs/dns.md)

## Secrets Management

Secrets are stored in two encrypted locations:

1. **`secrets/secrets.json.gpg`** - Key-value secrets (passwords, tokens, IPs, proxy users)
   - Decrypted to `secrets/secrets.json`
   - Accessed via `import ../../secrets` in Nix files

2. **`secrets/locked.tar.gpg`** - File-based secrets (certificates, private keys, env files)
   - Decrypted to `secrets/unlocked/`
   - Installed via `make install-secrets`

```bash
make unlock              # Decrypt all secrets (JSON + files)
make lock                # Re-encrypt secrets after changes
make install-secrets     # Install unlocked secrets to /etc/nixos/secrets
make setup-dummy-secrets # Copy placeholder secrets (for CI/agents)
```

## Makefile Commands

| Command | Description |
|---------|-------------|
| `make unlock` | Decrypt all secrets (JSON + files) |
| `make unlock-json` | Decrypt only secrets.json |
| `make unlock-files` | Decrypt only locked.tar |
| `make lock` | Re-encrypt all secrets |
| `make setup-dummy-secrets` | Copy placeholder secrets for CI/agents |
| `make install-secrets` | Copy secrets to /etc/nixos/secrets based on spec.txt |
| `make check` | Run `nix flake check` |
| `make switch` | Deploy configuration to current NixOS machine |
| `make apply:home` | Apply home-manager config for current user@hostname |
| `make apply:home:ATTR` | Apply specific home-manager config by attribute name |
| `make fmt` | Format all Nix files |

## Roles System

Roles are auto-discovered from the `roles/` directory. Machine configs import `../../roles` and enable only what they need:

```nix
imports = [ ../../roles ];

roles.vault.enable = true;
roles.blog = { enable = true; baseDomain = "example.com"; };
```

To add a new role, create a `.nix` file in `roles/` — no import registration needed.

RSSHub is enabled on `mokosh` as `roles.rss.hub.enable`. It listens only on
`127.0.0.1:1200` for Miniflux and is not exposed through Nginx, DNS, or the
firewall. The initial browser-free route is
`http://127.0.0.1:1200/anthropic/research`.

Readeck is enabled on `mokosh` as `roles.readeck` and is available at
`https://readlater.uspenskiy.tech`. It listens only on `127.0.0.1:8000` behind
Nginx, uses SQLite under `/var/lib/readeck`, and is included in the existing
encrypted backup flow.

`roles.vpn` runs Headscale and Headplane on `mokosh` at
`https://headscale.uspenskiy.tech`; the Headplane UI is at `/admin/` and is
protected by HTTP Basic Auth plus a Headscale API key. The embedded DERP/STUN
relay is self-hosted on mokosh. `nixpi` runs Tailscale for remote access;
the former WireGuard client/router roles have been removed. Remote Samba and
Transmission access goes through the tailnet (`100.64.0.0/10`,
`fd7a:115c:a1e0::/48`); the Transmission Web UI is proxied at
`http://nixpi.ts` (LAN alias `torrent.home`), while direct RPC stays
IPv4-only on port 9091 via NixPi's Tailscale IPv4.

## Machine configuration

Each NixOS host has three files under `machines/<hostname>/`:

- `default.nix` is the small composition entry point importing the other two files.
- `configuration.nix` owns host identity, boot, disks, networking, and base system settings.
- `workloads.nix` enables and configures the host's service roles and imports any shared role profiles it uses.

Put reusable service behavior in a role under `roles/`, not in a machine's workload file. A profile is a shared configuration module alongside its owning role; import that profile explicitly from each workload that needs it. For example, Xray reverse-relay settings shared by Veles and Stribog live in `roles/network/xray/profiles/reverse-relay.nix`.

## Adding a New Machine

1. Create `machines/<hostname>/default.nix`, `configuration.nix`, and `workloads.nix` using the three-file layout above.
2. Add to `flake.nix` under `nixosConfigurations` with the appropriate system.
3. Keep host-specific system setup in `configuration.nix`; import and enable needed roles/profiles in `workloads.nix`.
4. Set `system.stateVersion = "26.11"`.

## Bootstrapping a DigitalOcean Droplet

A generic DO-bootable qcow2 image is exposed as a flake package. The image
contains a minimal NixOS with SSH, the operator user, the binary cache, and
cloud-init for network configuration from DO metadata. It does **not** bake
in any machine's role set — apply the per-machine config after first boot.

```bash
# Build (x86_64 Linux host, or via remote builder from macOS)
nix build .#do-image

# Upload result/nixos.qcow2 to DigitalOcean → Images → Custom Images,
# then create a droplet from that custom image.

# SSH in as the operator user (cloud-init populates networking from DO metadata):
ssh o__ni@<droplet-ip>

# On the droplet: clone this flake, install secrets, switch to the machine config.
git clone <this-repo> ~/my-nix && cd ~/my-nix
make unlock
sudo make install-secrets
sudo hostnamectl set-hostname <machine>   # e.g. mokosh
sudo make switch
```

The image is generic — the same artifact can bootstrap any x86_64 NixOS
machine in this flake. The `make switch` step picks the machine config from
`$(hostname)`.

## Adding a New Role

1. Create `roles/<name>.nix` (or `roles/<category>/<name>.nix`)
2. Define options under `options.roles.<name>` with `mkEnableOption`
3. Implement config under `config = mkIf cfg.enable`
4. The auto-discovery in `roles/default.nix` picks it up automatically
5. Enable in machine config: `roles.<name>.enable = true`
