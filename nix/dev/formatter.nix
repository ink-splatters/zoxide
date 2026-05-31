{
  perSystem = {
    config,
    pkgs,
    ...
  }: {
    formatter = pkgs.writeShellApplication {
      name = "pre-commit-format";
      runtimeInputs = [config.pre-commit.settings.package] ++ config.pre-commit.settings.enabledPackages;
      text = ''
        for hook in alejandra rustfmt shfmt yamlfmt; do
          pre-commit run --all-files --config ${config.pre-commit.settings.configFile} "$hook"
        done
      '';
    };
  };
}
