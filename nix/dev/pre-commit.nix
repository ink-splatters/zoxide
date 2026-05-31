{
  perSystem = {
    config,
    pkgs,
    ...
  }: {
    pre-commit = {
      check.enable = true;

      settings = {
        hooks = {
          black.enable = true;
          check-toml.enable = true;
          deadnix.enable = true;

          markdownlint = {
            enable = true;
            files = "^[^/]+\\.md$";
            settings.configuration = {
              MD013 = false;
              MD033 = false;
              MD040 = false;
              MD041 = false;
              MD059 = false;
              MD060 = false;
            };
          };

          mypy.enable = true;
          nil.enable = true;

          mandoc = {
            enable = true;
            name = "mandoc";
            entry = "mandoc -man -Wall -Tlint --";
            files = "^man/man1/.*\\.1$";
            pass_filenames = true;
            extraPackages = [pkgs.mandoc];
          };

          alejandra.enable = true;
          pylint.enable = true;
          rustfmt = {
            enable = true;
            packageOverrides = {
              cargo = config.internal.rustDevToolchain;
              rustfmt = config.internal.rustDevToolchain;
            };
          };
          statix.enable = true;

          shellcheck = {
            enable = true;
            args = ["--enable=all"];
            files = "\\.sh$";
          };

          shfmt = {
            enable = true;
            files = "\\.sh$";
            settings = {
              indent = 4;
              language-dialect = "posix";
              simplify = true;
            };
          };

          yamlfmt = {
            enable = true;
            files = "^\\.github/workflows/.*\\.ya?ml$";
            settings.lint-only = false;
          };
        };
      };
    };

    apps.install-hooks = {
      type = "app";
      program = toString (
        pkgs.writeShellScript "install-hooks" ''
          ${config.pre-commit.installationScript}
          echo "Pre-commit hooks installed!"
        ''
      );
      meta.description = "Install pre-commit hooks";
    };
  };
}
