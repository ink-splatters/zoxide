{
  imports = [
    ./rust-toolchain.nix
    ./crane-lib.nix
    ./args.nix
    ./artifacts.nix
  ];

  perSystem = {config, ...}: let
    inherit
      (config.internal)
      craneLib
      commonArgs
      cargoArtifacts
      repoSrc
      ;
  in {
    packages = {
      zoxide = craneLib.buildPackage (
        commonArgs
        // {
          inherit cargoArtifacts;
          postInstall = ''
            install -Dm644 contrib/completions/zoxide.bash \
              "$out/share/bash-completion/completions/zoxide"
            install -Dm644 contrib/completions/zoxide.fish \
              "$out/share/fish/vendor_completions.d/zoxide.fish"
            install -Dm644 contrib/completions/_zoxide \
              "$out/share/zsh/site-functions/_zoxide"

            install -d "$out/share/man/man1" "$out/share/doc/zoxide" "$out/share/licenses/zoxide"
            install -m644 ${repoSrc}/man/man1/*.1 "$out/share/man/man1/"
            install -m644 ${repoSrc}/README.md ${repoSrc}/CHANGELOG.md "$out/share/doc/zoxide/"
            install -m644 ${repoSrc}/LICENSE "$out/share/licenses/zoxide/LICENSE"
          '';
        }
      );
    };
  };
}
