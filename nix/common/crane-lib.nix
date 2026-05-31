{
  lib,
  inputs,
  ...
}: {
  perSystem = {
    config,
    pkgs,
    ...
  }: {
    options.internal.craneLib = lib.mkOption {
      type = lib.types.attrs;
      internal = true;
      readOnly = true;
      default = ((inputs.crane.mkLib pkgs).overrideToolchain config.internal.rustToolchain).overrideScope (
        _final: _prev: {
          stdenvSelector = p: p.llvmPackages_latest.stdenv;
        }
      );
    };
  };
}
