{
  perSystem = {config, ...}: let
    inherit
      (config.internal)
      cargoUdeps
      craneLib
      commonArgs
      testArgs
      cargoSrc
      cargoArtifacts
      ;

    cargoUdepsCheck = {
      cargoArtifacts,
      cargoExtraArgs ? "",
      cargoUdepsExtraArgs ? "",
      ...
    } @ origArgs: let
      args = builtins.removeAttrs origArgs [
        "cargoExtraArgs"
        "cargoUdepsExtraArgs"
      ];
    in
      craneLib.mkCargoDerivation (
        args
        // {
          inherit cargoArtifacts;
          pnameSuffix = "-udeps";
          buildPhaseCargoCommand = "cargo udeps ${cargoExtraArgs} ${cargoUdepsExtraArgs}";
          installPhaseCommand = "mkdir -p $out";
          nativeBuildInputs = (args.nativeBuildInputs or []) ++ [cargoUdeps];
        }
      );
  in {
    checks = {
      inherit (config.packages) zoxide;

      zoxide-clippy = craneLib.cargoClippy (
        commonArgs
        // {
          inherit cargoArtifacts;
          cargoClippyExtraArgs = "--all-features --all-targets -- --deny warnings";
        }
      );

      zoxide-doc = craneLib.cargoDoc (
        commonArgs
        // {
          inherit cargoArtifacts;
          env.RUSTDOCFLAGS = "--deny warnings";
        }
      );

      zoxide-udeps = cargoUdepsCheck (
        commonArgs
        // {
          inherit cargoArtifacts;
          cargoUdepsExtraArgs = "--all-features --all-targets --workspace";
        }
      );

      zoxide-fmt = craneLib.cargoFmt {
        src = cargoSrc;
      };

      zoxide-nextest = craneLib.cargoNextest (
        testArgs
        // {
          inherit cargoArtifacts;
          cargoNextestExtraArgs = "--all-features --no-fail-fast --workspace";
          partitions = 1;
          partitionType = "count";
        }
      );
    };
  };
}
