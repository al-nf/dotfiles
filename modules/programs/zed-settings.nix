# Managed by zed-sync; GUI changes are imported with zed-sync --write.
{ desktop }:
{
  "agent" = {
    "default_model" = {
      "enable_thinking" = true;
      "model" = "claude-haiku-4.5";
      "provider" = "copilot_chat";
    };
    "dock" = "right";
    "favorite_models" = [ ];
    "model_parameters" = [ ];
  };
  "auto_install_extensions" = {
    "assembly" = true;
    "catppuccin" = true;
    "catppuccin-icons" = true;
    "csv" = true;
    "dockerfile" = true;
    "emmet" = true;
    "git-firefly" = true;
    "graphviz" = true;
    "html" = true;
    "hyprlang" = true;
    "latex" = true;
    "linkerscript" = true;
    "make" = true;
    "material-icon-theme" = true;
    "matlab" = true;
    "meson" = true;
    "nix" = true;
    "nu" = true;
    "ocaml" = true;
    "rainbow-csv" = true;
    "sql" = true;
    "svelte" = true;
    "tcl" = true;
    "toml" = true;
    "typst" = true;
    "ver" = true;
    "verilog" = true;
    "xml" = true;
    "zed-asm" = true;
    "zed-verilog-extension" = true;
  };
  "base_keymap" = "VSCode";
  "buffer_font_family" = desktop.font.editorFamily;
  "buffer_font_size" = 15;
  "cli_default_open_behavior" = "existing_window";
  "collaboration_panel" = {
    "dock" = "left";
  };
  "cursor_animation" = {
    "enabled" = true;
  };
  "cursor_shape" = "bar";
  "disable_ai" = true;
  "edit_predictions" = {
    "provider" = "copilot";
  };
  "git_panel" = {
    "dock" = "left";
  };
  "icon_theme" = "Catppuccin Mocha";
  "languages" = {
    "SystemVerilog" = {
      "tab_size" = 2;
    };
  };
  "outline_panel" = {
    "dock" = "left";
  };
  "project_panel" = {
    "dock" = "left";
  };
  "relative_line_numbers" = "enabled";
  "semantic_tokens" = "combined";
  "show_edit_predictions" = false;
  "soft_wrap" = "editor_width";
  "terminal" = {
    "detect_venv" = "off";
    "font_family" = desktop.font.family;
    "font_size" = 13;
  };
  "theme" = {
    "dark" = "Catppuccin Mocha";
    "light" = "One Light";
    "mode" = "dark";
  };
  "ui_font_family" = desktop.font.family;
  "ui_font_size" = 16;
  "vim_mode" = true;
}
