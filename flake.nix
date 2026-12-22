{
  description = "Temporary GPU bootstrap: Ollama (default) or Tabby";

  inputs = {
    nixos-config.url = "github:BerndDonner/NixOS-Config";
    nixpkgs.follows = "nixos-config/nixpkgs";
  };

  outputs = { nixpkgs, nixos-config, ... }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs { inherit system; };

      mkTargetShell = target: secretSets:
        nixos-config.lib.mkPythonDevShell {
          inherit pkgs secretSets;
          inputs = { inherit nixos-config; };
          flakeLockPath = ./flake.lock;
          extraPackages = with pkgs; [ openssh git ];
          extraShellHook = ''
            export BOOTSTRAP_TARGET=${target}
          '';
          message = "GPU bootstrap target: ${target}";
        };

      ollamaShell = mkTargetShell "ollama" [ "cloudflare" ];
      # Tabby remains a placeholder until its obsolete backup/restore pipeline
      # is migrated. No dummy tokens are put in SOPS or passed to a server.
      tabbyShell = mkTargetShell "tabby" [ ];
    in {
      apps.${system}.smoke-test = nixos-config.lib.mkSmokeTest {
        inherit pkgs;
        command = [ "bash" "-ec" ''
          : "''${CF_API_TOKEN:?Cloudflare token was not loaded}"
          : "''${CF_ZONE_ID:?Cloudflare zone ID was not loaded}"
          test "$BOOTSTRAP_TARGET" = ollama
          bash -n deploy-seed.sh
          env -u CF_API_TOKEN -u CF_ZONE_ID python3 -m unittest discover -s tests -q
        '' ];
      };

      devShells.${system} = {
        default = ollamaShell;
        ollama = ollamaShell;
        tabby = tabbyShell;
      };
    };
}
