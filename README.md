# nixos (`t490s`)

personal nixos flake for my thinkpad t490s (`x86_64-linux`, `nixos-unstable`). my desktop config lives on `master`.
screenshot will be added eventually. im just too eepy 💤

- **wm:** labwc (default) / cosmic — waybar, rofi, mako, alacritty
- **theme:** catppuccin frappé (blue)
- **browser:** chrome beta (`browser-previews`)
- **hardware:** intel hw accel + microcode
- **power:** power-profiles-daemon + thermald (since my battery is degraded + overheats), 50% zstd zram
- **boot:** uefi grub + custom `zen` kernel (keyboard backlight notifications, some unused drivers were stripped but it didn't really do anything)
- **net:** laptop networking with tailscale + `novpn` bypass

## commands

```sh
sys-test                                   # test .#t490s
sys-rebuild                                # switch .#t490s
sys-boot                                   # apply on next boot
sys-update                                 # flake update + switch
novpn <cmd>                                # bypass vpn
powerprofilesctl set power-saver # power mode
powerprofilesctl set balanced # power mode
```
