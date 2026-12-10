# Helpers
safe_alias() {
    if [[ $3 == 'override' ]]; then
        alias "$1"="$2"
    elif ! type "$1" &> /dev/null; then
        alias "$1"="$2"
    else
        echo "Unable to create alias: $(type "$1")"
    fi
}

# Common
safe_alias eza_default 'eza -loA --group-directories-first --no-permissions --no-quotes --time-style="+%e %b %Y %_H:%M"'
safe_alias l 'eza_default --no-user'
safe_alias lg 'eza_default -g'
safe_alias lm 'l --sort modified'
safe_alias lts 'l --sort size --total-size'
safe_alias lt 'l --tree --level=3 -I .git'
safe_alias lc 'l --code'
safe_alias h 'cd ~'
safe_alias b 'cd -'
safe_alias c 'clear'
safe_alias ll 'c && l'
safe_alias q 'exit'
safe_alias v 'nvim'
safe_alias z 'zed'
safe_alias o 'open'
safe_alias edf 'v ~/.dotfiles'
safe_alias ea 'v ~/.dotfiles/zsh/aliases.sh'
safe_alias ear 'v ~/.dotfiles/zsh/aliases_ruby.sh'
safe_alias eab 'v ~/.dotfiles/zsh/aliases_bun.sh'
safe_alias eah 'v ~/.dotfiles/zsh/aliases_heroku.sh'
safe_alias ead 'v ~/.dotfiles/zsh/aliases_docker.sh'
safe_alias eam 'v ~/.dotfiles/zsh/aliases_mise.sh'
safe_alias ef 'v ~/.dotfiles/zsh/functions.sh'
safe_alias ez 'v ~/.zshrc'
safe_alias esc 'v ~/.ssh/config'
safe_alias egc 'v ~/.gitconfig'
safe_alias egi 'v .gitignore'
safe_alias sca 'source ~/.dotfiles/zsh/aliases.sh'
safe_alias scf 'source ~/.dotfiles/zsh/functions.sh'
safe_alias shrl 'exec $SHELL -l' # shell reload
safe_alias vol 'volume'
safe_alias vol1 'volume 0.01'
safe_alias wh 'which'
safe_alias ws 'whois'
safe_alias n 'ngrok'
safe_alias cx 'codex'
safe_alias cxupd 'codex app-server daemon update && codex app-server daemon restart'
safe_alias cxup 'codex plugin marketplace upgrade && codex app-server daemon restart'
safe_alias cxadd 'codex plugin marketplace add'
safe_alias ai 'agy' # oh-my-pi
safe_alias ag 'agent' # cursor cli
safe_alias astats 'alias_stats'
safe_alias contrib 'track-contrib'
safe_alias syu 'ewu mise rtk lazygit && mup && npm i -g npm@latest wrangler@latest && bun upgrade && bun add -g agent-browser@latest && uv self update'
safe_alias lzg 'lazygit'
safe_alias t 'tuicr'
safe_alias tw 'tuicr -w'
safe_alias tpr 'tuicr pr'
safe_alias diz 'j diz && pnpm tools-dev run web'

# Laravel
safe_alias lr 'laravel'
safe_alias lrd 'laravel dev'
safe_alias lrm 'laravel migrate'

# Update ZPrezto
safe_alias zpu 'pushd ~/.zprezto && git pull && git submodule update --init --recursive && popd'

# Copy public ssh key (TODO: change this to use 1P)
safe_alias cpk 'cat ~/.ssh/id_rsa.pub | pbcopy && echo "Public ssh key copied to clipboard!"'

# My public IP
safe_alias myip 'dig +short myip.opendns.com @resolver1.opendns.com'

# YouTube-dl
safe_alias ytd "yt-dlp --ignore-errors --continue --format \"bestvideo[ext=mp4][vcodec^=avc1]+bestaudio[ext=m4a]/best[ext=mp4]\" --cookies c.txt"
safe_alias ytd-default "yt-dlp --ignore-errors --continue --format \"bestvideo[ext=mp4]+bestaudio[ext=m4a]/bestvideo+bestaudio/best\""
safe_alias ytds "ytd-default --output '%(title)s.%(ext)s'"
safe_alias ytdp "ytd-default --output '%(playlist)s/%(playlist_index)s - %(title)s.%(ext)s'"

for alias_file in $HOME/.dotfiles/zsh/aliases_*.sh(N); do
  source "$alias_file"
done
