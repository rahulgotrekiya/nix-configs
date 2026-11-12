# Omen key -> cycle the power profile.
#
# The key is NOT broken: hp-wmi maps scancode 0x21a5 to KEY_PROG2 (keycode 149)
# and reports it cleanly on every press. Nothing in GNOME listens to KEY_PROG2,
# which is why it looks dead. xkb binds keycode 149 to the XF86Launch2 keysym,
# so a plain GNOME custom keybinding is all it takes.
#
# Closest match to Windows, where this key opens Omen Gaming Hub to change
# exactly this setting. Cycles power-saver -> balanced -> performance.
{ pkgs, ... }:

let
  # gdbus instead of notify-send: glib is already installed, libnotify is not,
  # and a cycle key with no visible feedback is useless.
  # ponytail: new notification each press rather than replacing the last one.
  # Pass a replaces_id (needs a state file) if the 1.2s stack ever annoys.
  omen-key-cycle = pkgs.writeShellScriptBin "omen-key-cycle" ''
    ppc=${pkgs.power-profiles-daemon}/bin/powerprofilesctl

    case "$($ppc get)" in
      power-saver) next=balanced    ;;
      balanced)    next=performance ;;
      *)           next=power-saver ;;
    esac

    "$ppc" set "$next" || exit 1

    ${pkgs.glib}/bin/gdbus call --session \
      --dest org.freedesktop.Notifications \
      --object-path /org/freedesktop/Notifications \
      --method org.freedesktop.Notifications.Notify \
      "Power profile" 0 "" "Power profile" "$next" "[]" "{}" 1200 >/dev/null
  '';
in
{
  home.packages = [ omen-key-cycle ];

  # GNOME custom keybindings. The custom-keybindings list is a single dconf key,
  # so it must be owned in one place - declaring shortcuts here (rather than
  # adding them in GNOME Settings) is what stops them being wiped on each rebuild.
  dconf.settings = {
    "org/gnome/settings-daemon/plugins/media-keys".custom-keybindings = [
      "/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/omen-key/"
      "/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/terminal/"
      "/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/logout/"
    ];

    "org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/omen-key" = {
      name    = "Cycle power profile (Omen key)";
      command = "${omen-key-cycle}/bin/omen-key-cycle";
      binding = "XF86Launch2";   # = KEY_PROG2 = hp-wmi scancode 0x21a5
    };

    "org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/terminal" = {
      name    = "Terminal";
      command = "alacritty";
      binding = "<Super>Return";
    };

    "org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/logout" = {
      name    = "Logout";
      command = "gnome-session-quit";
      binding = "<Shift><Super>Delete";
    };
  };
}
