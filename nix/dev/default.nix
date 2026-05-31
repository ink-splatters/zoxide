{
  inputs,
  lib,
  ...
}: {
  imports = [
    inputs.git-hooks.flakeModule
    ./checks.nix
    ./formatter.nix
    ./pre-commit.nix
    ./shell.nix
  ];

  perSystem = {
    config,
    pkgs,
    ...
  }: {
    options.internal.cargoUdeps = lib.mkOption {
      type = lib.types.package;
      internal = true;
      readOnly = true;
      default = pkgs.cargo-udeps.override {
        rustPlatform = pkgs.makeRustPlatform {
          cargo = config.internal.rustToolchain;
          rustc = config.internal.rustToolchain;
        };
      };
    };
  };
}
