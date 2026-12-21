# nixos

Personal NixOS flake configuration for my desktop. Two outputs: `pc` (signed Zen kernel) and `pc-eac` (openSUSE kernel entry for EAC games).

## Layout

| Path | Purpose |
| --- | --- |
| `flake.nix` / `flake.lock` | Inputs (nixpkgs unstable-small, catppuccin, zen-browser, etc.) and system definitions |
| `configuration.nix` | Main system configuration |
| `hardware-configuration.nix` | Generated hardware config (machine-specific) |
| `equibop.nix` | Custom package for Equibop (AppImage) |
| `signed-zen.nix` | Secure Boot–signed Zen kernel boot entry |
| `opensuse-flake/` | Extra boot entry using an openSUSE kernel (for EAC games) |
| `sysinfo-prefer-tdie.patch` | Local patch for sysinfo to prefer Tdie temperature |

## Usage

```sh
sudo nixos-rebuild switch --flake /home/zeni/nixos#pc   # apply
nix flake update                                        # update inputs
```

> Secure Boot signing keys are not stored in this repo.
