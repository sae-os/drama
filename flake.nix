{
  description = "DRAMA — Documentation Rendering and Authoring with Markdown and Ada";
  inputs.nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs, ... }:
    let
      eachSystem = f: nixpkgs.lib.genAttrs [ "x86_64-linux" ] (
        system: f nixpkgs.legacyPackages.${system}
      );
      extensions = pkgs:
        let
          katex = pkgs.fetchzip {
            url = "https://registry.npmjs.org/katex/-/katex-0.16.22.tgz";
            sha256 = "11sq2x6i32nvwcr6imm9zhgyq4qk2alsf3cz7pqbnzkz8qfl945p";
          };
          mermaid = pkgs.fetchzip {
            url = "https://registry.npmjs.org/mermaid/-/mermaid-11.12.2.tgz";
            sha256 = "1kfa3vjln74g203m295czq54w2g70pnhy3bdq1qx9ps3q2k60y5m";
          };
        in pkgs.runCommand "drama-reader-extensions" {} ''
          mkdir -p "$out/fonts"
          cp ${katex}/dist/katex.min.{css,js} "$out/"
          cp ${katex}/dist/fonts/* "$out/fonts/"
          cp ${mermaid}/dist/mermaid.min.js "$out/"
          cp ${katex}/LICENSE "$out/katex.LICENSE"
          cp ${mermaid}/LICENSE "$out/mermaid.LICENSE"
        '';
      corpora = pkgs: {
        COMMONMARK_SPEC = pkgs.fetchurl {
          url = "https://spec.commonmark.org/0.31.2/spec.json";
          sha256 = "081a3dn7dglycfazwap7674zly0m13srq427smlkxxxnjyfv4cfl";
        };
        GFM_SPEC = pkgs.fetchurl {
          url = "https://raw.githubusercontent.com/github/cmark-gfm/0.29.0.gfm.13/test/spec.txt";
          sha256 = "0747zl4596cycja48nr92fdxq2jfy4gxi1k726n8ghpypqa5i3kx";
        };
      };
      cards = pkgs: pkgs.writeShellScriptBin "drama-card" ''
        exec ${pkgs.python3.withPackages (p: [ p.pillow ])}/bin/python3 -I ${./theme/card.py} \
          ${pkgs.resvg}/bin/resvg \
          ${pkgs.dejavu_fonts}/share/fonts/truetype/DejaVuSans.ttf "$@"
      '';
      tools = pkgs: with pkgs; [
        (cards pkgs) gnat gprbuild gnatprove z3
        gleam beamPackages.erlang rebar3
        gnumake git reuse mdbook python3 nodejs
      ];
    in {
      devShells = eachSystem (pkgs: {
        default = pkgs.mkShell (corpora pkgs // {
          packages = tools pkgs;
          DRAMA_EXTENSIONS = extensions pkgs;
        });
      });

      packages = eachSystem (pkgs:
        let
          core = pkgs.runCommand "drama-0.1.0" {
            DRAMA_EXTENSIONS = extensions pkgs;
            nativeBuildInputs = with pkgs; [ gnat gprbuild python3 gnumake ];
            meta.mainProgram = "drama";
          } ''
            cp -r ${./.} source
            chmod -R u+w source
            cd source
            make build
            install -Dm755 core/bin/drama "$out/bin/drama"
          '';
        in {
          inherit core;
          cards = cards pkgs;
          default = core;

          preview = pkgs.runCommand "drama-preview-0.1.0" {
            nativeBuildInputs = with pkgs; [ gleam beamPackages.erlang ];
            meta.mainProgram = "drama";
          } ''
            export HOME="$TMPDIR"
            cp -r ${./server} server
            chmod -R u+w server
            cd server
            gleam build
            install -Dm755 ${core}/bin/drama "$out/bin/drama"
            mkdir -p "$out/lib/preview"
            cp build/dev/erlang/drama_preview/ebin/*.beam "$out/lib/preview/"
            cat > "$out/bin/drama-preview" <<EOF
            #!${pkgs.runtimeShell}
            exec ${pkgs.beamPackages.erlang}/bin/erl -noshell -pa "$out/lib/preview" -eval 'drama_preview:main().' -extra "\$@"
            EOF
            chmod +x "$out/bin/drama-preview"
          '';

          manual = pkgs.runCommand "drama-manual" {} ''
            cp -r ${./manual} guide
            chmod -R u+w guide
            cd guide
            ${core}/bin/drama check
            ${core}/bin/drama build
            mv book "$out"
          '';
        });

      checks = eachSystem (pkgs:
        let packages = self.packages.${pkgs.stdenv.hostPlatform.system};
        in {
          inherit (packages) manual;
          card-layout = pkgs.runCommand "drama-card-layout" {
            nativeBuildInputs = [ packages.cards (pkgs.python3.withPackages (p: [ p.pillow ])) ];
          } ''
            python3 ${./tests/cards.py}
            touch "$out"
          '';
          packaged = pkgs.runCommand "drama-packaged" {
            nativeBuildInputs = [ pkgs.python3 ];
          } ''
            export HOME="$TMPDIR"
            cd ${./.}
            DRAMA_CLI=${packages.core}/bin/drama sh tests/reproducible.sh
            DRAMA_CLI=${packages.core}/bin/drama sh tests/themes.sh
            DRAMA_CLI=${packages.preview}/bin/drama python3 tests/preview.py
            touch "$out"
          '';

          bootstrap = pkgs.runCommand "drama-bootstrap" (corpora pkgs // {
            DRAMA_EXTENSIONS = extensions pkgs;
            nativeBuildInputs = tools pkgs;
          }) ''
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
