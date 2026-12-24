# Settings for the XP-Pen Deco mini7 (the driver itself is enabled in machines/airbook).
# The file is read-only: changes made in otd-gui apply until the driver restarts, but can't be saved.
{ pkgs, ... }:
let
  binding = name: property: value: {
    Path = "OpenTabletDriver.Desktop.Binding.${name}";
    Settings = [ { Property = property; Value = value; } ];
    Enable = true;
  };
  adaptive = binding "AdaptiveBinding" "Binding";
  key = binding "KeyBinding" "Key";
  keys = binding "MultiKeyBinding" "Keys";
in
{
  xdg.configFile."OpenTabletDriver/settings.json".text = builtins.toJSON {
    Revision = pkgs.opentabletdriver.version;
    Profiles = [
      {
        Tablet = "XP-Pen Deco mini7";
        # Artist mode is what gives pressure.
        OutputMode = {
          Path = "OpenTabletDriver.Desktop.Output.LinuxArtistMode";
          Settings = [ ];
          Enable = true;
        };
        Filters = [ ];
        # The whole tablet (mm) onto the whole screen; X and Y are the centre of each area.
        AbsoluteModeSettings = {
          Display = { Width = 1920; Height = 1200; X = 960; Y = 600; Rotation = 0; };
          Tablet = { Width = 177.8; Height = 111.095; X = 88.9; Y = 55.5475; Rotation = 0; };
          EnableClipping = true;
          EnableAreaLimiting = false;
          LockAspectRatio = false;
        };
        RelativeModeSettings = {
          XSensitivity = 10;
          YSensitivity = 10;
          RelativeRotation = 0;
          RelativeResetDelay = "00:00:00.1000000";
        };
        Bindings = {
          TipActivationThreshold = 1;
          TipButton = adaptive "Tip";
          EraserActivationThreshold = 1;
          EraserButton = adaptive "Eraser";
          PenButtons = [ (adaptive "Button 1") (adaptive "Button 2") ];
          # XP-Pen's defaults, as on mishy, except the last one: there it opens XP-Pen's panel.
          AuxButtons = [
            (key "B")
            (key "E")
            (key "Alt")
            (key "Space")
            (keys "Control+Z")
            (keys "Control+Plus")
            (keys "Control+Subtract")
            (keys "Control+Shift+Z")
          ];
          MouseButtons = [ ];
          MouseScrollUp = null;
          MouseScrollDown = null;
          WheelBindings = [ ];
          DisablePressure = false;
          DisableTilt = false;
          DisableRotation = false;
          EnableDragBindings = false;
        };
      }
    ];
    LockUsableAreaDisplay = true;
    LockUsableAreaTablet = true;
    Tools = [ ];
  };
}
