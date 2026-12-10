#!/bin/bash

set -e

DOTFILES_DIR="${HOME}/.dotfiles"

# Files to unlink
SYMLINKS=(
    "${HOME}/.gitconfig"
    "${HOME}/.zshrc"
    "${HOME}/.zshenv"
    "${HOME}/.zprofile"
    "${HOME}/.zlogin"
    "${HOME}/.zpreztorc"
    "${HOME}/.zprezto/modules/prompt/functions/prompt_svyatov_setup"
    "${HOME}/.gemrc"
    "${HOME}/.irbrc"
    "${HOME}/.railsrc"
    "${HOME}/.config/nvim/init.vim"
    "${HOME}/.claude/statusline-command.sh"
    "${HOME}/.claude/CLAUDE.md"
    "${HOME}/.claude/RTK.md"
    "${HOME}/.claude/output-styles"
    "${HOME}/.claude/skills/brain"
    "${HOME}/.claude/skills/track-contrib"
    "${HOME}/.local/bin/track-contrib"
    "${HOME}/.local/bin/reap-orphans"
    "${HOME}/.codex/AGENTS.md"
    "${HOME}/.gemini/config/AGENTS.md"
    "${HOME}/.gemini/antigravity-cli/statusline-command.sh"
    "${HOME}/Library/Application Support/Cursor/User/settings.json"
    "${HOME}/Library/Application Support/Cursor/User/keybindings.json"
    "${HOME}/.cursor/mcp.json"
    "${HOME}/.config/ghostty/config"
    "${HOME}/.config/herdr/config.toml"
    "${HOME}/.config/mise/config.toml"
    "${HOME}/.bunfig.toml"
)

### Options
###########
DRY_RUN=false
HELP=false

while [[ $# -gt 0 ]]; do
    case "$1" in
        --dry-run)
            DRY_RUN=true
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
Usage: uninstall.sh [OPTIONS]

Removes symlinks created by setup.sh and restores backed up files.

Options:
    --dry-run   Show what would be done without making changes
    --help, -h  Show this help message

Files that will be unlinked:
EOF
    for file in "${SYMLINKS[@]}"; do
        echo "    $file"
    done
    exit 0
fi

### Helpers
###########
function remove_symlink() {
    local target="$1"
    local backup="${target}.orig"

    if [[ -L "$target" ]]; then
        if [[ "$DRY_RUN" == true ]]; then
            echo "[DRY RUN] Would remove symlink: $target"
            if [[ -f "$backup" ]]; then
                echo "[DRY RUN] Would restore backup: $backup -> $target"
            fi
        else
            rm "$target"
            echo "Removed symlink: $target"
            if [[ -f "$backup" ]]; then
                mv "$backup" "$target"
                echo "Restored backup: $target"
            fi
        fi
    elif [[ -e "$target" ]]; then
        echo "Skipping (not a symlink): $target"
    else
        echo "Skipping (does not exist): $target"
    fi
}

### Main
########
if [[ "$DRY_RUN" == true ]]; then
    echo "=== DRY RUN MODE ==="
    echo ""
fi

for file in "${SYMLINKS[@]}"; do
    remove_symlink "$file"
done

if [[ "$(uname -s)" == "Darwin" ]]; then
    LAUNCH_AGENT_LABEL="com.svyatov.reap-orphans"
    LAUNCH_AGENT_PLIST="${HOME}/Library/LaunchAgents/${LAUNCH_AGENT_LABEL}.plist"
    if [[ -f "$LAUNCH_AGENT_PLIST" ]]; then
        if [[ "$DRY_RUN" == true ]]; then
            echo "[DRY RUN] Would unload and remove LaunchAgent: $LAUNCH_AGENT_PLIST"
        else
            launchctl bootout "gui/$(id -u)/${LAUNCH_AGENT_LABEL}" 2>/dev/null || true
            rm "$LAUNCH_AGENT_PLIST"
            echo "Removed LaunchAgent: $LAUNCH_AGENT_PLIST"
        fi
    fi
fi

echo ""
if [[ "$DRY_RUN" == true ]]; then
    echo "Dry run complete. No changes were made."
else
    echo "Uninstall complete."
    echo "Note: Prezto directory (~/.zprezto) was not removed."
    echo "Note: ~/.claude/settings.json was not touched. It is runtime-owned"
    echo "      and synced rather than symlinked, so removing it is not ours to do."
fi
