{
  config,
  pkgs,
  lib,
  isLinux ? false,
  ...
}:
let
  shellAliases = {
    k = "kubectl";
    l = "ls -alt --color=auto";
    ll = "ls -alt --color=auto";
    latr = "ls -alt --color=auto";

    # System rebuild aliases
    rebuild = "sudo nixos-rebuild switch --flake ~/.config/nix-multi#nixos-plasma";
    rebuild-darwin = "darwin-rebuild switch --flake ~/.config/nix-multi#Ryans-MacBook-Pro";
    rebuild-test = "sudo nixos-rebuild test --flake ~/.config/nix-multi#nixos-plasma";
    rebuild-vm = "nix build ~/.config/nix-multi#nixosConfigurations.nixos-vm-hyprland.config.system.build.vm";

    # VM management aliases
    vm-build = "~/.config/nix-multi/vm-build.sh build";
    vm-run = "~/.config/nix-multi/vm-build.sh run";
    vm-clean = "~/.config/nix-multi/vm-build.sh clean";
    vm-manager = "~/.config/nix-multi/vm-manager.sh";

    # Nix utilities
    nix-gc = "sudo nix-collect-garbage -d";
    nix-search = "nix search nixpkgs";
    nix-shell-p = "nix-shell -p";

    # Git shortcuts
    g = "git";
    ga = "git add";
    gc = "git commit";
    gp = "git push";
    gl = "git pull";
    gs = "git status";
    gd = "git diff";

    # Directory navigation
    ".." = "cd ..";
    "..." = "cd ../..";
    "...." = "cd ../../..";

    # Modern unix tools
    find = "fd";
    top = "btop";
  };
  # Linuxbrew installs itself outside the Nix store (see modules/nixos/homebrew.nix)
  # and nothing else puts it on PATH — source its shellenv if it's there.
  linuxbrewShellenvSh = ''
    if [ -x /home/linuxbrew/.linuxbrew/bin/brew ]; then
      eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"
    elif [ -x "$HOME/.linuxbrew/bin/brew" ]; then
      eval "$("$HOME/.linuxbrew/bin/brew" shellenv)"
    fi
  '';
in
{
  # only works in bash/zsh

  home.shellAliases = shellAliases;

  programs.zsh = {
    enable = true;
    enableCompletion = true;
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;

    history = {
      size = 10000;
      save = 10000;
      ignoreDups = true;
      share = true;
    };

    sessionVariables = {
      PATH = "$PATH:$HOME/.rd/bin";
    };
    initContent = ''
      ${lib.optionalString isLinux linuxbrewShellenvSh}

      # Local, untracked secrets (API keys, tokens) — never committed to git
      if [ -f "$HOME/.config/zsh/secrets.zsh" ]; then
        source "$HOME/.config/zsh/secrets.zsh"
      fi

      # Custom functions
      rgrep() {
        rg -rnIi --color "$1" ./
      }

      # Quick directory jumps
      cdnix() {
        cd ~/.config/nix-multi
      }

      # Nix development shell
      devshell() {
        if [ -n "$1" ]; then
          nix develop ~/.config/nix-multi#"$1"
        else
          nix develop ~/.config/nix-multi
        fi
      }

      # Quick edit nix config
      editnix() {
        $EDITOR ~/.config/nix-multi
      }
    '';

    oh-my-zsh = {
      enable = true;
      plugins = [
        "git"
        "sudo"
        "docker"
        "kubectl"
      ];
      theme = "robbyrussell";
    };
  };

  programs.bash = {
    enable = true;
    shellAliases = shellAliases;
    initExtra = lib.optionalString isLinux linuxbrewShellenvSh;
  };

  programs.nushell = {
    enable = true;
    package = pkgs.nushell;
    shellAliases = shellAliases;
    loadSessionVariables = true;
  };

  home.packages = [ pkgs.kubectl ];
}
