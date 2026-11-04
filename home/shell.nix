{ config, pkgs, lib, desktop, hostBadge, ... }:

let
  colors = import ./themes/colors.nix;

  # oh-my-posh: parse the theme, then optionally prepend a hostname chip to the
  # first (left) prompt block. Filled block, white text; red on homelab so the
  # server never gets mistaken for the laptop.
  ompBase = builtins.fromTOML (
    builtins.unsafeDiscardStringContext (builtins.readFile ./themes/ohmyposh.toml)
  );
  hostChip = {
    type       = "session";
    style      = "plain";
    background = "transparent";
    template   = "{{ .HostName }} ";
    foreground = "fore";
    # homelab in ANSI bright red (color 9, the terminal's own bright red) so the
    # server never gets mistaken for the laptop. "9" => ANSI index, not the #FF5C57 hex.
    foreground_templates = [ ''{{ if eq .HostName "homelab" }}9{{ end }}'' ];
  };
  ompSettings =
    if hostBadge then
      let first = builtins.head ompBase.blocks;
      in ompBase // {
        blocks = [ (first // { segments = [ hostChip ] ++ first.segments; }) ]
                 ++ builtins.tail ompBase.blocks;
      }
    else ompBase;

  myAliases = {
    # Editor
    v  = "nvim";
    c  = "clear";

    # Git
    lg = "lazygit";

    # ls replacements (eza)
    ls   = "eza --icons";
    lsa  = "eza -a --icons";
    ld   = "eza -lD --icons";
    lda  = "eza -al --group-directories-first";
    lf   = "eza -lf --color=always | grep -v /";
    lh   = "eza -dl .* --group-directories-first";
    lsl  = "eza -l --icons=always";
    lsla = "eza -la --icons=always";
    lt   = "eza -al --sort=modified";

    # Navigation
    ".."  = "cd ..";
    "..." = "cd ../..";
    ".3"  = "cd ../../..";
    ".4"  = "cd ../../../..";
    ".5"  = "cd ../../../../..";

    # Safer defaults
    mkdir = "mkdir -p";

    # NixOS rebuild shortcuts (no #host: nixos-rebuild auto-selects the config
    # matching this machine's hostname, so this works on every host)
    nrs = "sudo nixos-rebuild switch --flake ~/dotfiles";
    nrb = "sudo nixos-rebuild boot   --flake ~/dotfiles";
  };
in

{
  home.packages = with pkgs; [
    eza
    lazygit
    fd       # fast find - fzf file/dir search
    ripgrep  # fast recursive search (rg)
    bat      # syntax-highlighted previews
    tldr     # simplified, example-based man pages
    dnsutils # nslookup, dig, host
  ];

  programs.bash = {
    enable       = true;
    shellAliases = myAliases;
  };

  programs.zsh = {
    enable = true;
    dotDir = "${config.xdg.configHome}/zsh";   # keep zsh dotfiles in ~/.config/zsh, not ~

    history = {
      size = 10000;
      path = "${config.xdg.dataHome}/zsh/history";
    };

    shellAliases = myAliases;

    initContent = ''
      # Plugins (Nix store, no network)
      # zsh-completions - extra fpath entries (before compinit)
      fpath+=(${pkgs.zsh-completions}/share/zsh/site-functions)

      # fzf-tab     - must be after compinit, before other wrappers
      source ${pkgs.zsh-fzf-tab}/share/fzf-tab/fzf-tab.plugin.zsh
      # autosuggestions
      source ${pkgs.zsh-autosuggestions}/share/zsh-autosuggestions/zsh-autosuggestions.zsh
      # syntax-highlighting - always last
      source ${pkgs.zsh-syntax-highlighting}/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh

      # fzf layout - set directly here so it always takes effect
      export FZF_DEFAULT_OPTS='--layout=reverse --height=~10 --no-border'

      # Point GPG at the current terminal so pinentry can prompt (used by pass/git signing)
      export GPG_TTY=$(tty)

      # Advertise truecolor so oh-my-posh emits exact hex colors even over SSH
      # (SSH doesn't forward COLORTERM, so without this the prompt red downgrades
      # to the terminal's harsh ANSI red). Our terminals all render truecolor.
      export COLORTERM=truecolor

      # Global aliases: expand anywhere in the command line, not just at the start
      alias -g NE='2>/dev/null'        # foo NE   -> hide stderr
      alias -g NUL='>/dev/null 2>&1'   # foo NUL  -> hide all output
      alias -g G='| grep'              # foo G bar
      alias -g L='| less'              # foo L
      alias -g JQ='| jq'               # curl ... JQ

      # Completion styling
      zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}'
      zstyle ':completion:*:descriptions' format '[%d]'
      zstyle ':completion:*' list-colors ''${(s.:.)LS_COLORS}
      # Don't show zsh's own menu, so fzf-tab handles completion selection
      zstyle ':completion:*' menu no

      # disable sort when completing git checkout
      zstyle ':completion:*:git-checkout:*' sort false

      # fzf-tab previews
      zstyle ':fzf-tab:complete:cd:*'          fzf-preview 'eza -1 --color=always $realpath'
      zstyle ':fzf-tab:complete:__zoxide_z:*'  fzf-preview 'eza -1 --color=always $realpath'
      zstyle ':fzf-tab:complete:ls:*'          fzf-preview 'cat $realpath'

      # switch group with < and >
      zstyle ':fzf-tab:*' switch-group '<' '>'

      # Pass layout flags to fzf-tab (it ignores FZF_DEFAULT_OPTS)
      zstyle ':fzf-tab:*' fzf-flags '--layout=reverse' '--height=~10' '--no-border'

      # Keybindings
      bindkey -e
      bindkey '^[w' kill-region

      # Prefix history search: type a few chars, then Ctrl+P/Ctrl+N cycles only
      # past commands that start with what you typed (cursor jumps to end).
      autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
      zle -N up-line-or-beginning-search
      zle -N down-line-or-beginning-search
      bindkey '^p' up-line-or-beginning-search
      bindkey '^n' down-line-or-beginning-search

      # Word / line navigation - restores what oh-my-zsh used to bind
      bindkey '^[[1;5C' forward-word        # Ctrl+Right
      bindkey '^[[1;5D' backward-word       # Ctrl+Left
      bindkey '^[[1;3C' forward-word        # Alt+Right
      bindkey '^[[1;3D' backward-word       # Alt+Left
      bindkey '^[[H'    beginning-of-line   # Home
      bindkey '^[[F'    end-of-line         # End
      bindkey '^[[1~'   beginning-of-line   # Home (alt terminfo)
      bindkey '^[[4~'   end-of-line         # End (alt terminfo)
      bindkey '^[[3~'   delete-char         # Delete
      bindkey '^[[3;5~' kill-word           # Ctrl+Delete
      bindkey '^H'      backward-kill-word  # Ctrl+Backspace

      # Ctrl+X Ctrl+E: edit the current command line in $EDITOR (nvim)
      autoload -Uz edit-command-line
      zle -N edit-command-line
      bindkey '^X^E' edit-command-line

      # Magic space: expand history (!!, !$, !name) as soon as you press space
      bindkey ' ' magic-space

      # Don't highlight pasted text (removes the yellow paste highlight)
      zle_highlight+=(paste:none)
      # Esc Esc - prepend sudo to current command (replaces OMZ sudo plugin)
      sudo-command-line() { [[ -z $BUFFER ]] && zle up-history; BUFFER="sudo $BUFFER"; zle end-of-line; }
      zle -N sudo-command-line
      bindkey '\e\e' sudo-command-line

      # Suffix aliases: open a file by extension just by typing its name
      alias -s {md,txt,log}=bat   # README.md -> bat README.md

      # zmv: batch rename/move with patterns, e.g. zmv '(*).jpeg' '$1.jpg'
      # ('-n' first for a dry run). zcp copies, zln links.
      autoload -Uz zmv
      alias zcp='zmv -C'
      alias zln='zmv -L'

      # Ctrl+X l: clear screen AND scrollback, keeping the typed command
      clear-screen-and-scrollback() {
        echoti civis >"$TTY"
        printf '%b' '\e[H\e[2J\e[3J' >"$TTY"
        echoti cnorm >"$TTY"
        zle redisplay
      }
      zle -N clear-screen-and-scrollback
      bindkey '^Xl' clear-screen-and-scrollback

      # Git snippet hotkeys (press Ctrl+X, then g, then a letter)
      bindkey -s '^Xgc' 'git commit -m ""\C-b'      # cursor lands inside the quotes
      bindkey -s '^Xgp' 'git push origin '
      bindkey -s '^Xgs' 'git status\n'
      bindkey -s '^Xgl' 'git log --oneline -n 10\n'

      # History options
      setopt appendhistory
      setopt sharehistory
      setopt hist_ignore_space
      setopt hist_ignore_all_dups
      setopt hist_save_no_dups
      setopt hist_find_no_dups
    '' + lib.optionalString desktop ''

      # --- Desktop-only: Wayland clipboard + browser (laptop) ---
      # Global alias: copy output to clipboard, e.g. `foo C`
      alias -g C='| wl-copy'

      # Suffix alias: open an .html file in the browser just by typing its name
      alias -s html=xdg-open

      # Ctrl+X c: copy the current command line to the clipboard
      copy-buffer-to-clipboard() {
        print -rn -- "$BUFFER" | wl-copy
        zle -M "Copied to clipboard"
      }
      zle -N copy-buffer-to-clipboard
      bindkey '^Xc' copy-buffer-to-clipboard
    '';
  };

  programs.fzf = {
    enable               = true;
    enableZshIntegration = true;

    defaultCommand        = "fd --type f --hidden --exclude .git";
    fileWidget.command     = "fd --type f --hidden --exclude .git";
    fileWidget.options     = [
      "--preview 'bat --color=always --style=numbers --line-range=:100 {}'"
      "--preview-window 'right:55%'"
      "--bind 'ctrl-/:toggle-preview'"
    ];
    changeDirWidget.command = "fd --type d --hidden --exclude .git";
    changeDirWidget.options = [
      "--preview 'eza -1 --color=always {}'"
      "--preview-window 'right:40%'"
    ];
    historyWidget.options = [
      "--sort"
      "--exact"
      "--preview 'echo {}'"
      "--preview-window 'down:3:wrap'"
      "--bind 'ctrl-/:toggle-preview'"
    ];

    # Tokyo Night colours
    colors = {
      "fg"      = colors.fgBright;
      "fg+"     = colors.fgBright;
      "bg+"     = colors.bg;
      "hl"      = colors.blue;
      "hl+"     = colors.cyanLight;
      "info"    = colors.blue;
      "prompt"  = colors.blue;
      "pointer" = colors.brightMagenta;
      "marker"  = colors.green;
      "spinner" = colors.brightMagenta;
      "header"  = colors.comment;
    };
  };

  # Zoxide
  programs.zoxide = {
    enable               = true;
    enableZshIntegration = true;
    options              = [ "--cmd cd" ];
  };

  # oh-my-posh prompt
  programs.oh-my-posh = {
    enable                = true;
    enableZshIntegration  = true;
    enableBashIntegration = true;
    settings = ompSettings;
  };
}