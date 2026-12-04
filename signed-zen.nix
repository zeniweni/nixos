{
  config,
  lib,
  pkgs,
  ...
}: let
  esp = config.boot.loader.efi.efiSysMountPoint;
  installSignedZen = pkgs.writeShellApplication {
    name = "install-signed-zen";
    runtimeInputs = [pkgs.coreutils pkgs.sbsigntool pkgs.systemdUkify];
    text = ''
      system="$1"
      esp="$2"
      keys="$3"
      dest="$esp/EFI/nixos-zen-managed"
      entries="$esp/loader/entries"

      if [ ! -s "$keys/db.key" ] || [ ! -s "$keys/db.pem" ]; then
        echo "Signed Zen: missing signing key or certificate in $keys" >&2
        exit 1
      fi

      mkdir -p "$dest" "$entries"
      work=$(mktemp -d "$dest/.build.XXXXXX")
      trap 'rm -rf -- "$work"' EXIT

      printf '[UKI]\n' > "$work/ukify.conf"
      ukify --config="$work/ukify.conf" build \
        --linux="$system/kernel" \
        --initrd="$system/initrd" \
        --cmdline="init=$system/init $(cat "$system/kernel-params")" \
        --output="$work/unsigned.efi"
      sbsign --key "$keys/db.key" --cert "$keys/db.pem" \
        --output "$work/zen.efi" "$work/unsigned.efi"
      sbverify --cert "$keys/db.pem" "$work/zen.efi"

      printf 'title NixOS (Zen, latest rebuild)\nefi /EFI/nixos-zen-managed/zen.efi\n' \
        > "$work/entry.conf"
      sync -f "$work/zen.efi"
      mv -fT "$work/zen.efi" "$dest/zen.efi"
      mv -fT "$work/entry.conf" "$entries/nixos-zen-managed.conf"
      sync -f "$esp"
    '';
  };
in {
  assertions = [
    {
      assertion = config.boot.initrd.secrets == {};
      message = "Signed Zen uses the EFI partition and does not support initrd secrets.";
    }
  ];

  # Keep refreshing the existing GRUB fallback without letting grub-install reorder UEFI entries.
  boot.loader.efi.canTouchEfiVariables = lib.mkForce false;
  boot.loader.grub.extraInstallCommands = ''
    if [ "$( ${pkgs.util-linux}/bin/findmnt -nro UUID --mountpoint ${lib.escapeShellArg esp})" != B52B-CA5C ]; then
      echo "Signed Zen: expected EFI partition B52B-CA5C at ${esp}" >&2
      exit 1
    fi
    ${lib.getExe installSignedZen} "$1" ${lib.escapeShellArg esp} /var/lib/nixos-zen-signing
  '';

  system.build.installSignedZen = installSignedZen;
}
