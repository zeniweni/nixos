{ lib, pkgs, ... }:
let
  pname = "epic-games-launcher";
  version = "0.125.0+g9b596b0";
  src = pkgs.fetchurl {
    url = "https://content-download-egs.distro.on.epicgames.com/Builds/EGLv2/0.125.0%2Bg9b596b0/Linux/EpicGamesLauncher-x86_64.AppImage";
    hash = "sha256-cfPraPfDgITGYUvr0SQZfzKPlxby3+9tbVkAFdTF1FQ=";
  };

  appimageContents = pkgs.appimageTools.extract { inherit pname version src; };

  # Adapted from the nixus community packaging for the official Linux AppImage.
  launcher = pkgs.appimageTools.wrapType2 {
    inherit pname version src;
    # Needed by the launcher's downloaded Proton runtime.
    extraPkgs = p: [ p.python3 p.gnutls ];
    extraInstallCommands = ''
      install -Dm444 ${appimageContents}/epic-games-launcher.desktop \
        "$out/share/applications/epic-games-launcher.desktop"
      substituteInPlace "$out/share/applications/epic-games-launcher.desktop" \
        --replace-fail 'Exec=EpicGamesLauncher' 'Exec=epic-games-launcher'
      cp -r ${appimageContents}/usr/share/icons "$out/share/"
    '';
  };
in
{
  environment.systemPackages = [ launcher ];
  security.polkit.enable = true;
  security.polkit.enablePkexecWrapper = true;

  systemd.tmpfiles.rules = [
    "d /usr/local/bin 0755 root root -"
    "d /usr/lib/systemd/system/sockets.target.d 0755 root root -"
  ];

  systemd.sockets.easyanticheat_eos = {
    description = "Easy Anti-Cheat (Epic Online Services)";
    wantedBy = [ "sockets.target" ];
    socketConfig.ListenSequentialPacket = "@easyanticheat_eos";
  };
  systemd.services.easyanticheat_eos = {
    description = "Easy Anti-Cheat (Epic Online Services)";
    requires = [ "easyanticheat_eos.socket" ];
    startLimitIntervalSec = 10;
    startLimitBurst = 20;
    unitConfig.ConditionPathExists = "/usr/local/bin/easyanticheat_eos";
    environment = {
      EAC_MODE_SERVICE = "1";
      NIX_LD = "/run/current-system/sw/share/nix-ld/lib/ld.so";
      NIX_LD_LIBRARY_PATH = lib.makeLibraryPath [ pkgs.systemd pkgs.stdenv.cc.cc.lib ];
    };
    serviceConfig = {
      ExecStart = "/usr/local/bin/easyanticheat_eos";
      Type = "notify";
      NotifyAccess = "main";
      NonBlocking = true;
      TimeoutStartSec = 10;
    };
  };
}
