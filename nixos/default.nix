{
  config,
  lib,
  pkgs,
  ...
}:
let
  desktop = import ../modules/theme.nix;
in
{
  imports = [
    ./hardware-configuration.nix
    ./greeter.nix
    ./sunshine.nix
  ];

  hardware.nvidia = {
    modesetting.enable = true;
    powerManagement.enable = true;
    open = false;
    package = config.boot.kernelPackages.nvidiaPackages.stable;
  };

  services.xserver.videoDrivers = [ "nvidia" ];

  hardware.graphics.enable = true;

  boot.loader = {
    systemd-boot.enable = false;
    efi.canTouchEfiVariables = true;
    limine = {
      enable = true;
      secureBoot.enable = true;
      biosDevice = "nodev";
      efiSupport = true;
      extraEntries = ''
        /Windows
          protocol: efi
          path: boot():/EFI/Microsoft/Boot/bootmgfw.efi
      '';
      maxGenerations = 5;
      style = {
        interface = {
          resolution = "1920x1080";
          branding = "Petra";
          brandingColor = "cba6f7";
          helpColor = "a6adc8";
          helpColorBright = "cba6f7";
          helpHidden = true;
        };
        graphicalTerminal = {
          font.scale = "2x2";
          palette = "45475a;f38ba8;a6e3a1;f9e2af;89b4fa;f5c2e7;94e2d5;bac2de";
          brightPalette = "585b70;f38ba8;a6e3a1;f9e2af;89b4fa;f5c2e7;94e2d5;a6adc8";
          foreground = "cdd6f4";
          background = "201e1e2e";
          brightForeground = "1e1e2e";
          brightBackground = "cba6f7";
          margin = 80;
          marginGradient = 8;
        };
        wallpapers = [ pkgs.nixos-artwork.wallpapers.catppuccin-mocha.gnomeFilePath ];
      };
    };
  };

  boot.kernelPackages = pkgs.linuxPackages_latest;

  networking.hostName = "petra";
  networking.networkmanager.enable = true;

  time.timeZone = "America/Los_Angeles";

  i18n.defaultLocale = "en_US.UTF-8";

  i18n.extraLocaleSettings = {
    LC_ADDRESS = "en_US.UTF-8";
    LC_IDENTIFICATION = "en_US.UTF-8";
    LC_MEASUREMENT = "en_US.UTF-8";
    LC_MONETARY = "en_US.UTF-8";
    LC_NAME = "en_US.UTF-8";
    LC_NUMERIC = "en_US.UTF-8";
    LC_PAPER = "en_US.UTF-8";
    LC_TELEPHONE = "en_US.UTF-8";
    LC_TIME = "en_US.UTF-8";
  };

  services.xserver.enable = true;

  services.xserver.xkb = {
    layout = "us";
    variant = "";
  };

  services.printing.enable = true;

  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };

  users.users = {
    afung = {
      isNormalUser = true;
      description = "Alan Fung";
      shell = pkgs.nushell;
      extraGroups = [
        "networkmanager"
        "wheel"
      ];
    };
  };

  programs.firefox.enable = true;
  programs.hyprland.enable = true;
  programs.zsh.enable = true;
  programs.steam = {
    enable = true;
    remotePlay.openFirewall = true;
    dedicatedServer.openFirewall = true;
    localNetworkGameTransfers.openFirewall = true;
  };
  programs.nix-ld.enable = true;

  nixpkgs.config.allowUnfree = true;

  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    trusted-users = [
      "root"
      "afung"
    ];
  };

  environment.systemPackages = with pkgs; [
    vim
    wget
    git
    home-manager
    efibootmgr
    (pkgs.writeShellApplication {
      name = "reboot-windows";
      runtimeInputs = [
        pkgs.efibootmgr
        pkgs.gawk
        pkgs.systemd
      ];
      text = ''
        if [[ "$EUID" -ne 0 ]]; then
          echo "Run with sudo: sudo reboot-windows" >&2
          exit 1
        fi

        # Match Microsoft's loader path; old entries may share its label.
        windows_entry="$(efibootmgr | awk '
          tolower($0) ~ /\\efi\\microsoft\\boot\\bootmgfw[.]efi/ {
            print substr($1, 5, 4)
          }
        ')"

        if [[ ! "$windows_entry" =~ ^[[:xdigit:]]{4}$ ]]; then
          echo "Expected exactly one EFI entry for the Windows bootloader." >&2
          exit 1
        fi

        efibootmgr --bootnext "$windows_entry"
        systemctl reboot
      '';
    })
    gcc
    sbctl
  ];

  services.logind.settings.Login.IdleAction = "ignore";

  services.ratbagd.enable = true;
  services.lact.enable = true;

  services.udev.packages = [
    pkgs.openrgb
    (pkgs.writeTextFile {
      name = "petra-pegboard-udev-rules";
      destination = "/lib/udev/rules.d/70-petra-pegboard.rules";
      text = ''
        ACTION!="remove", SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", ATTR{idVendor}=="37fa", ATTR{idProduct}=="8201", MODE="0660", TAG+="uaccess", TAG+="systemd", ENV{SYSTEMD_USER_WANTS}+="pegboard-theme.service"
      '';
    })
    (pkgs.writeTextFile {
      name = "petra-keyboard-udev-rules";
      destination = "/lib/udev/rules.d/70-petra-keyboard.rules";
      text = ''
        SUBSYSTEM=="hidraw", ATTRS{idVendor}=="0c45", ATTRS{idProduct}=="50e4", TAG+="uaccess"
      '';
    })
  ];

  services.udev.extraRules = ''
    ACTION=="add|change", SUBSYSTEM=="powercap", KERNEL=="intel-rapl:0", RUN+="${pkgs.coreutils}/bin/chmod a+r /sys%p/energy_uj"
    SUBSYSTEM=="usb|hidraw", ATTRS{idVendor}=="0c45", ATTRS{idProduct}=="5004", GROUP="openrgb", MODE="0660"
    SUBSYSTEM=="usb|hidraw", ATTRS{idVendor}=="046d", ATTRS{idProduct}=="c08b", GROUP="openrgb", MODE="0660"
  '';

  users.groups.openrgb = { };
  users.users.openrgb = {
    isSystemUser = true;
    group = "openrgb";
  };

  systemd.services.openrgb = {
    description = "Peripheral RGB lighting and local theme control";
    wantedBy = [ "multi-user.target" ];
    after = [ "systemd-udev-trigger.service" ];
    environment = {
      HOME = "/var/lib/openrgb";
      XDG_CONFIG_HOME = "/var/lib/openrgb/.config";
    };
    serviceConfig = {
      User = "openrgb";
      Group = "openrgb";
      StateDirectory = "openrgb";
      WorkingDirectory = "/var/lib/openrgb";
      ExecStartPre = "${pkgs.systemd}/bin/udevadm settle --timeout=10";
      ExecStart = lib.escapeShellArgs [
        (lib.getExe pkgs.openrgb)
        "--config"
        "/var/lib/openrgb"
        "--server"
        "--server-host"
        "127.0.0.1"
        "--mode"
        "Static"
        "--color"
        (lib.removePrefix "#" desktop.peripheralDefaultColor)
      ];
      Restart = "on-failure";
      RestartSec = 2;
      NoNewPrivileges = true;
      ProtectSystem = "strict";
      ProtectHome = true;
      PrivateTmp = true;
    };
  };

  services.openssh = {
    enable = true;
    settings = {
      PermitRootLogin = "no";
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
    };
  };

  services.tailscale = {
    enable = true;
    useRoutingFeatures = "server";
    extraSetFlags = [
      "--accept-dns"
      "--advertise-exit-node"
    ];
  };

  systemd.services.nvidia-gpu-init = {
    description = "Enable NVIDIA persistence mode and apply the 300 W power limit";
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStartPre = "${config.hardware.nvidia.package.bin}/bin/nvidia-smi -pm 1";
      ExecStart = "${config.hardware.nvidia.package.bin}/bin/nvidia-smi -pl 300";
    };
  };

  systemd.sleep.settings.Sleep = {
    AllowSuspend = true;
    AllowHibernation = false;
    AllowHybridSleep = false;
    AllowSuspendThenHibernate = false;
  };
  system.stateVersion = "25.05";
}
