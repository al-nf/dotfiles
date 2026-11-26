{ lib, pkgs, ... }:
{
  fonts.fontconfig.enable = lib.mkIf pkgs.stdenv.hostPlatform.isLinux true;

  home.packages =
    with pkgs;
    [
      nerd-fonts.jetbrains-mono
      maple-mono.NF
    ]
    ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [
      corefonts
    ];
}
