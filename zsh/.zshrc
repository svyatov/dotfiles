# Environment files loading order: .zshenv => .zshrc => .profile => .zlogin

# Colors pallete for VIM gruvbox theme
# $HOME/.cache/dein/repos/github.com/morhetz/gruvbox/gruvbox_256palette_osx.sh

# Source Prezto
if [[ -s "${ZDOTDIR:-$HOME}/.zprezto/init.zsh" ]]; then
  source "${ZDOTDIR:-$HOME}/.zprezto/init.zsh"
fi

# Claude Code: bash-like overwrite, unmatched globs, and `=` words, so agents don't trip on them
[[ -n $CLAUDECODE ]] && setopt clobber no_nomatch no_equals

# My stuff
source $HOME/.dotfiles/zsh/set_terminal_titles.sh
source $HOME/.dotfiles/zsh/unalias_prezto.sh
source $HOME/.dotfiles/zsh/aliases.sh
source $HOME/.dotfiles/zsh/functions.sh

# Bindings
# bindkey '^ ' autosuggest-accept

# fzf - fuzzy finder (brew install fzf)
if command -v fzf &> /dev/null; then
  source <(fzf --zsh)

  # fd integration for fzf (brew install fd)
  if command -v fd &> /dev/null; then
    export FZF_DEFAULT_COMMAND="fd --hidden --strip-cwd-prefix --exclude .git"
    export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
    export FZF_ALT_C_COMMAND="fd --type=d --hidden --strip-cwd-prefix --exclude .git"

    _fzf_compgen_path() {
      fd --hidden --exclude .git . "$1"
    }

    _fzf_compgen_dir() {
      fd --type=d --hidden --exclude .git . "$1"
    }
  else
    echo "dotfiles: fd not found. Install with 'brew install fd' for enhanced fzf completion." >&2
  fi
else
  echo "dotfiles: fzf not found. Install with 'brew install fzf' for fuzzy finding." >&2
fi

# mise version manager. An agent's shell shows no prompt, so the prompt hook
# never updates PATH per project there; shims pick each project's pin.
if [[ -n $CLAUDECODE ]]; then
  eval "$(mise activate zsh --shims)"
else
  eval "$(mise activate zsh)"
fi

# Elixir
# export PATH=$PATH:~/.mix/escripts

# GoLang
# export PATH=$PATH:$HOME/go/bin

# bun completions
[ -s "$HOME/.bun/_bun" ] && source "$HOME/.bun/_bun"

# bun
export BUN_INSTALL="$HOME/.bun"
export PATH="$BUN_INSTALL/bin:$PATH"

test -e "${HOME}/.iterm2_shell_integration.zsh" && source "${HOME}/.iterm2_shell_integration.zsh"

# Source local customizations (machine-specific, not in git)
[[ -f "${HOME}/.zshrc.local" ]] && source "${HOME}/.zshrc.local"

. "$HOME/.config/laravel-cli/env.sh"

# >>> grok installer >>>
export PATH="$HOME/.grok/bin:$PATH"
fpath=(~/.grok/completions/zsh $fpath)
autoload -Uz compinit && compinit -C
# <<< grok installer <<<


# Added by Antigravity CLI installer
export PATH="/Users/leonid/.local/bin:$PATH"
