{
  lib,
  pkgs,
  inputs,
  ...
}: let
  novpnHost = "veth-novpn-host";
  novpnAddress = "10.200.0.2";
  novpnReplyMatch = "-m conntrack --ctstate ESTABLISHED,RELATED --ctdir REPLY --ctorigsrc ${novpnAddress}";
  sunbirdNovpn = pkgs.writeShellScriptBin "sunbird-novpn" ''
    exec ${pkgs.iproute2}/bin/ip netns exec novpn \
      ${pkgs.util-linux}/bin/runuser -u zeni -- \
      /home/zeni/.local/bin/sunbird-vaapi --normal-network
  '';
  novpn = pkgs.writeShellScriptBin "novpn" ''
    set -eu
    if [ "$#" -eq 0 ]; then
      echo "Usage: novpn COMMAND [ARG ...]" >&2
      exit 2
    fi
    if [ "$(${pkgs.coreutils}/bin/id -u)" -ne 0 ]; then
      exec /run/wrappers/bin/sudo /run/current-system/sw/bin/novpn "$@"
    fi
    exec ${pkgs.iproute2}/bin/ip netns exec novpn \
      ${pkgs.util-linux}/bin/runuser -u "''${SUDO_USER:?}" -- "$@"
  '';
in {
  security.sudo.extraConfig = ''
    Defaults!/run/current-system/sw/bin/novpn env_keep += "WAYLAND_DISPLAY DISPLAY DBUS_SESSION_BUS_ADDRESS XDG_RUNTIME_DIR"
    zeni ALL=(root) NOPASSWD: /run/current-system/sw/bin/novpn *
    Defaults!${sunbirdNovpn}/bin/sunbird-novpn env_keep += "WAYLAND_DISPLAY DISPLAY DBUS_SESSION_BUS_ADDRESS XDG_RUNTIME_DIR"
    zeni ALL=(root) NOPASSWD: ${sunbirdNovpn}/bin/sunbird-novpn ""
  '';
  imports = [
    ./hardware-configuration.nix
    ./boot.nix
    ({ pkgs, ... }:
    {
      programs.labwc.enable = true;
      security.pam.services.swaylock = {};
      xdg.portal.enable = true;
      xdg.portal.wlr.enable = true;
      xdg.portal.extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
      xdg.portal.config.labwc.default = [ "wlr" "gtk" ];
      xdg.portal.wlr.settings.screencast = {
        chooser_type = "dmenu";
        chooser_cmd = "${pkgs.rofi}/bin/rofi -dmenu -i -p 'Select a monitor'";
      };
      fonts.packages = [ pkgs.nerd-fonts.jetbrains-mono ];
      environment.systemPackages = with pkgs; [
        python3 waybar mako rofi alacritty swaybg swayidle swaylock hyprlock
        cliphist wl-clipboard grim slurp playerctl libnotify kdePackages.polkit-kde-agent-1
      ];
    })
  ];

  networking.hostName = "t490s";
  networking.networkmanager.enable = true;

  hardware.enableRedistributableFirmware = true;
  hardware.cpu.intel.updateMicrocode = lib.mkDefault true;
  hardware.graphics = {
    enable = true;
    enable32Bit = true;
    extraPackages = [pkgs.intel-media-driver];
    extraPackages32 = [pkgs.pkgsi686Linux.intel-media-driver];
  };

  # Switch battery and performance modes with powerprofilesctl.
  services.power-profiles-daemon.enable = true;
  services.thermald.enable = true;

  # ── Theming ─────────────────────────────────────────────────────────
  catppuccin = {
    enable = true;
    autoEnable = true;
    flavor = "frappe";
    accent = "blue";
    grub.enable = true;
  };

  # ── Locale ──────────────────────────────────────────────────────────
  time.timeZone = "America/Edmonton";
  i18n.defaultLocale = "en_CA.UTF-8";

  # ── Desktop (COSMIC) ──────────────────────────────────────────────
  services.xserver = {
    enable = true;
    xkb = {
      layout = "us";
      variant = "";
    };
  };
  services.displayManager.gdm.enable = true;
  services.desktopManager.cosmic.enable = true;
  services.fprintd = {
    enable = true;
    enablePam = false;
  };
  security.pam.services.cosmic-greeter.fprintAuth = true;
  programs.kdeconnect.enable = true;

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

  # QEMU / KVM guests
  virtualisation.libvirtd.enable = true;
  programs.virt-manager.enable = true;

  # Keep Tailscale installed without running tailscaled at boot.
  # When needed, start it with: sudo systemctl start tailscaled
  services.tailscale = {
    enable = true;
    openFirewall = true;
  };
  systemd.services.tailscaled.wantedBy = lib.mkForce [];
  networking.firewall.trustedInterfaces = ["tailscale0"];

  # Follow NetworkManager's IPv4 uplink even when a Tailscale exit node is active.
  networking.networkmanager.unmanaged = ["interface-name:${novpnHost}"];
  networking.nat = {
    enable = true;
    internalIPs = ["${novpnAddress}/32"];
  };
  environment.etc."netns/novpn/resolv.conf".text = "nameserver 9.9.9.9\n";
  environment.etc."netns/novpn/nsswitch.conf".text = ''
    passwd: files systemd
    group: files systemd
    shadow: files systemd
    hosts: files dns
    networks: files
    protocols: db files
    services: db files
    ethers: db files
    rpc: db files
  '';

  systemd.services.netns-novpn = {
    description = "Network namespace bypassing Tailscale routes";
    wantedBy = ["multi-user.target"];
    requires = ["firewall.service"];
    after = ["firewall.service"];
    path = with pkgs; [iproute2 procps];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = pkgs.writeShellScript "novpn-up" ''
        set -eu
        ip netns add novpn
        ip netns exec novpn sysctl -qw net.ipv6.conf.default.disable_ipv6=1 net.ipv6.conf.all.disable_ipv6=1
        ip -n novpn link set lo up
        ip link add "${novpnHost}" type veth peer name veth-novpn netns novpn
        ip -4 address add 10.200.0.1/30 dev "${novpnHost}"

        # Route both directions ahead of Tailscale's policy rules.
        ip -4 rule add priority 2500 to "${novpnAddress}/32" lookup main
        ip -4 rule add priority 2510 iif "${novpnHost}" lookup main
        ip -4 rule add priority 2520 iif "${novpnHost}" unreachable

        ip link set "${novpnHost}" up
        ip -n novpn -4 address add "${novpnAddress}/30" dev veth-novpn
        ip -n novpn link set veth-novpn up
        ip -n novpn -4 route add default via 10.200.0.1
      '';
      ExecStopPost = pkgs.writeShellScript "novpn-down" ''
        ip link del "${novpnHost}" 2>/dev/null || true
        ip -4 rule del priority 2520 iif "${novpnHost}" unreachable 2>/dev/null || true
        ip -4 rule del priority 2510 iif "${novpnHost}" lookup main 2>/dev/null || true
        ip -4 rule del priority 2500 to "${novpnAddress}/32" lookup main 2>/dev/null || true
        ip netns del novpn 2>/dev/null || true
      '';
    };
  };

  services.openssh = {
    enable = true;
    openFirewall = false;
    settings = {
      AllowUsers = ["zeni"];
      PermitRootLogin = "no";
      PasswordAuthentication = true;
      KbdInteractiveAuthentication = false;
    };
  };

  # Tailscale uses the trusted interface above. Allow TCP 22 from the home LAN
  # on the physical Wi-Fi and Ethernet interfaces.
  networking.firewall.extraCommands = ''
    # Direct replies can arrive on the uplink even when the reverse route
    # points to the exit node. Keep strict checking for other connections.
    iptables -w -t mangle -I nixos-fw-rpfilter ${novpnReplyMatch} -j RETURN
    iptables -w -t mangle -C FORWARD -i ${novpnHost} -o tailscale0 -j DROP 2>/dev/null ||
      iptables -w -t mangle -I FORWARD -i ${novpnHost} -o tailscale0 -j DROP
    iptables -w -t mangle -C FORWARD -o ${novpnHost} -j DROP 2>/dev/null ||
      iptables -w -t mangle -I FORWARD -o ${novpnHost} -j DROP
    iptables -w -t mangle -C FORWARD -o ${novpnHost} ${novpnReplyMatch} -j RETURN 2>/dev/null ||
      iptables -w -t mangle -I FORWARD -o ${novpnHost} ${novpnReplyMatch} -j RETURN

    iptables -w -A nixos-fw -i wlp0s20f3 -s 192.168.1.0/24 -p tcp --dport 22 -j nixos-fw-accept
    iptables -w -A nixos-fw -i enp0s31f6 -s 192.168.1.0/24 -p tcp --dport 22 -j nixos-fw-accept
  '';

  networking.firewall.extraStopCommands = ''
    iptables -w -t mangle -D FORWARD -i ${novpnHost} -o tailscale0 -j DROP 2>/dev/null || true
    iptables -w -t mangle -D FORWARD -o ${novpnHost} -j DROP 2>/dev/null || true
    iptables -w -t mangle -D FORWARD -o ${novpnHost} ${novpnReplyMatch} -j RETURN 2>/dev/null || true
  '';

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
    extraGroups = ["networkmanager" "wheel" "input" "uinput" "libvirtd"];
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
    enable = false;
    autoStart = false;
    openFirewall = true;
    capSysAdmin = true; # Needed for KMS/DRM display capture
  };

  # other stuff needed for Sunshine
  hardware.uinput.enable = true;

  # temporary
  # iOS USB connectivity
  services.usbmuxd.enable = true;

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
    sunbirdNovpn
    novpn

    # Chat (two Discord clients installed: pick one?)
    equibop
    (discord.override {
      withOpenASAR = true;
      withEquicord = true;
      equicord = pkgs.equicord.overrideAttrs (old: rec {
        version = "2026-11-24";
        src = pkgs.fetchFromGitHub {
          owner = "Equicord";
          repo = "Equicord";
          tag = version;
          hash = "sha256-ts0DuyuNRvWKQ30Jbr7f+ZrFVrnTmrW3iG89j3GzKJs=";
        };
        pnpmDeps = old.pnpmDeps.overrideAttrs {
          inherit version src;
          outputHash = "sha256-rFxPEG/BvWUnI+nu1IAZAJxye6MRkoOGS9Afj2ksRK0=";
        };
      });
    })
    signal-desktop
    fluffychat

    # Proton
    proton-pass
    protonmail-desktop
    proton-authenticator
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
    inputs.browser-previews.packages.${pkgs.stdenv.hostPlatform.system}.google-chrome-beta
    alacritty
    cider-2
    claude-code
    codex
    inputs.zen-browser.packages.${pkgs.stdenv.hostPlatform.system}.default
    renpy

    # Gaming
    steam-run
    lutris
    prismlauncher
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
    })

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
          libva
        ];
    })

    (writeShellScriptBin "sys-test" ''
      exec sudo nixos-rebuild test --flake /etc/nixos#t490s "$@"
    '')
    (writeShellScriptBin "sys-rebuild" ''
      exec sudo nixos-rebuild switch --flake /etc/nixos#t490s "$@"
    '')
    (writeShellScriptBin "sys-boot" ''
      exec sudo nixos-rebuild boot --flake /etc/nixos#t490s "$@"
    '')
    (writeShellScriptBin "sys-update" ''
      set -e
      sudo nix flake update --flake /etc/nixos
      exec sudo nixos-rebuild switch --flake /etc/nixos#t490s "$@"
    '')
  ];

  system.stateVersion = "26.05";
}
