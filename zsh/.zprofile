# Set PATH, MANPATH, etc., for Homebrew.
eval "$(/opt/homebrew/bin/brew shellenv)"

# See https://mise.jdx.dev/ide-integration.html
eval "$(mise activate zsh --shims)"


# Added by Antigravity CLI installer
export PATH="/Users/leonid/.local/bin:$PATH"
