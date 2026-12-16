{
  lib,
  pkgs,
  inputs,
  ...
}: let
  wireguardRoutePriority = interface: ''
    # Keep novpn's rules (10 and 20) first and check LAN routes before the tunnel.
    ip=${pkgs.iproute2}/bin/ip
    mark=$(${pkgs.wireguard-tools}/bin/wg show ${interface} fwmark)
    table=$((mark))
    "$ip" -4 rule del lookup main suppress_prefixlength 0
    "$ip" -4 rule add priority 100 lookup main suppress_prefixlength 0
    "$ip" -4 rule del not fwmark "$mark" lookup "$table"
    "$ip" -4 rule add priority 101 not fwmark "$mark" lookup "$table"
  '';
  refreshNovpnRoutes = pkgs.writeShellScript "refresh-novpn-routes" ''
    set -efu
    export PATH=${lib.makeBinPath [pkgs.iproute2]}:$PATH
    routes=$(ip -4 route show table main dev enp8s0)
    ip -4 route flush table 200 2>/dev/null || true

    # Install directly connected routes before routes that use a gateway.
    for pass in direct gateway; do
      while read -r route; do
        [ -n "$route" ] || continue
        case " $route " in
          *" via "*) kind=gateway ;;
          *) kind=direct ;;
        esac
        [ "$kind" = "$pass" ] || continue
        # The wired gateway may have no connected route in the main table.
        if [ "$kind" = gateway ]; then
          read -r _ via gateway _ <<< "$route"
          if [ "$via" = via ]; then
            ip -4 route replace "$gateway/32" dev enp8s0 scope link table 200
          fi
        fi
        ip -4 route replace $route dev enp8s0 table 200
      done <<< "$routes"
    done
  '';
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
  # KDE
  services.displayManager.sddm.enable = false;
  services.desktopManager.plasma6.enable = false;
  programs.kdeconnect.enable = true;

  services.displayManager.gdm.enable = true;
  services.desktopManager.cosmic.enable = true;

  programs.labwc.enable = true;
  services.displayManager.defaultSession = "labwc";
  security.pam.services.swaylock = {};
  xdg.portal.config.labwc.default = ["wlr" "gtk"];
  xdg.portal.wlr.settings.screencast.chooser_type = "dmenu";
  xdg.portal.wlr.settings.screencast.chooser_cmd = "${pkgs.rofi}/bin/rofi -dmenu -i -p 'Select a monitor'";

  # Secret Service: this competes with KWallet. Left as-is since I don't know
  # which your apps use. If Signal/Proton apps work fine, try removing it.
  services.gnome.gnome-keyring.enable = true;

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
  networking.nameservers = ["9.9.9.9" "149.112.112.112"];
  services.resolved = {
    enable = true;
    settings.Resolve = {
      DNSSEC = "false";
      StaleRetentionSec = "86400";
    };
  };

  networking.hostName = "pc";

  services.openssh = {
    enable = true;
    openFirewall = false;
    settings = {
      AllowUsers = ["zeni"];
      PermitRootLogin = "no";
      PasswordAuthentication = true;
    };
  };
  networking.firewall.interfaces.enp8s0.allowedTCPPorts = [22];

  # Keep Tailscale installed without running tailscaled at boot.
  # When needed, start it with: sudo systemctl start tailscaled
  services.tailscale = {
    enable = true;
    openFirewall = true;
  };
  systemd.services.tailscaled.wantedBy = lib.mkForce [];
  networking.firewall.trustedInterfaces = ["tailscale0"];

  # Proton VPN native WireGuard (manual toggle: sudo systemctl start wg-quick-proton-wg-yvr)
  networking.wg-quick.interfaces.proton-wg-yvr = {
    autostart = true;
    address = ["10.2.0.2/32"];
    dns = ["192.168.1.202"];
    privateKeyFile = "/etc/wireguard/protonvan.key";
    mtu = 1420;
    peers = [
      {
        publicKey = "/au00CCs+5nKtECW1UbKzZogbiUGouQGfBsJDDw1U1U=";
        allowedIPs = ["0.0.0.0/0" "::/0"];
        endpoint = "89.222.98.35:51820";
        persistentKeepalive = 25;
      }
    ];
    postUp = wireguardRoutePriority "proton-wg-yvr";
  };

  networking.wg-quick.interfaces.windscribe-yvr = {
    autostart = false;
    configFile = "/etc/wireguard/windscribe-yvr.conf";
  };
  systemd.services.wg-quick-windscribe-yvr = {
    postStart = wireguardRoutePriority "windscribe-yvr";
    conflicts = ["wg-quick-proton-wg-yvr.service"];
    after = ["wg-quick-proton-wg-yvr.service"];
  };

  # Required so full-tunnel wg-quick replies aren't dropped by strict rpfilter
  networking.firewall.checkReversePath = "loose";

  # "novpn" split-tunnel namespace
  environment.etc."netns/novpn/resolv.conf".text = "nameserver 9.9.9.9\n";
  environment.etc."netns/novpn/nsswitch.conf".text = ''
    passwd:    files systemd
    group:     files systemd
    shadow:    files
    hosts:     files dns myhostname
    networks:  files
    protocols: db files
    services:  db files
    ethers:    db files
    rpc:       db files
  '';

  networking.networkmanager.dispatcherScripts = [
    {
      type = "basic";
      source = pkgs.writeShellScript "novpn-table200" ''
        [ "$1" = "enp8s0" ] || exit 0
        case "$2" in
          up|dhcp4-change) ;;
          *) exit 0 ;;
        esac
        exec ${refreshNovpnRoutes}
      '';
    }
  ];

  systemd.services.netns-novpn = {
    description = "Network namespace bypassing WireGuard";
    after = ["network-online.target" "wg-quick-proton-wg-yvr.service"];
    wants = ["network-online.target"];
    wantedBy = ["multi-user.target"];
    path = with pkgs; [iproute2 iptables procps];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = pkgs.writeShellScript "novpn-up" ''
        set -e
        ip netns del novpn 2>/dev/null || true
        ip link del veth-host 2>/dev/null || true

        ip netns add novpn
        ip -n novpn link set lo up
        ip netns exec novpn sysctl -w net.ipv6.conf.all.disable_ipv6=1 >/dev/null

        ip link add veth-host type veth peer name veth-novpn
        ip link set veth-novpn netns novpn
        ip addr add 10.200.0.1/24 dev veth-host
        ip link set veth-host up
        ip -n novpn addr add 10.200.0.2/24 dev veth-novpn
        ip -n novpn link set veth-novpn up
        ip -n novpn route add default via 10.200.0.1

        ${refreshNovpnRoutes}

        ip rule del iif veth-host lookup 200 priority 10 2>/dev/null || true
        ip rule add iif veth-host lookup 200 priority 10

        # NEW: Prevent WireGuard from intercepting return traffic
        ip rule del to 10.200.0.0/24 lookup main priority 20 2>/dev/null || true
        ip rule add to 10.200.0.0/24 lookup main priority 20

        sysctl -w net.ipv4.ip_forward=1 >/dev/null
        iptables -t nat -C POSTROUTING -s 10.200.0.0/24 ! -o veth-host -j MASQUERADE 2>/dev/null || \
          iptables -t nat -A POSTROUTING -s 10.200.0.0/24 ! -o veth-host -j MASQUERADE
      '';
      ExecStop = pkgs.writeShellScript "novpn-down" ''
        iptables -t nat -D POSTROUTING -s 10.200.0.0/24 ! -o veth-host -j MASQUERADE 2>/dev/null || true
        ip rule del iif veth-host lookup 200 priority 10 2>/dev/null || true

        # NEW: Clean up the return traffic rule
        ip rule del to 10.200.0.0/24 lookup main priority 20 2>/dev/null || true

        ip route flush table 200 2>/dev/null || true
        ip link del veth-host 2>/dev/null || true
        ip netns del novpn 2>/dev/null || true
      '';
    };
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

  security.sudo.extraRules = [
    # delete if you won't use novpn
    {
      users = ["zeni"];
      commands = [
        {
          command = "/run/current-system/sw/bin/novpn";
          options = ["NOPASSWD" "SETENV"];
        }
      ];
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
    enable = true;
    autoStart = true;
    openFirewall = true;
    capSysAdmin = true; # Needed for KMS/DRM display capture
  };

  # other stuff needed for Sunshine
  hardware.uinput.enable = true;

  # temporary
  # iOS USB connectivity
  services.usbmuxd.enable = true;
  # VM
  virtualisation.libvirtd = {
    enable = true;
    qemu = {
      package = pkgs.qemu_kvm;
      vhostUserPackages = [pkgs.virtiofsd];
    };
  };

  programs.virt-manager.enable = true;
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
    # Labwc session
    waybar
    mako
    rofi
    alacritty
    swaybg
    swayidle
    swaylock
    wlr-randr
    cliphist
    grim
    slurp
    playerctl
    kdePackages.polkit-kde-agent-1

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
    (cosmic-ext-applet-sysinfo.overrideAttrs (old: {
      patches = (old.patches or []) ++ [./sysinfo-prefer-tdie.patch];
    }))
    fluffychat

    # Proton
    proton-pass
    protonmail-desktop
    proton-authenticator
    proton-vpn # kind of useless right now; still okay for picking different locations
    (pkgs.writeShellScriptBin "novpn" ''
      if [ "$(id -u)" -ne 0 ]; then
        exec sudo --preserve-env=WAYLAND_DISPLAY,DISPLAY,DBUS_SESSION_BUS_ADDRESS,XDG_RUNTIME_DIR "$0" "$@"
      fi
      REAL_USER="''${SUDO_USER:-zeni}"
      exec ip netns exec novpn sudo -u "$REAL_USER" \
        --preserve-env=WAYLAND_DISPLAY,DISPLAY,DBUS_SESSION_BUS_ADDRESS \
        env XDG_RUNTIME_DIR="/run/user/$(id -u "$REAL_USER")" \
        "$@"
    '')

    # Media / creative / dev
    gh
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
    renpy

    # Gaming / VR
    steam-run
    lutris
    prismlauncher
    wivrn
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
          (lib.hiPrio (writeShellScriptBin "xdg-open" ''
            exec /home/zeni/.local/lib/sunbird-fix/xdg-open "$@"
          ''))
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
