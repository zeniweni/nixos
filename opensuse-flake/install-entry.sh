#!/usr/bin/env bash
set -euo pipefail

if [[ $EUID != 0 || $# != 1 ]]; then
  echo "Usage: sudo bash install-entry.sh /nix/store/<openSUSE system>" >&2
  exit 1
fi

system=$1
if [[ ! $system =~ ^/nix/store/([a-z0-9]{32})-nixos-system-[^/]+$ ]]; then
  echo "Expected an absolute NixOS system store path." >&2
  exit 1
fi
generation=${BASH_REMATCH[1]}
kernel=$(readlink -f "$system/kernel")
if [[ $kernel != /nix/store/*-linux-opensuse-eac-*/bzImage ||
      ! -x $system/init || ! -s $system/initrd || ! -s $system/kernel-params ||
      ! -x $system/sw/bin/epic-games-launcher ||
      ! -f $system/etc/systemd/system/easyanticheat_eos.socket ]]; then
  echo "The build is missing the openSUSE kernel, initrd, launcher, or EAC socket." >&2
  exit 1
fi

esp=/boot
if [[ $(findmnt -nro UUID --mountpoint "$esp") != B52B-CA5C ]]; then
  echo "Expected EFI partition B52B-CA5C mounted at $esp." >&2
  exit 1
fi

exec 9>/run/lock/nixos-opensuse-entry.lock
flock 9

directory=/EFI/nixos-opensuse-managed
destination="$esp$directory"
entries="$esp/loader/entries"
mkdir -p "$destination" "$entries"
work=$(mktemp -d "$destination/.stage.XXXXXX")
trap 'rm -rf -- "$work"' EXIT

cp -- "$kernel" "$work/kernel.efi"
cp -- "$system/initrd" "$work/initrd"
cat >"$work/entry.conf" <<EOF
title NixOS (openSUSE, latest rebuild)
linux $directory/$generation-kernel.efi
initrd $directory/$generation-initrd
options init=$system/init $(cat "$system/kernel-params")
EOF

# Keep the system closure through garbage collection before publishing the entry.
nix-env --profile /nix/var/nix/profiles/nixos-opensuse --set "$system"
sync -f "$work"
mv -fT -- "$work/kernel.efi" "$destination/$generation-kernel.efi"
mv -fT -- "$work/initrd" "$destination/$generation-initrd"
sync -f "$destination"
mv -fT -- "$work/entry.conf" "$entries/nixos-opensuse-managed.conf"
sync -f "$entries"

for file in "$destination"/*-kernel.efi "$destination"/*-initrd; do
  name=${file##*/}
  if [[ $name =~ ^[a-z0-9]{32}-(kernel\.efi|initrd)$ && $name != "$generation"-* ]]; then
    rm -- "$file"
  fi
done

echo "Installed NixOS (openSUSE, latest rebuild)."
