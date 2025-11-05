{ name, config, pkgs, lib, ... }:

let
  inherit (lib) types mkOption;
in
{
  imports = [
    ./cli.nix
    ./settings
    ./test.nix
  ];

  options = {
    package = mkOption {
      type = types.package;
      default = pkgs.process-compose;
      defaultText = lib.literalExpression "pkgs.process-compose";
      description = ''
        The process-compose package to bundle up in the command package and flake app.
      '';
    };
    outputs.package = mkOption {
      type = types.package;
      description = ''
        The final package that will run 'process-compose up' for this configuration.
      '';
    };
    outputs.testPackage = mkOption {
      type = types.nullOr types.package;
      description = ''
        Like `outputs.package` but includes the "test" process

        Set to null if there is no "test" process.
      '';
    };
    impure = mkOption {
      description = "Set __impure on output derivations, which is needed if any of their inputs are impure. NOTE: requires following experimental-features to be enabled: impure-derivations ca-derivations, experimental-features. See: https://nix.dev/manual/nix/2.32/development/experimental-features#xp-feature-impure-derivations";
      type = types.bool;
      default = false;
    };
  };

  config.outputs =
    let
      mkProcessComposeWrapper = { name, configFile }:
        pkgs.writeShellApplication {
          inherit name;
          runtimeInputs = [ config.package ];
          text = ''
            ${config.cli.preHook}

            # IMPORTANT: We **must** use environment variables for everything but non-global options, otherwise the use of sub-command specific CLI options will prevent the user from passing their own subcommands reliably.
            ${config.cli.outputs.environment} PC_CONFIG_FILES=${configFile} process-compose ${config.cli.outputs.options} "$@"

            ${config.cli.postHook}
          '';
          derivationArgs.__impure = config.impure;
        };
    in
    {
      package =
        mkProcessComposeWrapper
          {
            inherit name;
            configFile = config.outputs.settingsFile;
          };
      testPackage =
        if (builtins.hasAttr "test" config.settings.processes) then
          mkProcessComposeWrapper
            {
              name = "${name}-test";
              configFile = config.outputs.settingsTestFile;
            }
        else null;
    };
}
