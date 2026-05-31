{
  inputs = {
    crane.url = "github:ipetkov/crane";
    fenix = {
      url = "github:nix-community/fenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
    flake-compat = {
      url = "github:NixOS/flake-compat";
      flake = false;
    };
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    systems.url = "github:ink-splatters/nix-systems";
  };

  nixConfig = {
    extra-substituters = [
      "https://nix-community.cachix.org"
    ];
    extra-trusted-public-keys = [
      "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
    ];
  };

  outputs = inputs @ {flake-parts, ...}:
    flake-parts.lib.mkFlake {inherit inputs;} (
      {lib, ...}: let
        systems = import inputs.systems;

        flakeModules.default = import ./nix/common;
      in {
        imports = [
          flakeModules.default
          flake-parts.flakeModules.partitions
        ];

        inherit systems;

        partitionedAttrs = {
          apps = "dev";
          checks = "dev";
          devShells = "dev";
          formatter = "dev";
        };
        partitions.dev = {
          # directory containing inputs-only flake.nix
          extraInputsFlake = ./nix/dev;
          module = {
            imports = [./nix/dev];
          };
        };
        # this won't be exported
        perSystem = {config, ...}: {
          options.internal.repoSrc = lib.mkOption {
            type = lib.types.path;
            internal = true;
            readOnly = true;
            default = builtins.path {
              path = ./.;
              name = "zoxide";
            };
          };

          config.packages.default = config.packages.zoxide;
        };
        flake = {
          inherit flakeModules;
        };
      }
    );
}
