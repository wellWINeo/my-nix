# NixOS 26.11 Migration Implementation Plan

> Candidate-source preparation of PR 2 is authorized before the official release; final refresh and qualification against the published release remain required after announcement and before deployment. Use the existing Git worktree workflow and keep the two PRs separate. A merge does not authorize a live switch or reboot.

**Goal:** Upgrade the five NixOS hosts and the DigitalOcean image from 26.05 to 26.11 without coupling Stribog's boot change to the release upgrade.

**Architecture:** PR 1 moves Stribog to systemd initrd on the current 26.05 lock and proves it can reboot. PR 2 moves only the stable Nixpkgs input to 26.11, preserves the existing effective firewall policy, and rolls out one host at a time.

**Tech stack:** Nix flakes, NixOS/systemd, GRUB, extlinux, standalone Home Manager, and the existing CI and Xray checks.

## Global constraints

- Operator explicitly approved `system.stateVersion = "26.11"` for all six NixOS configurations in PR 2: Buyan, Veles, Mokosh, NixPi, Stribog, and do-generic. Keep Home Manager `home.stateVersion` and independent `services.stalwart.stateVersion` unchanged. NixOS package upgrades are independent of `stateVersion`. Keep PostgreSQL 17, Stalwart's writable data directory, and current unstable, Home Manager, and Nixvim pins unchanged. No separate data migration, DNS record change, CDN activation, or Tailscale flag change in either PR.
- Keep strict reverse-path filtering wherever it is strict today. Do not change any existing exceptions. Keep the new ACME defaults; prove certificate renewal rather than relying on an existing certificate.
- Offline checks and test builds use a fresh, isolated checkout containing only the tracked tree and dummy secrets. Never run `make setup-dummy-secrets` in a checkout with real secrets. Never evaluate an unlocked checkout as `path:.`: this can copy ignored plaintext files into the Nix store. Do not deploy a dummy-built generation. Before any live build, confirm the operator's production evaluation procedure does not import the unlocked checkout or its private-key files into the store; if this cannot be confirmed, stop before activation. Do not publish production build closures as test artifacts.
- Before each live change, verify out-of-band console or local recovery access, record the exact known-good generation, and retain its boot entry. Keep a working alternate relay and do not upgrade interacting hosts concurrently. If a gate fails, stop and restore the recorded generation; do not assume the previous generation is the right one after retries. For format-changing service upgrades, use the rehearsed data restore rather than expecting a NixOS rollback to restore data.

## Evidence and open checks

| Finding | Consequence |
| --- | --- |
| The current lock is NixOS `26.11` at `ddb397fd` and equals the final channel; no pin update is needed. | Operator explicitly approved all six NixOS `system.stateVersion` values as `26.11` for PR 2. Home Manager and Stalwart state versions remain independent and unchanged. This source update is not deployment readiness. |
| The 26.05 no-build check warned on Stribog. Candidate `3fa8acbc070d` rejected the explicit scripted-initrd opt-out. Removing it in scratch enabled systemd initrd on 26.05 and cleared the candidate check's reported error. The candidate output did not explicitly list NixPi; native builds and candidate Mac activation builds have not been done. | Repeat the baseline and explicitly build all six Linux outputs and both Mac activation packages. A build does not prove a boot. |
| [Nixpkgs #526285](https://github.com/NixOS/nixpkgs/issues/526285) concerns the disappearance of `/dev/root`; Stribog uses `/dev/vda1`. [#350689](https://github.com/NixOS/nixpkgs/issues/350689) concerns Pi-specific kernel boot under UEFI/systemd-boot. SSH confirmed NixPi is on 26.05 with Linux 6.18.64, extlinux config present and no EFI runtime interface. | No disk-path workaround or Pi bootloader change. Still verify the actual reboot and mounts during each host's upgrade. |
| [Nixpkgs #570148](https://github.com/NixOS/nixpkgs/issues/570148) concerns applying new Tailscale `extraSetFlags` on switch. No flags are changing. A separate `stdenv.isDarwin` deprecation was observed evaluating DodoBook on the current lock. | No Tailscale or macOS configuration change. Check actual tailnet/DNS behavior and distinguish existing Mac warnings from new ones. |
| The [26.11 notes](https://github.com/NixOS/nixpkgs/blob/release-26.11/nixos/doc/manual/release-notes/rl-2611.section.md) describe the RPF default change and Lego 5. They also recommend a PhotoPrism library migration for newer face-recognition models when crossing the documented version threshold. | Qualify firewall and ACME behavior. Compare PhotoPrism versions and test existing photos; do not run the optional face-library migration in this rollout. |

## PR 1 — Stribog systemd initrd on 26.05

**Base and branch:** `main` (the repository's trunk; there is no `master`) → `fix/stribog-systemd-initrd`. **File:** `machines/stribog/configuration.nix` only. **Output needed by PR 2 rollout:** merged change plus evidence that Stribog booted the new generation on 26.05 and passed its live checks.

- [ ] In a fresh approved worktree, prepare dummy secrets with `make setup-dummy-secrets`. Before editing, run the focused check below. Expect `false` and a failing `jq` exit. `nix flake check 'path:.' --all-systems --no-build` should reproduce the scripted-initrd warning.

  ```bash
  set -o pipefail
  nix eval --json 'path:.#nixosConfigurations.stribog.config.boot.initrd.systemd.enable' |
    jq -e '. == true'
  ```

- [ ] Delete precisely `boot.initrd.systemd.enable = false;`. The current 26.05 lock defaults to systemd initrd without it, even with Stribog's `23.11` state version. Do not add a replacement definition, change the stable lock, or touch firewall, GRUB, networking, or workloads.
- [ ] Re-run the focused check (expect `true`), full evaluation (expect no scripted-initrd warning), `make check`, and `bash roles/network/xray/tests/reverse.sh "path:$(pwd -P)"`. On native x86_64 Linux or an approved x86_64 builder, build `nix build --no-link 'path:.#nixosConfigurations.stribog.config.system.build.toplevel'`. Review the one-line diff before opening the PR.
- [ ] Live boot gate, separately authorized: verify the usable provider console and the rollback entry. The read-only baseline showed generation 3, `/dev/vda1` mounted, and SSH, Tailscale, and Xray active; recheck immediately before the change. Use the approved production procedure to build and select the 26.05 candidate for the next boot. Reboot with the console available; `nixos-rebuild test` does not exercise initrd. Confirm the booted generation is the candidate, `/` is mounted, the static route on `eth0` works, and SSH, Tailscale, Xray, both Buyan reverse links to Stribog, and client traffic recover. If any gate fails, select the recorded prior entry from the console, verify recovery, and hold PR 2.

## PR 2 — Stable Nixpkgs to 26.11

**Stack:** `main` ← `fix/stribog-systemd-initrd` ← `chore/nixos-26-11`. Branch `chore/nixos-26-11` from the PR 1 head; while PR 1 is open, target PR 2 at `fix/stribog-systemd-initrd`. PR 2 may be staged or opened as a draft when its code is ready, but that is preparation only—not permission to roll out. After PR 1 merges, reconcile PR 2's target to `main` and verify its diff contains no duplicated PR 1 changes (especially if PR 1 was squash-merged). **Files:** `flake.nix`, `flake.lock`, active docs (`README.md`, `AGENTS.md`), and the smallest necessary firewall or compatibility definitions. Avoid unrelated updates. No PR 2 rollout until PR 1 is merged, its live 26.05 reboot gate passes, and the final 26.11 release is available and qualified below.

- [ ] Confirm final release qualification and review the final [NixOS notes](https://github.com/NixOS/nixpkgs/blob/release-26.11/nixos/doc/manual/release-notes/rl-2611.section.md), [Nixpkgs notes](https://github.com/NixOS/nixpkgs/blob/release-26.11/doc/release-notes/rl-2611.section.md), and [release blockers](https://github.com/NixOS/nixpkgs/issues/567960). Stop if an applicable unresolved blocker affects these hosts.
- [ ] In a fresh dummy-only worktree, capture the effective firewall settings **before** changing the lock. Save these results as the policy baseline, treating `true` as equivalent to `"strict"`:

  ```bash
  set -e
  for host in stribog veles buyan nixpi mokosh do-generic; do
    printf '%s: ' "$host"
    nix eval --json "path:.#nixosConfigurations.$host.config.networking.firewall.checkReversePath"
  done
  ```

- [ ] Set `system.stateVersion = "26.11"` in all six NixOS configurations (five host configuration files and do-generic in `flake.nix`). Keep `home.stateVersion`, `services.stalwart.stateVersion`, PostgreSQL 17, Stalwart's data path, firewall, extracted production secrets, workload/service/DNS declarations, and `flake.lock` unchanged. Update new-install instructions in `README.md` and `AGENTS.md`.
- [ ] Re-run the firewall query. If the strict baseline is shared, put a single `networking.firewall.checkReversePath = lib.mkDefault "strict";` in `common/server.nix`, already imported by all six Linux outputs. If some outputs relied on a different effective policy that a shared default would override, constrain the change to the affected outputs instead. Re-run the comparison: every host keeps its prior effective value. Leave ACME propagation overrides unset.
- [ ] Compare same-lock effective behavior where possible and state-sensitive effective values before/after beyond the declared state options: actual PostgreSQL package and dataDir, Stalwart package/state/data path, NixPi system state and filesystem metadata (safe metadata only), and Stribog SSH and initrd. The prior audit under the same pinned `ddb397fd` found no active state-gated effects among inspected enabled services; PostgreSQL 17.12 unchanged, Stalwart independent 26.05 with explicit `/var/lib/stalwart-mail`, SSH unchanged, ext4/btrfs layouts unchanged. These observations are not proof that all effects are unchanged or deployment-ready. For any deliberate compatibility bump, compare same-lock effective behavior where possible, confirm backups and test actual state/data on a representative isolated system; a declared version is not a data migration. Continue comparing old and new **effective** kernel, Nix/systemd, and service package versions using evaluated package metadata or `nix store diff-closures` on matching dummy-built closures. Review changes in Stalwart, Headscale/Tailscale, PostgreSQL, nginx/Lego, Restic, Grafana/VictoriaMetrics, Miniflux, and on NixPi PhotoPrism, Samba, Transmission, CoreDNS, and dnsmasq. Check the release notes for any major version or state-format changes; do not switch a stateful host without a rehearsed restore if its package rewrites durable data. Xray stays on its current unstable pin; validate it with the new system and kernel.
- [ ] Run `make check` and `bash roles/network/xray/tests/reverse.sh "path:$(pwd -P)"` in the dummy-only checkout. Require the existing CI checks to pass. Build the actual outputs without activating them (native builders or configured remote builders for each platform):

  ```bash
  set -e
  # x86_64-linux
  for host in stribog veles buyan mokosh do-generic; do
    nix build --no-link "path:.#nixosConfigurations.$host.config.system.build.toplevel"
  done
  nix build --no-link 'path:.#packages.x86_64-linux.do-image'

  # aarch64-linux
  nix build --no-link 'path:.#nixosConfigurations.nixpi.config.system.build.toplevel'

  # aarch64-darwin
  nix build --no-link 'path:.#homeConfigurations."o__ni@Stepans-MacBook-Pro".activationPackage' \
    'path:.#homeConfigurations."o__ni@DodoBook.local".activationPackage'
  ```

### PR 2 rollout gates

Use the reviewed lock everywhere. Before each switch, establish working SSH and the recovery path, capture the running version and generation, and prove the other side of any dependency is healthy. After activation and reboot, verify the expected generation and wait for application and monitoring checks to recover. Stop and roll back the current host on failure, then verify the restored path before continuing.

| Order | Host | Required evidence |
| --- | --- | --- |
| 0 | Disposable DigitalOcean droplet | Boot the built `do-image`; check cloud-init metadata, network, and operator SSH. Never use a dummy-built image on a production host. |
| 1 | Stribog | Boot 26.11 with systemd initrd, `/dev/vda1`, static network, SSH, Tailscale, and both reverse links to Buyan healthy. Verify relay client traffic before moving to Veles. |
| 2 | Veles | Keep Stribog available; verify relay listeners and real RAW/xHTTP reverse traffic, TCP/UDP, and monitoring. If the Veles CDN origin is already live, verify an HTTP-01 renewal and nginx serving the resulting certificate. If the optional CDN path is not yet live, do not activate it to pass this gate; preserve that deployment boundary and defer Veles if the reviewed config would cross it. |
| 3 | Buyan | Both relay peers must already be healthy. Verify Buyan's direct public ingress and both transport links to each relay, with end-to-end TCP/UDP and expected egress. Use the existing [reverse-relay runbook](../../xray-reverse-deployment.md) for what to probe, not to change routing as part of the OS upgrade. |
| 4 | NixPi | Use local recovery access. Verify extlinux boot, root and Btrfs mounts, DNS resolution and DHCP from a LAN client, WireGuard/Tailscale and Xray reachability, SMB/Time Machine, and browsing existing PhotoPrism data. No workaround for the unrelated UEFI issue. |
| 5 | Mokosh | Before switching, take a fresh application-consistent backup, rehearse restoring service data (including Miniflux/PostgreSQL and Stalwart) into an isolated location, and retain a consistent rollback point. After switching, verify inbound and outbound mail, IMAP/JMAP, web apps and RSS, Headscale/WireGuard, metrics and scrape targets, Cloudflare DNS-01 wildcard renewal and actual certificate use, and a successful Restic backup. See [backup procedures](../../backups.md). |

- [ ] Record the release commit, each host's old/new generation, boot and smoke results, certificate renewal evidence, and backup/restore results. Do not mark the fleet migrated while any host is held, rolled back, or unverified.
