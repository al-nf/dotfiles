{
  config,
  lib,
  pkgs,
  desktopMonitor,
  ...
}:
let
  desktop = import ../theme.nix;
  wallpaperDirectory = "${config.home.homeDirectory}/${desktop.wallpaperDirectory}";
  dashboardReboot = pkgs.writeShellApplication {
    name = "dashboard-reboot";
    runtimeInputs = [
      pkgs.fuzzel
      pkgs.kitty
      pkgs.systemd
    ];
    text = ''
      choice="$(printf '%s\n' 'NixOS' 'Windows' |
        fuzzel --dmenu --no-sort --lines=2 --prompt='Reboot: ' \
          --override=main.hide-before-typing=no)" || exit 0

      case "$choice" in
        'NixOS') systemctl reboot ;;
        'Windows')
          kitty --title 'Reboot into Windows' \
            /run/wrappers/bin/sudo /run/current-system/sw/bin/reboot-windows
          ;;
      esac
    '';
  };
in
{
  programs.nushell.shellAliases.reboot = lib.getExe dashboardReboot;

  xdg.configFile."wayle/styles/index.scss" = {
    text = ".dashboard-dropdown .user-name { text-transform: none; }\n";
    force = true;
  };
  services.wayle = {
    enable = true;
    settings = {
      general.font-sans = desktop.font.family;
      bar = desktop.spacing.bar // {
        background-opacity = 0;
        button-label-weight = "bold";
        layout = [
          {
            monitor = desktopMonitor.output;
            left = [
              "dashboard"
              "hyprland-workspaces"
              "media"
            ];
            center = [ "clock" ];
            right = [
              "idle-inhibit"
              "systray"
              "network"
              "microphone"
              "volume"
              "notifications"
            ];
          }
        ];
      };
      modules =
        let
          accentButton = {
            border-color = "accent";
            icon-bg-color = "accent";
          };
        in
        lib.genAttrs [
          "clock"
          "media"
          "idle-inhibit"
          "network"
          "microphone"
          "volume"
          "notifications"
        ] (_: accentButton // { label-color = "accent"; })
        // {
          hyprland-workspaces.workspace-map."special:quake".label = "Terminal";
          dashboard = accentButton // {
            dropdown-lock-command = "petra-lm-lock";
            dropdown-reboot-command = lib.getExe dashboardReboot;
          };
        };
      wallpaper = {
        engine-enabled = true;
        transition-type = "fade";
        transition-duration = 0.2;
        cycling-enabled = false;
        cycling-directory = wallpaperDirectory;
        monitors = [
          {
            name = desktopMonitor.output;
            wallpaper = "${wallpaperDirectory}/${desktop.defaultTheme.image}";
            fit-mode = "fill";
          }
        ];
      };
    };
  };

  systemd.user.services.wayle.Unit = {
    After = [ "awww.service" ];
    Requires = [ "awww.service" ];
  };
}
