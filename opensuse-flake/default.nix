{config, lib, pkgs, ...}: let
  sources = import ./opensuse/sources.nix;
  misc = pkgs.callPackage ./opensuse/misc.nix {inherit sources;};
  kernel = pkgs.callPackage ./opensuse/kernel.nix {
    inherit sources;
    inherit (misc) opensuseCA;
    kmps = [];
    kernelPatches = [];
  };
in {
  imports = [./fortnite.nix];

  assertions = [
    {
      assertion = config.boot.initrd.secrets == {};
      message = "The openSUSE entry uses an initrd on the EFI partition and does not support initrd secrets.";
    }
  ];

  system.nixos.tags = ["eac"];
  boot.loader.grub.enable = lib.mkForce false;
  boot.loader.efi.canTouchEfiVariables = lib.mkForce false;
  boot.kernelPackages = lib.mkForce (pkgs.linuxPackagesFor kernel);
  # The prebuilt kernel does not provide the source needed by cpupower.
  powerManagement.cpuFreqGovernor = lib.mkForce null;

  boot.extraModulePackages = lib.mkForce [];
  boot.kernelPatches = lib.mkForce [];
  boot.kernelParams = [
    "lockdown=integrity"
    "iommu.passthrough=0"
    "intel_iommu=on"
    "module.sig_enforce=1"
    "sysctl.kernel.kexec_load_disabled=1"
  ];
  security.lsm = ["lockdown" "integrity"];

  system.build.eacSignedLoader = misc.opensuseSystemdBoot;
}
