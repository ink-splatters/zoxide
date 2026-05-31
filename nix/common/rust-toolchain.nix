{lib, ...}: {
  perSystem = {inputs', ...}: let
    fenix = inputs'.fenix.packages;
  in {
    options.internal = {
      rustDevToolchain = lib.mkOption {
        type = lib.types.package;
        internal = true;
        readOnly = true;
        default = fenix.latest.withComponents [
          "cargo"
          "clippy"
          "rust-analyzer"
          "rust-src"
          "rustc"
          "rustfmt"
          "rust-std"
        ];
      };

      rustToolchain = lib.mkOption {
        type = lib.types.package;
        internal = true;
        readOnly = true;
        default = fenix.latest.withComponents [
          "cargo"
          "clippy"
          "rustc"
          "rustfmt"
          "rust-std"
        ];
      };
    };
  };
}
