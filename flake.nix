{
  description = "NixOS configuration (ThinkPad T490s)";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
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
    osu-appimage = {
      url = "https://github.com/ppy/osu/releases/latest/download/osu.AppImage";
      flake = false;
    };
  };

  outputs = {
    nixpkgs,
    catppuccin,
    ...
  } @ inputs: {
    nixosConfigurations.t490s = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      specialArgs = {inherit inputs;};
      modules = [
        catppuccin.nixosModules.catppuccin
        ./configuration.nix
        ({pkgs, ...}: {
          nixpkgs.overlays = [
            (final: prev: {equibop = final.callPackage ./equibop.nix {};})
          ];
          environment.systemPackages = [
            inputs.claude-desktop.packages.x86_64-linux.default
            inputs.codex-desktop.packages.x86_64-linux.default
            inputs.antigravity-nix.packages.x86_64-linux.default
          ];
        })
      ];
    };
  };
}
