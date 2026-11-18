{
  config,
  lib,
  pkgs,
  ...
}:
let
  desktop = import ../theme.nix;
  python = pkgs.python3.withPackages (ps: [ ps.json5 ]);
  extensionsIndex =
    if pkgs.stdenv.hostPlatform.isDarwin then
      "${config.home.homeDirectory}/Library/Application Support/Zed/extensions/index.json"
    else
      "${config.xdg.dataHome}/zed/extensions/index.json";
in
{
  home.packages = [
    (pkgs.writeShellScriptBin "zed-sync" ''
      exec ${python}/bin/python3 ${./zed-sync.py} \
        --config ${lib.escapeShellArg "${config.xdg.configHome}/zed/settings.json"} \
        --extensions-index ${lib.escapeShellArg extensionsIndex} \
        --desktop-font ${lib.escapeShellArg desktop.font.family} \
        --editor-font ${lib.escapeShellArg desktop.font.editorFamily} \
        --nixfmt ${lib.getExe pkgs.nixfmt} "$@"
    '')
  ];

  programs.zed-editor = {
    enable = true;
    mutableUserSettings = true;
    userSettings = import ./zed-settings.nix { inherit desktop; };
  };
}
