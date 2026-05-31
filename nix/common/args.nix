{lib, ...}: {
  perSystem = {
    config,
    pkgs,
    ...
  }: let
    inherit (config) internal;
    inherit (internal) craneLib;
    inherit (pkgs.llvmPackages_latest) clang bintools;

    mkFlags = flags: lib.concatStringsSep " " (map (x: "-C ${x}") flags);

    flags = [
      "linker=${clang}/bin/cc"
      "link-args=-fuse-ld=lld"
    ];

    root = ../..;

    cargoSrc = lib.fileset.toSource {
      inherit root;
      fileset = lib.fileset.unions [
        (craneLib.fileset.commonCargoSources root)
        (root + "/templates")
        (root + "/contrib/completions")
      ];
    };

    mkCommonArgs = args @ {flags, ...}:
      {
        src = cargoSrc;
        strictDeps = true;
        enableParallelBuilding = true;
        RUSTFLAGS = mkFlags flags;

        nativeBuildInputs = [
          clang
          bintools
        ];
      }
      // (builtins.removeAttrs args ["flags"]);
  in {
    options.internal = {
      cargoSrc = lib.mkOption {
        type = lib.types.path;
        internal = true;
        readOnly = true;
        default = cargoSrc;
      };

      testPackages = lib.mkOption {
        type = lib.types.listOf lib.types.package;
        internal = true;
        readOnly = true;
        default = with pkgs; [
          bash
          dash
          elvish
          fish
          ksh
          nushell
          powershell
          python3Packages.black
          python3Packages.mypy
          python3Packages.pylint
          shellcheck
          shfmt
          tcsh
          xonsh
          zsh
        ];
      };

      commonArgs = lib.mkOption {
        type = lib.types.attrs;
        internal = true;
        readOnly = true;
        default = mkCommonArgs {inherit flags;};
      };

      testArgs = lib.mkOption {
        type = lib.types.attrs;
        internal = true;
        readOnly = true;
        default =
          internal.commonArgs
          // {
            preCheck = ''
              export HOME="$TMPDIR"
            '';

            nativeBuildInputs = internal.commonArgs.nativeBuildInputs ++ internal.testPackages;
          };
      };
    };
  };
}
