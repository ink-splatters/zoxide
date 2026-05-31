{lib, ...}: {
  perSystem = {config, ...}: let
    inherit (config.internal) craneLib commonArgs;
  in {
    options.internal = {
      cargoArtifacts = lib.mkOption {
        type = lib.types.package;
        internal = true;
        readOnly = true;
        default = craneLib.buildDepsOnly (
          commonArgs
          // {
            pname = "zoxide";
            cargoCheckExtraArgs = "--all-targets --all-features";
          }
        );
      };
    };
  };
}
