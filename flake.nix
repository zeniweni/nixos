{
  description = "NixOS configuration (pc)";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    catppuccin.url = "github:catppuccin/nix";
  };

  outputs = { nixpkgs, catppuccin, ... }: {
    nixosConfigurations.pc = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        catppuccin.nixosModules.catppuccin
        ./configuration.nix   # already imports hardware-configuration.nix
      ];
    };
  };
}