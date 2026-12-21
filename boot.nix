{ lib, pkgs, ... }: {
  boot.kernelPackages = pkgs.linuxPackages_zen;

  boot.kernelPatches = [{
    name = "keyboard-backlight-notifications";
    patch = null;
    structuredExtraConfig.LEDS_BRIGHTNESS_HW_CHANGED = lib.kernel.yes;
  } {
    name = "disable-unused-hardware-support";
    patch = null;
    structuredExtraConfig = with lib.kernel; {
      COMEDI = no;
      CAN = no;
      INFINIBAND = lib.mkForce no;
      HAMRADIO = option no; # Removed upstream in Linux 7.1.
      FDDI = no;

      # Graphics and compute accelerators outside the ThinkPad's i915 setup.
      DRM_AMDGPU = no;
      DRM_NOUVEAU = no;
      DRM_XE = no;
      DRM_ACCEL = lib.mkForce no;

      # USB digital TV tuners.
      DVB_USB = no;
      DVB_USB_V2 = no;

      # Wi-Fi vendors other than the built-in Intel adapter.
      WLAN_VENDOR_REALTEK = no;
      WLAN_VENDOR_MEDIATEK = no;
      WLAN_VENDOR_ATH = no;
      WLAN_VENDOR_BROADCOM = no;

      # Enterprise RAID, SAS, and Fibre Channel controllers.
      MEGARAID_SAS = no;
      SCSI_MPT2SAS = no; # Legacy option selects MPT3SAS.
      SCSI_MPT3SAS = no;
      SCSI_QLA_FC = no;
      SCSI_LPFC = no;
    } // lib.genAttrs [
      # Nixpkgs defaults for options hidden by the disabled parent drivers.
      "INFINIBAND_IPOIB"
      "INFINIBAND_IPOIB_CM"
      "DRM_AMDGPU_CIK"
      "DRM_AMDGPU_SI"
      "DRM_AMDGPU_USERPTR"
      "DRM_AMD_ACP"
      "DRM_AMD_DC_FP"
      "DRM_AMD_DC_SI"
      "DRM_AMD_ISP"
      "DRM_AMD_SECURE_DISPLAY"
      "DRM_NOUVEAU_SVM"
      "HSA_AMD"
      "HSA_AMD_P2P"
      "RTW88"
      "RTW88_8822BE"
      "RTW88_8822CE"
    ] (_: lib.mkForce unset);
  }];

  boot.loader = {
    grub = {
      enable = true;
      efiSupport = true;
      devices = [ "nodev" ];
    };
    efi = {
      efiSysMountPoint = "/boot";
      canTouchEfiVariables = true;
    };
  };
}
