# nixos

personal nixos flake for `pc` (`x86_64-linux`).

![desktop](./assets/desktop.png)

- **wm:** labwc (default) / cosmic — waybar, rofi, mako, alacritty
- **theme:** catppuccin frappé (blue)
- **gpu:** rx 5600 xt — lact + dpm pinned `high` so my gpu doesn't explode
- **net:** wireguard (`windscribe-yvr`), `novpn` netns bypass, tailscale on demand
- **kernels:** signed `zen` uki (`.#pc`) & signed opensuse w/ lockdown for eac (`.#pc-eac`)

## commands

```sh
sys-test                         # test .#pc
sys-rebuild                      # switch .#pc + auto-commit
sys-update                       # flake update + switch .#pc
novpn <cmd>                      # bypass wireguard
sudo systemctl start tailscaled  # tailscale on demand
```

**updating `#pc-eac`:**

```sh
nix build /home/zeni/nixos#nixosConfigurations.pc-eac.config.system.build.toplevel
sudo bash /home/zeni/nixos/opensuse-flake/install-entry.sh "$(readlink -f ./result)"
```

<details>
<summary>layout & host prerequisites</summary>

```text
.
├── flake.nix / flake.lock       # inputs, overlays, pc / pc-eac outputs
├── configuration.nix            # system, desktop, networking, packages, scripts
├── hardware-configuration.nix   # btrfs subvolumes, esp, kernel modules
├── signed-zen.nix               # ukify + sbsign for zen kernel
├── equibop.nix                  # equibop appimage wrapper
├── sysinfo-prefer-tdie.patch    # amd tdie temp patch for cosmic sysinfo
└── opensuse-flake/              # #pc-eac (opensuse kernel, fortnite/eac, install-entry.sh)
```

**not in git:**
- `/var/lib/nixos-zen-signing/{db.key,db.pem}` — secure boot keys
- `/etc/wireguard/windscribe-yvr.conf` — wireguard config
- esp `B52B-CA5C` mounted at `/boot`

</details>
