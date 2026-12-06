{
  lib,
  stdenvNoCC,
  fetchurl,
  appimageTools,
  buildFHSEnv,
  makeDesktopItem,
  unzip,
  rsync,
  coreutils,
  util-linux,
  writeShellScript,
}:
let
  pname = "brawlback";
  version = "1.0.2";

  bundle = stdenvNoCC.mkDerivation {
    pname = "${pname}-bundle";
    inherit version;
    src = fetchurl {
      url = "https://github.com/Brawlback-Team/brawlback-client/releases/download/v${version}/Brawlback-${version}-linux-x86_64-portable.zip";
      hash = "sha256-kPwUkGx6VIJs5b1f5+M/TWpfM7rZGw/IfQ8w9jnn1D0=";
    };
    nativeBuildInputs = [
      unzip
      appimageTools.appimage-exec
    ];
    sourceRoot = "Brawlback Client";
    dontConfigure = true;
    dontBuild = true;
    # Keep upstream binaries and their bundled libraries together.
    dontFixup = true;
    installPhase = ''
      runHook preInstall
      mkdir -p "$out"
      cp -a . "$out/"
      for image in "$out/Brawlback.AppImage" "$out/Dolphin/Dolphin.AppImage"; do
        appimage-exec.sh -x "$image.appdir" "$image"
        rm "$image"
        cp ${./apprun.sh} "$image"
        chmod +x "$image"
        substituteInPlace "$image" --replace-fail '#!/bin/bash' '#!/usr/bin/env bash'
      done
      runHook postInstall
    '';
  };

  launcher = writeShellScript "brawlback-launch" ''
    set -euo pipefail
    export PATH=${
      lib.makeBinPath [
        coreutils
        rsync
        util-linux
      ]
    }:"$PATH"
    data="''${XDG_DATA_HOME:-$HOME/.local/share}/brawlback"
    mkdir -p "$data"
    exec 9>"$data/.lock"
    if ! flock -n 9; then
      echo 'Brawlback is already running.' >&2
      exit 0
    fi

    # Refresh packaged files on Nix upgrades, preserving personal Dolphin data.
    if [[ ! -f "$data/.nix-bundle" ]] || [[ $(cat "$data/.nix-bundle") != ${bundle} ]]; then
      rsync -rlpt --chmod=u+w --exclude='/Dolphin/User/***' ${bundle}/ "$data/"
      mkdir -p "$data/Dolphin/User"
      rsync -rlpt --ignore-existing --chmod=u+w ${bundle}/Dolphin/User/ "$data/Dolphin/User/"
      rsync -rlpt --chmod=u+w ${bundle}/Dolphin/User/Launcher/ "$data/Dolphin/User/Launcher/"
      printf '%s\n' ${bundle} > "$data/.nix-bundle"
    fi
    cd "$data"
    exec ./Brawlback.AppImage "$@"
  '';
in
buildFHSEnv (
  appimageTools.defaultFhsEnvArgs
  // rec {
    inherit pname version;
    runScript = launcher;
    targetPkgs =
      pkgs:
      appimageTools.defaultFhsEnvArgs.targetPkgs pkgs
      ++ (with pkgs; [
        webkitgtk_4_1
        libsoup_3
        gst_all_1.gst-plugins-good
        gst_all_1.gst-libav
        hidapi
        libevdev
        qt6.qtbase
        qt6.qtsvg
        qt6.qtwayland
      ]);
    desktopItems = [
      (makeDesktopItem {
        name = pname;
        desktopName = "Brawlback";
        comment = "Brawlback matchmaking and Dolphin launcher";
        exec = pname;
        icon = pname;
        startupWMClass = "brawlback-client";
        terminal = false;
        categories = [
          "Game"
          "Emulator"
        ];
        keywords = [
          "Brawl"
          "Smash"
          "Dolphin"
          "Netplay"
        ];
      })
    ];
    extraInstallCommands = ''
      mkdir -p "$out/share/applications"
      ${lib.concatMapStringsSep "\n" (item: ''
        cp ${item}/share/applications/*.desktop "$out/share/applications/"
      '') desktopItems}
      # .DirIcon is supplied by the upstream AppImage (usually a symlink).
      icon=$(readlink -f ${bundle}/Brawlback.AppImage.appdir/.DirIcon)
      case "$icon" in
        *.svg) install -Dm644 "$icon" "$out/share/icons/hicolor/scalable/apps/brawlback.svg" ;;
        *.png) install -Dm644 "$icon" "$out/share/icons/hicolor/256x256/apps/brawlback.png" ;;
        *) echo "Unsupported Brawlback icon: $icon" >&2; exit 1 ;;
      esac
    '';
    meta = {
      description = "Brawlback matchmaking client with its bundled Dolphin emulator";
      homepage = "https://brawlback.gg";
      downloadPage = "https://github.com/Brawlback-Team/brawlback-client/releases";
      license = lib.licenses.unfree;
      sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
      platforms = [ "x86_64-linux" ];
      mainProgram = pname;
    };
  }
)
