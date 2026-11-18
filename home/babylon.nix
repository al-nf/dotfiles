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
  ];

  home.homeDirectory = "/Users/afung";

  programs.zed-editor.userSettings = import ./zed/babylon.nix;

  home.packages = with pkgs; [
    fastfetch
    ripgrep
    vivid
    btop
    nh
    gh
    gcc
    rustup
    go
    uv
    bun
    devenv
    libiconv
    fzf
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
    mosh
    pandoc
    ocaml
    opam
    sqlite
    sc-im
    tex
    codex
    python
  ];
}
