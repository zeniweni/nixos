{
  description = "NixOS configuration (pc)";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable-small";
    catppuccin.url = "github:catppuccin/nix";
    browser-previews = {
      url = "github:nix-community/browser-previews";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    claude-desktop.url = "github:aaddrick/claude-desktop-debian";
    codex-desktop = {
      url = "github:ilysenko/codex-desktop-linux";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    antigravity-nix = {
      url = "github:jacopone/antigravity-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    vice = {
      url = "github:splitshotz/Vice";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    spicetify-nix = {
      url = "github:Gerg-L/spicetify-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    osu-appimage = {
      url = "https://github.com/ppy/osu/releases/latest/download/osu.AppImage";
      flake = false;
    };
  };

  outputs = {
    nixpkgs,
    catppuccin,
    ...
  } @ inputs: let
    mkSystem = extraModules: nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      specialArgs = {inherit inputs;};
      modules = [
        catppuccin.nixosModules.catppuccin
        inputs.vice.nixosModules.default
        inputs.spicetify-nix.nixosModules.default
        ./configuration.nix
      ] ++ extraModules ++ [
        ({pkgs, ...}: {
          services.vice.enable = true;

          nixpkgs.overlays = [
            (final: prev: {
              equibop = final.callPackage ./equibop.nix {};
            })
          ];

          environment.systemPackages = [
            inputs.claude-desktop.packages.x86_64-linux.default
            inputs.codex-desktop.packages.x86_64-linux.default
            (pkgs.osu-lazer-bin.overrideAttrs (oldAttrs: {
              version = "latest";
              src = inputs.osu-appimage;
            }))
            inputs.antigravity-nix.packages.x86_64-linux.default
          ];
        })
      ];
    };
  in {
    nixosConfigurations.pc = mkSystem [./signed-zen.nix];
    nixosConfigurations.pc-eac = mkSystem [./opensuse-flake];
  };
}
