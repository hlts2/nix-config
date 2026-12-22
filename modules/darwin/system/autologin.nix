# Log the user in at boot, with the console locked.
#
# A headless server needs the user session: user-session daemons (OrbStack,
# tart) only run inside it, so auto-login is what brings them back after a
# reboot.
{
  config,
  lib,
  username,
  ...
}:

{
  options.local.autologin.enable = lib.mkEnableOption "auto-login into a locked session";

  config = lib.mkIf config.local.autologin.enable {
    system.defaults = {
      loginwindow.autoLoginUser = username;

      # Best-effort: require a password on wake so a physically-attached
      # monitor hits a locked screen. NOTE: on current macOS this is written
      # to the global com.apple.screensaver domain, which the OS ignores for
      # the lock behaviour (nix-darwin #908/#1207); neither the global nor the
      # per-user ByHost write is honoured here. The actual "require password
      # immediately" must be set once by hand in System Settings -> Lock Screen.
      # Combined with lock-on-login below, that manual setting locks the
      # console at boot. Kept declaratively for other/older macOS where it
      # does take effect.
      screensaver = {
        askForPassword = true;
        askForPasswordDelay = 0;
      };
    };

    # Auto-login starts the user session, but immediately sleep the display at
    # session load. Combined with screensaver.askForPassword (delay 0), waking
    # the console requires the password, so no unlocked desktop is ever
    # exposed. The session keeps running underneath. (pmset is used instead of
    # the old CGSession lock, whose /System/.../User.menu binary no longer
    # exists on current macOS.)
    launchd.user.agents.lock-on-login = {
      serviceConfig = {
        ProgramArguments = [
          "/usr/bin/pmset"
          "displaysleepnow"
        ];
        RunAtLoad = true;
      };
    };
  };
}
