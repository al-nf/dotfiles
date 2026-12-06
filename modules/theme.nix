let
  defaultThemeName = "jingliu";
  themes = [
    {
      name = "jingliu";
      image = "jingliu.jpg";
      colors = [
        "#cceaff"
        "#52b6ff"
      ];
    }
    {
      name = "acheron";
      image = "acheron.jpg";
      colors = [
        "#cba6f7"
        "#b4befe"
      ];
    }
    {
      name = "bina";
      image = "bina.png";
      colors = [
        "#8888ff"
        "#abbcda"
      ];
    }
    {
      name = "furina1";
      image = "furina1.png";
      colors = [
        "#abbcda"
        "#77eeee"
      ];
    }
    {
      name = "furina2";
      image = "furina2.png";
      colors = [
        "#ff99bb"
        "#abbcda"
      ];
    }
    {
      name = "arle0";
      image = "arle0.png";
      keyboardColors = [
        "#ff2010"
        "#ff6050"
      ];
      colors = [
        "#ff5544"
        "#ffaaaa"
      ];
    }
    {
      name = "arle1";
      image = "arle1.png";
      keyboardColors = [
        "#ff2010"
        "#ff6050"
      ];
      colors = [
        "#ff5544"
        "#ffaaaa"
      ];
    }
    {
      name = "arle2";
      image = "arle2.png";
      keyboardColors = [
        "#ff2010"
        "#ff6050"
      ];
      colors = [
        "#ff5544"
        "#ffaaaa"
      ];
    }
    {
      name = "chisa0";
      image = "chisa0.png";
      keyboardColors = [
        "#ff2010"
        "#ed44ff"
      ];
      colors = [
        "#ff5544"
        "#ed44ff"
      ];
    }
    {
      name = "hiyuki0";
      image = "hiyuki0.png";
      keyboardColors = [
        "#ff2010"
        "#abbcda"
      ];
      colors = [
        "#ff5544"
        "#abbcda"
      ];
    }
    {
      name = "hiyuki1";
      image = "hiyuki1.png";
      keyboardColors = [
        "#ff2010"
        "#abbcda"
      ];
      colors = [
        "#ff5544"
        "#abbcda"
      ];
    }
  ];
in
{
  inherit defaultThemeName themes;
  defaultTheme = builtins.head (builtins.filter (theme: theme.name == defaultThemeName) themes);
  wallpaperDirectory = "Pictures/walls";
  borderAngle = 45;
  rgbTransitionDuration = 0.4;
  peripheralDefaultColor = "#cba6f7";
  pegboardLighting = {
    mode = "gradient";
    layout = "perimeter";
    brightness = 0.5;
    whitePoint = "#ffffff";
    powerBudget = 110;
  };
  keyboardLighting = {
    backgroundBrightness = 0.65;
    highlightBrightness = 1.0;
    whitePoint = "#f0ffff";
    fadeMilliseconds = 800;
    radius = 26;
  };

  font = {
    family = "Maple Mono NF";
    editorFamily = "JetBrainsMono Nerd Font";
    size = 12;
  };

  spacing = {
    borderWidth = 2;
    windowGaps = {
      inner = 5;
      outer = 20;
    };
    cornerRadius = {
      window = 10;
      launcher = 14;
      selection = 8;
    };
    # Kitty measures padding in points; Fuzzel uses pixels with dpi-aware disabled.
    terminalPadding = 5;
    launcherPadding = {
      horizontal = 20;
      vertical = 14;
      inner = 10;
    };
    # Wayle uses scale-relative spacing and named corner sizes.
    bar = {
      inset-edge = 0.0;
      inset-ends = 0.0;
      padding = 0.35;
      padding-ends = 0.5;
      module-gap = 0.5;
      border-width = 1;
      rounding = "none";
      button-icon-padding = 1.0;
      button-label-padding = 1.0;
      button-gap = 1.0;
      button-rounding = "sm";
      button-border-width = 1;
      button-group-border-width = 1;
      button-group-padding = 0.0;
      button-group-module-gap = 0.25;
      button-group-rounding = "sm";
    };
  };

  colors = {
    base = "#1e1e2e";
    mantle = "#181825";
    crust = "#11111b";
    surface0 = "#313244";
    surface1 = "#45475a";
    surface2 = "#585b70";
    overlay0 = "#6c7086";
    text = "#cdd6f4";
    subtext0 = "#a6adc8";
    subtext1 = "#bac2de";
    rosewater = "#f5e0dc";
    flamingo = "#f2cdcd";
    maroon = "#eba0ac";
    peach = "#fab387";
    sky = "#89dceb";
    overlay1 = "#7f849c";
    overlay2 = "#9399b2";
    mauve = "#cba6f7";
    lavender = "#b4befe";
    sapphire = "#74c7ec";
    red = "#f38ba8";
    yellow = "#f9e2af";
    green = "#a6e3a1";
    blue = "#89b4fa";
    pink = "#f5c2e7";
    teal = "#94e2d5";
    brightText = "#f5f1ed";
    inactiveBorder = "#595959";
    shadow = "#1a1a1a";
  };
}
