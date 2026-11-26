{ ... }:
{
  programs.omniwm = {
    enable = true;
    launchd.enable = true;
    # Leave settings unset so OmniWM can manage them through its GUI.
  };
}
