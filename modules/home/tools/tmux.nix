{ pkgs, ... }:
let
  copy = if pkgs.stdenv.hostPlatform.isDarwin then "pbcopy" else "wl-copy";
in
{
  programs.tmux = {
    enable = true;
    terminal = "tmux-256color";
    prefix = "C-t";
    historyLimit = 100000;
    escapeTime = 0;
    baseIndex = 1;
    keyMode = "vi";
    mouse = true;
    aggressiveResize = true;
    shell = "${pkgs.zsh}/bin/zsh";
    plugins = [ pkgs.tmuxPlugins.resurrect ];

    extraConfig = ''
      bind r source-file ~/.config/tmux/tmux.conf \; display "Reloaded Config!"

      # Display
      set -g set-titles on
      set -g renumber-windows on
      set -g automatic-rename-format "#{b:pane_current_path}"
      setw -g monitor-activity on
      set -g extended-keys on
      set -g extended-keys-format csi-u

      # Status bar
      set -g status-interval 1
      set -g status-style "bg=colour238,fg=colour255"
      set -g status-left-length 100
      set -g status-left "#[bg=colour241]S: #S #[default]"
      set -g status-right "#[bg=colour241] #h | %m/%d/%y %H:%M:%S#[default]"
      setw -g window-status-format " #I: #W "
      setw -g window-status-current-format "#[bg=colour25,bold] #I: #W #[default]"

      # Panes and windows
      bind h select-pane -L
      bind j select-pane -D
      bind k select-pane -U
      bind l select-pane -R
      bind -r C-h resize-pane -L 5
      bind -r C-j resize-pane -D 5
      bind -r C-k resize-pane -U 5
      bind -r C-l resize-pane -R 5
      bind n new-window -c "#{pane_current_path}"
      bind | split-window -hc "#{pane_current_path}"
      bind - split-window -vc "#{pane_current_path}"

      # Copy mode
      bind Enter copy-mode
      bind P paste-buffer
      bind -T copy-mode-vi I send -X start-of-line
      bind -T copy-mode-vi C-v send -X rectangle-toggle
      bind -T copy-mode-vi v send -X begin-selection
      bind -T copy-mode-vi y send -X copy-pipe-and-cancel "${copy}"
      bind -T copy-mode-vi MouseDragEnd1Pane send -X copy-pipe-and-cancel "${copy}"
    '';
  };
}
