{ pkgs, ... }:
let
  tex = pkgs.texliveMedium.withPackages (
    ps: with ps; [
      amsmath
      float
      caption
      graphics
      biblatex
      biber
    ]
  );
  python = pkgs.python314.withPackages (ps: [ ps.pip ]);
in
{
  imports = [
    ./common.nix
    ../modules/programs/ssh.nix
    ../modules/programs/moonlight.nix
    ../modules/programs/omniwm.nix
  ];

  home.homeDirectory = "/Users/afung";

  programs.zed-editor.userSettings = import ./zed/babylon.nix;

  home.packages = with pkgs; [
    gcc
    go
    libiconv
    nodejs
    clang-tools
    (writeShellScriptBin "tailscale" ''
      export TAILSCALE_BE_CLI=1
      exec /Applications/Tailscale.app/Contents/MacOS/Tailscale "$@"
    '')
    docker
    typst
    bear
    meson
    wget
    ninja
    pandoc
    ocaml
    opam
    sqlite
    sc-im
    tex
    python
  ];
}
