{
  perSystem = {
    pkgs,
    config,
    ...
  }: let
    inherit (config) pre-commit;
    inherit (config) internal;
    shellPackages =
      (with pkgs; [
        cargo-nextest
        cacert
        fzf
        git
        just
      ])
      ++ [
        internal.rustDevToolchain
        internal.cargoUdeps
      ]
      ++ internal.testPackages;
  in {
    devShells.default =
      (pkgs.mkShell.override {
        inherit (pkgs.llvmPackages_latest) stdenv;
      }) (
        {
          packages = shellPackages ++ pre-commit.settings.enabledPackages;

          shellHook = ''
            ${pre-commit.installationScript}
          '';
        }
        // (builtins.removeAttrs internal.commonArgs [
          "src"
          "stdenv"
        ])
      );
  };
}
