{
  lib,
  pkgs,
  inputs,
  ...
}: let
  ntfsGameDrive = device: {
    inherit device;
    fsType = "ntfs-3g";
    options = [
      "defaults"
      "exec"
      "nofail"
      "uid=1000"
      "gid=1000"
      "fmask=0002"
      "dmask=0002"
      "windows_names"
    ];
  };
in {
  imports = [./hardware-configuration.nix];

  # ── Boot ────────────────────────────────────────────────────────────
  boot = {
    loader = {
      grub = {
        enable = true;
        device = "nodev";
        efiSupport = true;
        useOSProber = true;
      };
      efi.canTouchEfiVariables = true;
    };
    kernelPackages = pkgs.linuxPackages_zen;
    supportedFilesystems = ["ntfs"];
    kernelParams = [
      # Unlock all PowerPlay features (required for LACT fan/clock control)
      "amdgpu.ppfeaturemask=0xffffffff"
      # 0 = retry faults enabled; workaround for page faults after GPU resets
      "amdgpu.noretry=0"
    ];
  };

  # ── GPU (AMD Navi 10 / RX 5600 XT) ──────────────────────────────────
  services.xserver.videoDrivers = ["amdgpu"];
  hardware.graphics = {
    enable = true;
    enable32Bit = true;
    # VAAPI comes from Mesa. If OBS loses its VAAPI encoder, re-add:
    # extraPackages = with pkgs; [ libva-vdpau-driver libvdpau-va-gl ];
  };
  services.lact.enable = true; # custom fan curve (stock curve overheats)

  # Pins GPU clocks to max. Workaround for Navi 10 clock-switch glitches
  # (framebuffer/cursor corruption, kicked back to login). DO NOT REMOVE
  # unless the kernel/Mesa fix is confirmed.
  services.udev.extraRules = ''
    KERNEL=="card[0-9]*", SUBSYSTEM=="drm", DRIVERS=="amdgpu", ATTR{device/power_dpm_force_performance_level}="high"
  '';

  # ── Theming ─────────────────────────────────────────────────────────
  catppuccin = {
    enable = true;
    autoEnable = true;
    flavor = "frappe";
    accent = "blue";
    grub.enable = true;
    sddm.enable = false;
  };

  # ── Locale ──────────────────────────────────────────────────────────
  time.timeZone = "America/Edmonton";
  i18n.defaultLocale = "en_CA.UTF-8";

  # ── Desktop (Plasma 6) ──────────────────────────────────────────────
  services.xserver = {
    enable = true;
    xkb = {
      layout = "us";
      variant = "";
    };
  };
  services.displayManager.sddm.enable = true;
  services.desktopManager.plasma6.enable = true;
  programs.kdeconnect.enable = true;

  # Secret Service: this competes with KWallet. Left as-is since I don't know
  # which your apps use. If Signal/Proton apps work fine, try removing it.
  services.gnome.gnome-keyring.enable = false;

  fonts.packages = with pkgs; [
    nerd-fonts.jetbrains-mono
    nerd-fonts.meslo-lg
  ];

  # ── Audio / Bluetooth / Printing ────────────────────────────────────
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };
  hardware.bluetooth.enable = true;

  services.printing = {
    enable = true;
    drivers = with pkgs; [gutenprint cups-bjnp cnijfilter2];
  };
  hardware.sane = {
    enable = true;
    openFirewall = true;
  };
  services.avahi = {
    enable = true;
    nssmdns4 = true;
    openFirewall = true;
  };

  # ── Networking ──────────────────────────────────────────────────────
  networking.networkmanager = {
    enable = true;
    dns = lib.mkForce "none";
    settings.connection = {
      "ipv4.ignore-auto-dns" = true;
      "ipv6.ignore-auto-dns" = true;
    };
  };
  # Since DHCP DNS is ignored, set servers explicitly (previously none were set).
  networking.nameservers = ["9.9.9.9" "149.112.112.112"];
  services.resolved = {
    enable = true;
    dnssec = "false";
    settings.Resolve.StaleRetentionSec = "86400";
  };

  networking.hostName = "pc";
  services.tailscale = {
    enable = true;
    openFirewall = true;
  };
  networking.firewall.trustedInterfaces = ["tailscale0"];

  # SSH only over Tailscale, keys only.
  # !! Add a key BEFORE rebuilding or you lock yourself out of SSH:
  # users.users.zeni.openssh.authorizedKeys.keys = [ "ssh-ed25519 AAAA..." ];
  services.openssh = {
    enable = true;
    openFirewall = false;
    settings.PasswordAuthentication = false;
  };

  # ── Gaming / VR ─────────────────────────────────────────────────────
  programs.steam = {
    enable = true;
    remotePlay.openFirewall = true;
    dedicatedServer.openFirewall = true;
  };
  programs.gamescope.enable = true;
  programs.gamemode.enable = true;
  services.wivrn = {
    enable = true;
    openFirewall = true;
  };

  # ── Performance / memory ────────────────────────────────────────────
  powerManagement.cpuFreqGovernor = "performance";
  zramSwap = {
    enable = true;
    algorithm = "zstd";
    memoryPercent = 50;
  };
  security.pam.loginLimits = [
    {
      domain = "@wheel";
      item = "rtprio";
      type = "-";
      value = "99";
    }
  ];

  # ── Storage ─────────────────────────────────────────────────────────
  fileSystems."/run/media/zeni/Games" = ntfsGameDrive "/dev/disk/by-uuid/4234549134548A35";
  fileSystems."/run/media/zeni/More_Games" = ntfsGameDrive "/dev/disk/by-uuid/268A8B0839A3D291";
  # ── Shell / user ────────────────────────────────────────────────────
  programs.zsh = {
    enable = true;
    enableCompletion = true;
    autosuggestions.enable = true;
    syntaxHighlighting.enable = true;
    promptInit = "source ${pkgs.zsh-powerlevel10k}/share/zsh-powerlevel10k/powerlevel10k.zsh-theme";
    ohMyZsh = {
      enable = true;
      plugins = ["git" "sudo"]; # no theme: powerlevel10k handles the prompt
    };
  };
  users.defaultUserShell = pkgs.zsh;

  users.users.zeni = {
    isNormalUser = true;
    description = "zeni";
    extraGroups = ["networkmanager" "wheel" "input" "uinput"];
    packages = with pkgs; [kdePackages.kate];
  };

  # ── Nix ─────────────────────────────────────────────────────────────
  nixpkgs.config.allowUnfree = true;
  nix.settings = {
    experimental-features = ["nix-command" "flakes"];
    auto-optimise-store = true;
  };
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 7d";
  };

  # ── Browser ─────────────────────────────────────────────────────────
  # Check names at about:policies after rebuilding.
  programs.firefox = {
    enable = false;
    policies = {
      DisableTelemetry = true;
      DisableFirefoxStudies = true;
      DontCheckDefaultBrowser = true;
      OfferToSaveLogins = false; # you use Proton Pass
      FirefoxSuggest = {
        WebSuggestions = false;
        SponsoredSuggestions = false;
        ImproveSuggest = false;
      };
      UserMessaging = {
        # the "save the internet" nagging
        ExtensionRecommendations = false;
        FeatureRecommendations = false;
        MoreFromMozilla = false;
        SkipOnboarding = true;
        UrlbarInterventions = false;
        WhatsNew = false;
      };
    };
  };

  services.flatpak.enable = true;

  # syncthing
  services.syncthing = {
    enable = true;
    user = "zeni";
    dataDir = "/home/zeni/syncthing"; # Default folder location for new shares
    configDir = "/home/zeni/.config/syncthing";
    openDefaultPorts = true;
  };

  # localsend
  programs.localsend.enable = true;
  programs.localsend.openFirewall = true;

  # Sunshine configuration
  services.sunshine = {
    enable = true;
    autoStart = true;
    openFirewall = true;
    capSysAdmin = true; # Needed for KMS/DRM display capture
  };

  # other stuff needed for Sunshine
  hardware.uinput.enable = true;

  programs.nix-ld = {
    enable = true;
    libraries = with pkgs; [
      stdenv.cc.cc
      zlib
      fuse
      glib
      libx11
      libxcursor
      libxi
      libxrandr
      libglvnd
    ];
  };

  # ── Packages ────────────────────────────────────────────────────────
  environment.systemPackages = with pkgs; [
    # CLI / system
    vim
    git
    wget
    curl
    ntfs3g
    pciutils
    fastfetch
    hyfetch
    htop
    btop
    wl-clipboard
    xdg-utils
    libnotify
    nixd
    alejandra

    # Chat (two Discord clients installed: pick one?)
    equibop
    (discord.override {
      withOpenASAR = false;
      withEquicord = false;
    })
    signal-desktop
    fluffychat

    # Proton
    proton-pass
    protonmail-desktop
    proton-authenticator
    proton-vpn

    # Media / creative / dev
    obs-studio
    krita
    vlc
    audacity
    kdePackages.kdenlive
    upscayl
    pear-desktop
    feishin
    easyeffects
    vscode
    zed-editor
    alacritty
    cider-2
    claude-code
    inputs.zen-browser.packages.${pkgs.stdenv.hostPlatform.system}.default

    # Gaming / VR
    lutris
    prismlauncher
    wayvr
    (pkgs.osu-lazer-bin.overrideAttrs (oldAttrs: {
      version = "latest";
      src = inputs.osu-appimage;
    }))
    (steam.override {
      extraPkgs = p:
        with p; [
          nspr
          nss
          atk
          at-spi2-atk
          at-spi2-core
          libxcomposite
        ];
    }).run
    (appimage-run.override {
      extraPkgs = pkgs:
        with pkgs; [
          webkitgtk_4_1
          libsoup_3
          gtk3
          glib-networking
          gsettings-desktop-schemas
          libsecret
          udev
        ];
    })

    # Helper scripts (unchanged)
    (writeShellScriptBin "sys-test" ''
      set -e
      cd /etc/nixos
      echo "Staging Git changes in /etc/nixos..."
      sudo git add .
      echo "Testing NixOS configuration..."
      sudo nixos-rebuild test --flake .#pc
    '')
    (writeShellScriptBin "sys-rebuild" ''
      set -e
      cd /etc/nixos
      echo "Staging Git changes in /etc/nixos..."
      sudo git add .
      echo "Rebuilding and switching NixOS system..."
      sudo nixos-rebuild switch --flake .#pc
      echo "Committing changes to Git to keep tree clean..."
      sudo git commit -m "Rebuild: $(date +'%Y-%m-%d %H:%M')" || true
    '')
    (writeShellScriptBin "sys-update" ''
      set -e
      cd /etc/nixos
      echo "Updating Flake inputs..."
      sudo nix flake update
      sudo git add .
      echo "Rebuilding system with updated packages..."
      sudo nixos-rebuild switch --flake .#pc
      sudo git commit -m "System update: $(date +'%Y-%m-%d %H:%M')" || true
      echo "System successfully updated!"
    '')
  ];

  system.stateVersion = "26.05";
}
