{
  description = "DRAMA — Documentation Rendering and Authoring with Markdown and Ada";
  inputs.nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

  outputs = { nixpkgs, ... }:
    let
      eachSystem = f: nixpkgs.lib.genAttrs [ "x86_64-linux" ] (
        system: f nixpkgs.legacyPackages.${system}
      );
      tools = pkgs: with pkgs; [
        gnat gprbuild gnatprove z3
        gleam beamPackages.erlang rebar3
        gnumake git reuse mdbook python3
      ];
    in {
      devShells = eachSystem (pkgs: {
        default = pkgs.mkShell { packages = tools pkgs; };
      });

      checks = eachSystem (pkgs: {
        bootstrap = pkgs.runCommand "drama-bootstrap" {
          nativeBuildInputs = tools pkgs;
        } ''
          cp -r ${./.} source
          chmod -R u+w source
          cd source
          export HOME="$TMPDIR"
          make check
          touch "$out"
        '';
      });
    };
}
