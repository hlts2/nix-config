{
  programs.git = {
    enable = true;
    settings = {
      user = {
        name = "hlts2";
        email = "hiroto.funakoshi.hiroto@gmail.com";
      };
      init.defaultBranch = "main";
      pull.rebase = true;
      push.autoSetupRemote = true;
    };
  };
}
