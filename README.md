# nixos

Personal NixOS flake configuration for my desktop (`pc`, `x86_64-linux`).

## Flake Outputs

| Output | Kernel & Boot | Purpose |
| --- | --- | --- |
| `.#pc` | `linuxPackages_zen` signed UKI (`signed-zen.nix`) + GRUB fallback | Daily driver desktop |
| `.#pc-eac` | Prebuilt signed openSUSE kernel (`opensuse-flake/`) with lockdown + integrity LSM | Separate boot entry for kernel-enforced Easy Anti-Cheat games (e.g. Fortnite) |

## Highlights

- **Sessions & UI:** GDM with **Labwc** as the default session (Waybar, Rofi, Mako, Alacritty, `wlr` portal) and **COSMIC** enabled alongside it; themed with **Catppuccin Frappé** (Blue).
- **Hardware & GPU:** AMD CPU (`kvm-amd`, `Tdie` sensor patch) and Radeon RX 5600 XT (Navi 10) with LACT fan control, PowerPlay unlocked, and DPM pinned to `high` via udev to avoid Navi 10 clock-switch resets. Root on Btrfs subvolumes (`/`, `/home`, `/nix`) + zstd zram swap + NTFS game drives.
- **Networking & Split Tunnel:** Full-tunnel WireGuard (`windscribe-yvr`) with custom routing rule priorities, a `novpn` network namespace (`netns-novpn.service` + table `200`) to bypass the tunnel per app, Quad9 DNS via `systemd-resolved`, LAN-only SSH, and on-demand Tailscale.
- **Gaming, Media & Virtualization:** Steam, Lutris, Prism Launcher, `osu!lazer` (upstream AppImage flake input), WiVRn/WayVR, Sunshine (KMS capture + `uinput`), OBS Studio, PipeWire, Syncthing, LocalSend, and QEMU/KVM (`libvirtd` + `virt-manager` + `virtiofsd`).
- **Extra Flake Packages:** Zen Browser, Google Chrome Beta (`browser-previews`), Antigravity (`#pc`), Claude Desktop, Codex Desktop, and a custom AppImage wrapper for Equibop.

## Repository Layout

```text
.
├── flake.nix / flake.lock       # Flake inputs, overlays, and pc / pc-eac system outputs
├── configuration.nix            # Main system, desktop, networking, packages, and helper scripts
├── hardware-configuration.nix   # Machine-specific mounts (Btrfs + ESP) and kernel modules
├── signed-zen.nix               # Builds & signs a Zen kernel UKI with ukify + sbsign on rebuild
├── equibop.nix                  # Custom AppImage package for Equibop
├── sysinfo-prefer-tdie.patch    # Patches cosmic-ext-applet-sysinfo to prefer AMD Tdie temp
└── opensuse-flake/              # #pc-eac module
    ├── default.nix              # Switches kernel to signed openSUSE build + lockdown params
    ├── fortnite.nix             # Epic Games Launcher AppImage + easyanticheat_eos socket/service
    ├── install-entry.sh         # Stages kernel/initrd on /boot and pins GC profile
    └── opensuse/                # openSUSE kernel, certs, systemd-boot binary, and config
```

## Common Commands

### Rebuilding `#pc`

Helper scripts installed in `PATH` operate on `/etc/nixos` and auto-commit rebuilds:

```sh
sys-test      # Stage changes and run `nixos-rebuild test --flake .#pc`
sys-rebuild   # Stage, `nixos-rebuild switch --flake .#pc`, and commit timestamp
sys-update    # `nix flake update`, rebuild/switch `#pc`, and commit timestamp
```

Or manually from `/home/zeni/nixos`:

```sh
sudo nixos-rebuild switch --flake /home/zeni/nixos#pc
```

### Updating the `#pc-eac` Boot Entry

`#pc-eac` does not replace the active system profile; build it and install its boot entry onto `/boot` (also pins `/nix/var/nix/profiles/nixos-opensuse` against GC):

```sh
nix build /home/zeni/nixos#nixosConfigurations.pc-eac.config.system.build.toplevel
sudo bash /home/zeni/nixos/opensuse-flake/install-entry.sh "$(readlink -f ./result)"
```

### Day-to-Day Utilities

```sh
novpn <command>                  # Run an app outside the WireGuard tunnel (preserves Wayland/DBus env)
sudo systemctl start tailscaled  # Start Tailscale on demand (disabled at boot)
```

## Host Prerequisites (Not in Git)

- `/var/lib/nixos-zen-signing/{db.key,db.pem}` — Secure Boot signing key and certificate required by `signed-zen.nix`.
- `/etc/wireguard/windscribe-yvr.conf` — WireGuard configuration for `wg-quick-windscribe-yvr`.
- ESP with UUID `B52B-CA5C` mounted at `/boot` (verified by both `signed-zen.nix` and `opensuse-flake/install-entry.sh`).
