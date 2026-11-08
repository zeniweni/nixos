{
  description = "NixOS configuration (pc)";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    catppuccin.url = "github:catppuccin/nix";
    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    claude-desktop.url = "github:aaddrick/claude-desktop-debian";
  };

  outputs = { nixpkgs, catppuccin, ... }@inputs: {
    nixosConfigurations.pc = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      specialArgs = { inherit inputs; };
      modules = [
        catppuccin.nixosModules.catppuccin
        ./configuration.nix
        {
          environment.systemPackages = [
            inputs.claude-desktop.packages.x86_64-linux.default
          ];
        }
      ];
    };
  };
}