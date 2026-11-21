{
  lib,
  fetchurl,
  appimageTools,
}: let
  pname = "equibop";
  version = "3.3.4";

  src = fetchurl {
    url = "https://github.com/Equicord/Equibop/releases/download/v${version}/Equibop-${version}.AppImage";
    hash = "sha256-8PGR7VV5M0fIpa3N0/2aQgzwmZ29AJGjqvg2+O7yx6c="; # Keep the valid sha256 you just found
  };

  appimageContents = appimageTools.extractType2 {inherit pname version src;};
in
  appimageTools.wrapType2 {
    inherit pname version src;

    extraInstallCommands = ''
      install -m 444 -D ${appimageContents}/equibop.desktop $out/share/applications/equibop.desktop
      if [ -f ${appimageContents}/equibop.png ]; then
        install -m 444 -D ${appimageContents}/equibop.png $out/share/icons/hicolor/512x512/apps/equibop.png
      fi
      substituteInPlace $out/share/applications/equibop.desktop \
        --replace-fail 'Exec=AppRun' 'Exec=${pname}'
    '';
  }
