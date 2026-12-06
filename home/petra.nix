{
  pkgs,
  zen,
  ...
}:
let
  python = pkgs.python313.withPackages (packages: [ packages.gpustat ]);
in
{
  imports = [
    ./common.nix
    ../modules/programs/hyprland.nix
    ../modules/programs/desktop-theme.nix
    ../modules/programs/fuzzel.nix
    ../modules/programs/cava.nix
    ../modules/programs/spicetify.nix
    ../modules/programs/wayle.nix
  ];

  _module.args.desktopMonitor = {
    output = "HDMI-A-1";
    mode = "2560x1440@120";
    position = "0x0";
    scale = 1;
  };

  home.homeDirectory = "/home/afung";

  programs.zed-editor.userSettings = import ./zed/petra.nix;

  programs.nushell.extraConfig = ''
    def suspend [] {
      ^suspend
      if $env.LAST_EXIT_CODE == 0 {
        exit
      }
    }
  '';

  home.pointerCursor = {
    enable = true;
    package = pkgs.rose-pine-hyprcursor;
    name = "rose-pine-hyprcursor";
    size = 24;
    hyprcursor.enable = true;
  };

  home.packages = with pkgs; [
    (callPackage ../packages/petra-lm { })
    pavucontrol
    playerctl
    piper
    openrgb
    hyprshot
    ffmpeg
    tela-circle-icon-theme
    tailscale
    gnumake
    discord
    ruff
    unzip
    zellij
    fd
    git-lfs
    nvtopPackages.nvidia
    desktop-file-utils
    olympus
    reptyr
    bubblewrap
    nixfmt

    python

    zen.packages.${pkgs.stdenv.hostPlatform.system}.beta
    (callPackage ../packages/brawlback { })
  ];

  xdg.desktopEntries.olympus = {
    name = "Olympus";
    comment = "Celeste Mod Manager";
    exec = "steam-run olympus %u";
    icon = "olympus";
    terminal = false;
    categories = [
      "Game"
      "Application"
    ];
    mimeType = [ "x-scheme-handler/everest" ];
  };
}
