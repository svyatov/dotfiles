#!/bin/bash

set -e

DOTFILES_DIR="${HOME}/.dotfiles"
# Git
GIT_CONFIG_FILE="${HOME}/.gitconfig"
# Ruby
GEM_CONFIG_FILE="${HOME}/.gemrc"
IRB_CONFIG_FILE="${HOME}/.irbrc"
RAILS_CONFIG_FILE="${HOME}/.railsrc"
# Zsh
ZSH_RC_FILE="${HOME}/.zshrc"
ZSH_ENV_FILE="${HOME}/.zshenv"
ZSH_PROFILE_FILE="${HOME}/.zprofile"
ZSH_LOGIN_FILE="${HOME}/.zlogin"
# Zsh Prezto
ZPREZTO_DIR="${HOME}/.zprezto"
ZPREZTO_RC_FILE="${HOME}/.zpreztorc"
# Ghostty
GHOSTTY_CONFIG_DIR="${HOME}/.config/ghostty"
GHOSTTY_CONFIG_FILE="${GHOSTTY_CONFIG_DIR}/config"
# herdr
HERDR_CONFIG_DIR="${HOME}/.config/herdr"
HERDR_CONFIG_FILE="${HERDR_CONFIG_DIR}/config.toml"
# mise
MISE_CONFIG_DIR="${HOME}/.config/mise"
MISE_CONFIG_FILE="${MISE_CONFIG_DIR}/config.toml"
# bun
BUN_CONFIG_FILE="${HOME}/.bunfig.toml"
# Others
TMUX_CONFIG_FILE="${HOME}/.tmux.conf"
NEOVIM_CONFIG_DIR="${HOME}/.config/nvim"
NEOVIM_CONFIG_FILE="${NEOVIM_CONFIG_DIR}/init.vim"
# VIM_CONFIG_FILE="${HOME}/.vimrc"
# VIM_VUNDLE_DIR="${HOME}/.vim/bundle/Vundle.vim"
# Cursor
CURSOR_CONFIG_DIR="${HOME}/Library/Application Support/Cursor/User"
CURSOR_DOT_DIR="${HOME}/.cursor"
SECRETS_FILE="${HOME}/.secrets"

### Options
###########
DRY_RUN=false
CONFIRM=false
HELP=false

while [[ $# -gt 0 ]]; do
    case "$1" in
        --dry-run)
            DRY_RUN=true
            shift
            ;;
        --confirm)
            CONFIRM=true
            shift
            ;;
        --help|-h)
            HELP=true
            shift
            ;;
        *)
            echo "Unknown option: $1"
            exit 1
            ;;
    esac
done

if [[ "$HELP" == true ]]; then
    cat << EOF
Usage: setup.sh [OPTIONS]

Sets up dotfiles by creating symlinks from this repo to home directory locations.
Existing files are backed up with .orig extension.

Options:
    --dry-run   Show what would be done without making changes
    --confirm   Ask for confirmation before each symlink
    --help, -h  Show this help message

Files that will be symlinked:
    ~/.gitconfig     <- git/.gitconfig
    ~/.zshrc         <- zsh/.zshrc
    ~/.zshenv        <- zsh/.zshenv
    ~/.zprofile      <- zsh/.zprofile
    ~/.zlogin        <- zsh/.zlogin
    ~/.zpreztorc     <- zsh/.zpreztorc
    ~/.gemrc         <- ruby/.gemrc
    ~/.irbrc         <- ruby/.irbrc
    ~/.railsrc       <- ruby/.railsrc
    ~/.config/nvim/init.vim <- nvim/init.vim
    ~/.claude/statusline-command.sh <- claude/statusline-command.sh
    ~/.claude/CLAUDE.md <- claude/CLAUDE.md
    ~/.claude/RTK.md <- claude/RTK.md
    ~/.claude/output-styles <- claude/output-styles
    ~/.claude/skills/brain <- claude/skills/brain
    ~/.claude/skills/track-contrib <- claude/skills/track-contrib
    ~/.local/bin/track-contrib <- claude/skills/track-contrib/track-contrib
    ~/.local/bin/reap-orphans <- bin/reap-orphans
    ~/.codex/AGENTS.md <- codex/AGENTS.md
    ~/.gemini/config/AGENTS.md <- agy/AGENTS.md
    ~/.gemini/antigravity-cli/statusline-command.sh <- agy/statusline-command.sh
    ~/Library/Application Support/Cursor/User/settings.json <- cursor/settings.json
    ~/Library/Application Support/Cursor/User/keybindings.json <- cursor/keybindings.json
    ~/.cursor/mcp.json <- cursor/mcp.json
    ~/.config/ghostty/config <- ghostty/config
    ~/.config/herdr/config.toml <- herdr/config.toml
    ~/.config/mise/config.toml <- mise/config.toml
    ~/.bunfig.toml   <- bun/bunfig.toml

Synced rather than symlinked:
    ~/.claude/settings.json <- claude/settings.json, installed only when absent.
    Reconcile an existing one with claude/settings-sync.rb (alias: csync).
    ~/.codex/config.toml <- stable keys from codex/config.toml.
    Apply them with codex/config-sync.rb.

Rendered and loaded on macOS:
    ~/Library/LaunchAgents/com.svyatov.reap-orphans.plist <- launchd/com.svyatov.reap-orphans.plist.template
EOF
    exit 0
fi

### Pre-flight checks
#####################
echo "Running pre-flight checks..."

if ! command -v git &> /dev/null; then
    echo "ERROR: git is not installed"
    exit 1
fi

if ! command -v zsh &> /dev/null; then
    echo "WARNING: zsh is not installed (shell configs will still be symlinked)"
fi

if [[ ! -d "$DOTFILES_DIR" ]]; then
    echo "ERROR: Dotfiles directory not found: $DOTFILES_DIR"
    exit 1
fi

echo "Pre-flight checks passed."
echo ""

### Helpers
############
function backup_file() {
    local file="$1"
    local backup="${file}.orig"

    if [[ -f "$file" && ! -L "$file" ]]; then
        if [[ -f "$backup" ]]; then
            if [[ "$DRY_RUN" == true ]]; then
                echo "[DRY RUN] WARNING: Backup already exists: $backup (would be overwritten)"
            else
                echo "WARNING: Backup already exists: $backup (will be overwritten)"
            fi
        fi
        if [[ "$DRY_RUN" == true ]]; then
            echo "[DRY RUN] Would backup: $file -> $backup"
        else
            if /bin/mv "${file}" "${backup}"; then
                echo "Backed up: $file -> $backup"
            fi
        fi
    fi
}

function symlink_from_dotfiles() {
    local source="${DOTFILES_DIR}/${1}"
    local target="${2}"

    if [[ "$CONFIRM" == true && "$DRY_RUN" != true ]]; then
        read -p "Create symlink $target -> $source? [y/N] " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            echo "Skipped: $target"
            return
        fi
    fi

    if [[ "$DRY_RUN" == true ]]; then
        echo "[DRY RUN] Would symlink: $target -> $source"
    else
        # s - symlink
        # h - do not follow symlink if exists
        # f - overwrite symlink if exists
        /bin/ln -shf "$source" "$target"
        echo "Symlinked: $target -> $source"
    fi
}

function verify_symlink() {
    local target="$1"
    local expected_source="$2"

    if [[ -L "$target" ]]; then
        local actual_source
        actual_source=$(readlink "$target")
        if [[ "$actual_source" == "$expected_source" ]]; then
            echo "  OK: $target"
            return 0
        else
            echo "  MISMATCH: $target points to $actual_source (expected $expected_source)"
            return 1
        fi
    else
        echo "  MISSING: $target is not a symlink"
        return 1
    fi
}

if [[ "$DRY_RUN" == true ]]; then
    echo "=== DRY RUN MODE ==="
    echo ""
fi

### Setting up git
###################
echo "Setting up git..."
backup_file "${GIT_CONFIG_FILE}"
symlink_from_dotfiles "git/.gitconfig" "${GIT_CONFIG_FILE}"

### Setting up zsh
###################
echo ""
echo "Setting up zsh..."
if [[ ! -d ${ZPREZTO_DIR} ]]; then
    if [[ "$DRY_RUN" == true ]]; then
        echo "[DRY RUN] Would clone Prezto to ${ZPREZTO_DIR}"
    else
        /usr/bin/env git clone --recursive "https://github.com/sorin-ionescu/prezto.git" "${ZPREZTO_DIR}"
    fi
fi
backup_file "${ZSH_RC_FILE}"
symlink_from_dotfiles "zsh/.zshrc" "${ZSH_RC_FILE}"
backup_file "${ZSH_ENV_FILE}"
symlink_from_dotfiles "zsh/.zshenv" "${ZSH_ENV_FILE}"
backup_file "${ZSH_LOGIN_FILE}"
symlink_from_dotfiles "zsh/.zlogin" "${ZSH_LOGIN_FILE}"
backup_file "${ZPREZTO_RC_FILE}"
symlink_from_dotfiles "zsh/.zpreztorc" "${ZPREZTO_RC_FILE}"
symlink_from_dotfiles "zsh/prompt_svyatov_setup" "${ZPREZTO_DIR}/modules/prompt/functions/prompt_svyatov_setup"
backup_file "${ZSH_PROFILE_FILE}"
symlink_from_dotfiles "zsh/.zprofile" "${ZSH_PROFILE_FILE}"

### Setting up ruby: rails, irb, gem
#####################################
echo ""
echo "Setting up ruby..."
backup_file "${GEM_CONFIG_FILE}"
symlink_from_dotfiles "ruby/.gemrc" "${GEM_CONFIG_FILE}"
backup_file "${IRB_CONFIG_FILE}"
symlink_from_dotfiles "ruby/.irbrc" "${IRB_CONFIG_FILE}"
backup_file "${RAILS_CONFIG_FILE}"
symlink_from_dotfiles "ruby/.railsrc" "${RAILS_CONFIG_FILE}"

### Setting up vim
##################
# backup_file "${VIM_CONFIG_FILE}"
# symlink_from_dotfiles "other/.vimrc" "${VIM_CONFIG_FILE}"
# if [[ ! -d ${VIM_VUNDLE_DIR} ]]; then
#     /usr/bin/env git clone "https://github.com/gmarik/vundle.git" "${VIM_VUNDLE_DIR}"
#     /usr/bin/env vim +BundleInstall +qall

### Setting up neovim
#################
echo ""
echo "Setting up neovim..."
if [[ "$DRY_RUN" != true ]]; then
    mkdir -p "${NEOVIM_CONFIG_DIR}"
fi
backup_file "${NEOVIM_CONFIG_FILE}"
symlink_from_dotfiles "nvim/init.vim" "${NEOVIM_CONFIG_FILE}"

### Setting up Cursor
#####################
echo ""
echo "Setting up Cursor..."
if [[ "$DRY_RUN" != true ]]; then
    mkdir -p "${CURSOR_CONFIG_DIR}"
    mkdir -p "${CURSOR_DOT_DIR}"
fi
backup_file "${CURSOR_CONFIG_DIR}/settings.json"
symlink_from_dotfiles "cursor/settings.json" "${CURSOR_CONFIG_DIR}/settings.json"
backup_file "${CURSOR_CONFIG_DIR}/keybindings.json"
symlink_from_dotfiles "cursor/keybindings.json" "${CURSOR_CONFIG_DIR}/keybindings.json"
backup_file "${CURSOR_DOT_DIR}/mcp.json"
symlink_from_dotfiles "cursor/mcp.json" "${CURSOR_DOT_DIR}/mcp.json"

### Setting up Ghostty
######################
echo ""
echo "Setting up Ghostty..."
if [[ "$DRY_RUN" != true ]]; then
    mkdir -p "${GHOSTTY_CONFIG_DIR}"
fi
backup_file "${GHOSTTY_CONFIG_FILE}"
symlink_from_dotfiles "ghostty/config" "${GHOSTTY_CONFIG_FILE}"

### Setting up herdr
####################
echo ""
echo "Setting up herdr..."
if [[ "$DRY_RUN" != true ]]; then
    mkdir -p "${HERDR_CONFIG_DIR}"
fi
backup_file "${HERDR_CONFIG_FILE}"
symlink_from_dotfiles "herdr/config.toml" "${HERDR_CONFIG_FILE}"

### Setting up mise
###################
echo ""
echo "Setting up mise..."
if [[ "$DRY_RUN" != true ]]; then
    mkdir -p "${MISE_CONFIG_DIR}"
fi
backup_file "${MISE_CONFIG_FILE}"
symlink_from_dotfiles "mise/config.toml" "${MISE_CONFIG_FILE}"

### Setting up bun
##################
echo ""
echo "Setting up bun..."
backup_file "${BUN_CONFIG_FILE}"
symlink_from_dotfiles "bun/bunfig.toml" "${BUN_CONFIG_FILE}"

### Setting up others
######################
# backup_file "${TMUX_CONFIG_FILE}"
# symlink_from_dotfiles "other/.tmux.conf" "${TMUX_CONFIG_FILE}"
if [[ "$DRY_RUN" != true ]]; then
    touch "${SECRETS_FILE}"
fi

### Setting up Claude Code
##########################
echo ""
echo "Setting up Claude Code..."
CLAUDE_CONFIG_DIR="${HOME}/.claude"
CLAUDE_SKILLS_DIR="${CLAUDE_CONFIG_DIR}/skills"
if [[ "$DRY_RUN" != true ]]; then
    mkdir -p "${CLAUDE_SKILLS_DIR}"
fi

# settings.json is synced, not symlinked: Claude Code and hook-injecting tools
# both write to it, and an atomic write replaces a symlink with a regular file.
# Install it only when there is nothing to lose. Overwriting a live file would
# discard settings changed via /config, so reconciling is a separate, answered
# step: claude/settings-sync.rb, aliased to csync.
CLAUDE_SETTINGS_FILE="${CLAUDE_CONFIG_DIR}/settings.json"
if [[ -f "$CLAUDE_SETTINGS_FILE" ]]; then
    echo "Skipped ${CLAUDE_SETTINGS_FILE}: already exists, run 'csync' to reconcile it"
elif [[ "$DRY_RUN" == true ]]; then
    echo "[DRY RUN] Would create: ${CLAUDE_SETTINGS_FILE}"
else
    cp "${DOTFILES_DIR}/claude/settings.json" "$CLAUDE_SETTINGS_FILE"
    echo "Created: ${CLAUDE_SETTINGS_FILE}"
fi

symlink_from_dotfiles "claude/statusline-command.sh" "${CLAUDE_CONFIG_DIR}/statusline-command.sh"
backup_file "${CLAUDE_CONFIG_DIR}/CLAUDE.md"
symlink_from_dotfiles "claude/CLAUDE.md" "${CLAUDE_CONFIG_DIR}/CLAUDE.md"
# RTK.md is imported by CLAUDE.md via @RTK.md, so it must sit next to it
backup_file "${CLAUDE_CONFIG_DIR}/RTK.md"
symlink_from_dotfiles "claude/RTK.md" "${CLAUDE_CONFIG_DIR}/RTK.md"

# Unlike ~/.claude/skills, ~/.claude/output-styles holds nothing from other
# tools, so it can be one whole-directory symlink. A real directory has to go
# first: Claude Code pre-creates it empty, ln -h refuses to replace one, and
# rmdir only succeeds while it is empty
CLAUDE_OUTPUT_STYLES_DIR="${CLAUDE_CONFIG_DIR}/output-styles"
if [[ "$DRY_RUN" != true && -d "$CLAUDE_OUTPUT_STYLES_DIR" && ! -L "$CLAUDE_OUTPUT_STYLES_DIR" ]]; then
    rmdir "$CLAUDE_OUTPUT_STYLES_DIR" 2>/dev/null || \
        echo "Warning: ${CLAUDE_OUTPUT_STYLES_DIR} is a non-empty directory, move its contents into the repo"
fi
symlink_from_dotfiles "claude/output-styles" "$CLAUDE_OUTPUT_STYLES_DIR"

# Repo-hosted skills are linked individually: ~/.claude/skills also holds
# skills installed by other tools, so it can't be a whole-directory symlink
symlink_from_dotfiles "claude/skills/brain" "${CLAUDE_SKILLS_DIR}/brain"
symlink_from_dotfiles "claude/skills/track-contrib" "${CLAUDE_SKILLS_DIR}/track-contrib"

# track-contrib has two readers: this skill, and the shell. A terminal gets colour
# and OSC 8 links, which Claude Code never passes through. See ticket 12.
LOCAL_BIN_DIR="${HOME}/.local/bin"
if [[ "$DRY_RUN" != true ]]; then
    mkdir -p "${LOCAL_BIN_DIR}"
fi
symlink_from_dotfiles "claude/skills/track-contrib/track-contrib" "${LOCAL_BIN_DIR}/track-contrib"
symlink_from_dotfiles "bin/reap-orphans" "${LOCAL_BIN_DIR}/reap-orphans"

# Drop symlinks left behind by skills that no longer exist in the repo
if [[ "$DRY_RUN" != true ]]; then
    for skill_link in "${CLAUDE_SKILLS_DIR}"/*; do
        if [[ -L "$skill_link" && ! -e "$skill_link" ]]; then
            /bin/rm "$skill_link"
            echo "Removed dangling skill symlink: $skill_link"
        fi
    done
fi

### Setting up Codex
####################
echo ""
echo "Setting up Codex..."
CODEX_CONFIG_DIR="${HOME}/.codex"
CODEX_SKILLS_DIR="${CODEX_CONFIG_DIR}/skills"
if [[ "$DRY_RUN" != true ]]; then
    mkdir -p "${CODEX_SKILLS_DIR}"
fi

if [[ "$DRY_RUN" == true ]]; then
    "${DOTFILES_DIR}/codex/config-sync.rb" --dry-run
else
    "${DOTFILES_DIR}/codex/config-sync.rb"
fi

backup_file "${CODEX_CONFIG_DIR}/AGENTS.md"
symlink_from_dotfiles "codex/AGENTS.md" "${CODEX_CONFIG_DIR}/AGENTS.md"

### Setting up Antigravity
##########################
echo ""
echo "Setting up Antigravity..."
AGY_GLOBAL_CONFIG_DIR="${HOME}/.gemini/config"
AGY_CONFIG_DIR="${HOME}/.gemini/antigravity-cli"
if [[ "$DRY_RUN" != true ]]; then
    mkdir -p "${AGY_GLOBAL_CONFIG_DIR}"
    mkdir -p "${AGY_CONFIG_DIR}"
fi
backup_file "${AGY_GLOBAL_CONFIG_DIR}/AGENTS.md"
symlink_from_dotfiles "agy/AGENTS.md" "${AGY_GLOBAL_CONFIG_DIR}/AGENTS.md"
symlink_from_dotfiles "agy/statusline-command.sh" "${AGY_CONFIG_DIR}/statusline-command.sh"

### Setting up macOS LaunchAgents
#################################
if [[ "$(uname -s)" == "Darwin" ]]; then
    echo ""
    echo "Setting up LaunchAgents..."
    LAUNCH_AGENTS_DIR="${HOME}/Library/LaunchAgents"
    LAUNCH_AGENT_LABEL="com.svyatov.reap-orphans"
    LAUNCH_AGENT_PLIST="${LAUNCH_AGENTS_DIR}/${LAUNCH_AGENT_LABEL}.plist"
    LAUNCH_AGENT_TEMPLATE="${DOTFILES_DIR}/launchd/${LAUNCH_AGENT_LABEL}.plist.template"
    if [[ "$DRY_RUN" == true ]]; then
        echo "[DRY RUN] Would render and load LaunchAgent: ${LAUNCH_AGENT_PLIST}"
    else
        mkdir -p "${LAUNCH_AGENTS_DIR}" "${HOME}/Library/Logs"
        sed "s|__HOME__|${HOME}|g" "${LAUNCH_AGENT_TEMPLATE}" > "${LAUNCH_AGENT_PLIST}"
        launchctl bootout "gui/$(id -u)/${LAUNCH_AGENT_LABEL}" 2>/dev/null || true
        launchctl bootstrap "gui/$(id -u)" "${LAUNCH_AGENT_PLIST}"
        echo "Loaded LaunchAgent: ${LAUNCH_AGENT_PLIST}"
    fi
fi

### Verification
################
if [[ "$DRY_RUN" != true ]]; then
    echo ""
    echo "Verifying symlinks..."
    VERIFY_FAILED=0

    verify_symlink "${GIT_CONFIG_FILE}" "${DOTFILES_DIR}/git/.gitconfig" || VERIFY_FAILED=1
    verify_symlink "${ZSH_RC_FILE}" "${DOTFILES_DIR}/zsh/.zshrc" || VERIFY_FAILED=1
    verify_symlink "${ZSH_ENV_FILE}" "${DOTFILES_DIR}/zsh/.zshenv" || VERIFY_FAILED=1
    verify_symlink "${ZSH_PROFILE_FILE}" "${DOTFILES_DIR}/zsh/.zprofile" || VERIFY_FAILED=1
    verify_symlink "${ZSH_LOGIN_FILE}" "${DOTFILES_DIR}/zsh/.zlogin" || VERIFY_FAILED=1
    verify_symlink "${ZPREZTO_RC_FILE}" "${DOTFILES_DIR}/zsh/.zpreztorc" || VERIFY_FAILED=1
    verify_symlink "${GEM_CONFIG_FILE}" "${DOTFILES_DIR}/ruby/.gemrc" || VERIFY_FAILED=1
    verify_symlink "${IRB_CONFIG_FILE}" "${DOTFILES_DIR}/ruby/.irbrc" || VERIFY_FAILED=1
    verify_symlink "${RAILS_CONFIG_FILE}" "${DOTFILES_DIR}/ruby/.railsrc" || VERIFY_FAILED=1
    verify_symlink "${NEOVIM_CONFIG_FILE}" "${DOTFILES_DIR}/nvim/init.vim" || VERIFY_FAILED=1
    verify_symlink "${CLAUDE_CONFIG_DIR}/statusline-command.sh" "${DOTFILES_DIR}/claude/statusline-command.sh" || VERIFY_FAILED=1
    verify_symlink "${CLAUDE_CONFIG_DIR}/CLAUDE.md" "${DOTFILES_DIR}/claude/CLAUDE.md" || VERIFY_FAILED=1
    verify_symlink "${CLAUDE_CONFIG_DIR}/RTK.md" "${DOTFILES_DIR}/claude/RTK.md" || VERIFY_FAILED=1
    verify_symlink "${CLAUDE_OUTPUT_STYLES_DIR}" "${DOTFILES_DIR}/claude/output-styles" || VERIFY_FAILED=1
    verify_symlink "${CLAUDE_SKILLS_DIR}/brain" "${DOTFILES_DIR}/claude/skills/brain" || VERIFY_FAILED=1
    verify_symlink "${CLAUDE_SKILLS_DIR}/track-contrib" "${DOTFILES_DIR}/claude/skills/track-contrib" || VERIFY_FAILED=1
    verify_symlink "${LOCAL_BIN_DIR}/track-contrib" "${DOTFILES_DIR}/claude/skills/track-contrib/track-contrib" || VERIFY_FAILED=1
    verify_symlink "${LOCAL_BIN_DIR}/reap-orphans" "${DOTFILES_DIR}/bin/reap-orphans" || VERIFY_FAILED=1
    verify_symlink "${CODEX_CONFIG_DIR}/AGENTS.md" "${DOTFILES_DIR}/codex/AGENTS.md" || VERIFY_FAILED=1
    verify_symlink "${AGY_GLOBAL_CONFIG_DIR}/AGENTS.md" "${DOTFILES_DIR}/agy/AGENTS.md" || VERIFY_FAILED=1
    verify_symlink "${AGY_CONFIG_DIR}/statusline-command.sh" "${DOTFILES_DIR}/agy/statusline-command.sh" || VERIFY_FAILED=1
    verify_symlink "${CURSOR_CONFIG_DIR}/settings.json" "${DOTFILES_DIR}/cursor/settings.json" || VERIFY_FAILED=1
    verify_symlink "${CURSOR_CONFIG_DIR}/keybindings.json" "${DOTFILES_DIR}/cursor/keybindings.json" || VERIFY_FAILED=1
    verify_symlink "${CURSOR_DOT_DIR}/mcp.json" "${DOTFILES_DIR}/cursor/mcp.json" || VERIFY_FAILED=1
    verify_symlink "${GHOSTTY_CONFIG_FILE}" "${DOTFILES_DIR}/ghostty/config" || VERIFY_FAILED=1
    verify_symlink "${HERDR_CONFIG_FILE}" "${DOTFILES_DIR}/herdr/config.toml" || VERIFY_FAILED=1
    verify_symlink "${MISE_CONFIG_FILE}" "${DOTFILES_DIR}/mise/config.toml" || VERIFY_FAILED=1
    verify_symlink "${BUN_CONFIG_FILE}" "${DOTFILES_DIR}/bun/bunfig.toml" || VERIFY_FAILED=1
    if [[ $VERIFY_FAILED -eq 1 ]]; then
        echo ""
        echo "WARNING: Some symlinks could not be verified."
    fi
fi

echo ""
if [[ "$DRY_RUN" == true ]]; then
    echo "Dry run complete. No changes were made."
else
    echo "Setup complete."
    echo ""
    echo "To install Claude Code plugins, run 'claude plugin install <plugin>@<marketplace>'"
    echo "for each true entry in enabledPlugins in claude/settings.json, then 'csync'."
    echo "To install Cursor extensions, run: ~/.dotfiles/cursor/install-extensions.sh"
fi
