#!/bin/bash

# =============================================================================
# Color Palette - ANSI 256 escape sequences (mirrors claude/statusline-command.sh)
# =============================================================================
C_RESET='\033[0m'

# Primary (bright)
C_SAGE='\033[38;5;71m'           # muted sage green - git branch, clean status
C_GOLD='\033[38;5;179m'          # muted gold - time, unmerged, ahead/behind
C_CORAL='\033[38;5;167m'         # muted coral-red - dirty status, deleted files

# Teal variants
C_TEAL_SOFT='\033[38;5;73m'      # soft teal - path
C_TEAL_MID='\033[38;5;109m'      # mid teal - modified files, stashed, worktree

# Dim variants
C_SAGE_DIM='\033[38;5;65m'       # dim sage - threshold (safe zone)
C_GOLD_DIM='\033[38;5;136m'      # dim gold - threshold (caution zone)
C_CORAL_DIM='\033[38;5;131m'     # dim coral - threshold (danger zone)

# UI chrome
C_SEPARATOR='\033[38;5;237m'     # dark grey - separators
C_DUSTY_BLUE='\033[38;5;67m'     # dusty blue - model name
C_MUTED='\033[38;5;243m'         # muted grey - version, memory indicator
C_MUTED_BRIGHT='\033[38;5;250m'  # bright grey - C/S/W prefixes

# Bold colors
C_BOLD_MAGENTA='\033[1;35m'      # git renamed
C_BOLD_WHITE='\033[1;37m'        # git untracked

# =============================================================================

source "$HOME/.dotfiles/zsh/shorten_path.sh"

# Read JSON input from stdin
input=$(cat)

# Parse all fields in a single jq pass
agy_version="" model_name="" model_id="" model_effort=""
ctx_size=0 ctx_rem_pct="" has_usage=0
raw_cwd="" workspace_dir=""
q5_rem_pct="" q5_reset_s=""
qw_rem_pct="" qw_reset_s=""
qf_label="" qf_win_s="" qf_rem_pct="" qf_reset_s=""

if [ -n "$input" ]; then
    {
        IFS= read -r agy_version
        IFS= read -r model_name
        IFS= read -r model_id
        IFS= read -r model_effort
        IFS= read -r ctx_size
        IFS= read -r ctx_rem_pct
        IFS= read -r has_usage
        IFS= read -r raw_cwd
        IFS= read -r workspace_dir
        IFS= read -r q5_rem_pct
        IFS= read -r q5_reset_s
        IFS= read -r qw_rem_pct
        IFS= read -r qw_reset_s
        IFS= read -r qf_label
        IFS= read -r qf_win_s
        IFS= read -r qf_rem_pct
        IFS= read -r qf_reset_s
    } < <(printf '%s' "$input" | jq -r '
        def family:
            ((.model.display_name // .model.id // "") | ascii_downcase) as $m |
            if ($m | contains("claude")) then "claude"
            elif ($m | contains("gpt") or contains("openai")) then "gpt"
            else "gemini" end;

        def quota_entries:
            (.quota // {} | to_entries
                | map(select((.value.disabled // false) == false and .value.remaining_fraction != null)));

        def pick_bucket($fam; $re):
            (quota_entries | map(select(.key | test($re; "i")))) as $matches |
            (($matches | map(select(.key | ascii_downcase | startswith($fam))) | .[0])
             // $matches[0]
             // null);

        def reset_seconds($b):
            if $b == null then ""
            elif $b.value.reset_in_seconds != null then ($b.value.reset_in_seconds | floor | tostring)
            elif $b.value.reset_time != null then
                (try ((($b.value.reset_time | fromdateiso8601) - now) | floor | tostring) catch "")
            else "" end;

        def rem_pct($b):
            if $b == null then ""
            else (($b.value.remaining_fraction * 100) | round | tostring) end;

        family as $fam |
        pick_bucket($fam; "(^|[-_])(5h|five[-_]?hour)($|[-_])") as $q5 |
        pick_bucket($fam; "(^|[-_])(weekly|7d|seven[-_]?day)($|[-_])") as $qw |
        (if $q5 == null and $qw == null then
            ((quota_entries | map(select(.key | ascii_downcase | startswith($fam))) | .[0])
             // quota_entries[0]
             // null)
         else null end) as $qf |
        (if $qf != null then
            ($qf.value.reset_in_seconds // 0) as $rs |
            if $rs > 0 and $rs <= 18000 then ["S", "18000"]
            elif $rs > 0 and $rs <= 86400 then ["D", "86400"]
            else ["W", "604800"] end
         else ["", ""] end) as $qf_meta |

        (.version // ""),
        (.model.display_name // ""),
        (.model.id // ""),
        (.model.effort // ""),
        (.context_window.context_window_size // 0 | tostring),
        (if .context_window.remaining_percentage != null then (.context_window.remaining_percentage | round | tostring) else "" end),
        (if .context_window.current_usage != null then "1" else "0" end),
        (.workspace.current_dir // .cwd // ""),
        (.workspace.project_dir // .workspace.current_dir // .cwd // ""),
        rem_pct($q5),
        reset_seconds($q5),
        rem_pct($qw),
        reset_seconds($qw),
        $qf_meta[0],
        $qf_meta[1],
        rem_pct($qf),
        reset_seconds($qf)
    ' 2>/dev/null || true)
fi

# Context window size -> 1M / 200K / 128K (handles both binary 1048576 and decimal 1000000)
model_ctx=""
if [ -n "$ctx_size" ] && [ "$ctx_size" -gt 0 ] 2>/dev/null; then
    if [ $((ctx_size % 1048576)) -eq 0 ]; then
        model_ctx="$((ctx_size / 1048576))M"
    elif [ $((ctx_size % 1000000)) -eq 0 ]; then
        model_ctx="$((ctx_size / 1000000))M"
    elif [ $((ctx_size % 1024)) -eq 0 ] && [ $((ctx_size % 1000)) -ne 0 ]; then
        model_ctx="$((ctx_size / 1024))K"
    else
        model_ctx="$((ctx_size / 1000))K"
    fi
fi

# Format model name compactly:
#   "Gemini 4 Neon (High)"     -> G:4 Neon (H)/1M
#   "Gemini 3.1 Pro (Low)"     -> G:3.1 Pro (L)/1M
#   "Claude Opus 4.6 (High)"   -> O:4.6 (H)/200K
#   "GPT-OSS 120B (Medium)"    -> GPT-OSS 120B (M)
model_display=""
effective_model="${model_name:-$model_id}"
if [ -n "$effective_model" ]; then
    base_name=$(printf '%s' "$effective_model" | sed 's/ *([^)]*)$//')
    paren=$(printf '%s' "$effective_model" | sed -n 's/.*(\([^)]*\))$/\1/p')
    effort_src="${model_effort:-$paren}"
    effort_code=""
    case "$(printf '%s' "$effort_src" | tr '[:upper:]' '[:lower:]')" in
        low)      effort_code="L" ;;
        medium)   effort_code="M" ;;
        high)     effort_code="H" ;;
        xhigh)    effort_code="XH" ;;
        max)      effort_code="MAX" ;;
        thinking) effort_code="T" ;;
    esac

    case "$base_name" in
        Gemini\ *)
            rest="${base_name#Gemini }"
            model_display="${C_DUSTY_BLUE}G${C_RESET}${C_SEPARATOR}:${C_RESET}${C_DUSTY_BLUE}${rest}${C_RESET}"
            ;;
        Claude\ *)
            rest="${base_name#Claude }"
            model_letter="${rest:0:1}"
            model_ver=$(printf '%s' "$rest" | sed -n 's/^[A-Za-z]* \([0-9.]*\).*/\1/p')
            if [ -n "$model_ver" ]; then
                model_display="${C_DUSTY_BLUE}${model_letter}${C_RESET}${C_SEPARATOR}:${C_RESET}${C_DUSTY_BLUE}${model_ver}${C_RESET}"
            else
                model_display="${C_DUSTY_BLUE}${rest}${C_RESET}"
            fi
            ;;
        *)
            model_display="${C_DUSTY_BLUE}${base_name}${C_RESET}"
            ;;
    esac

    if [ -n "$effort_code" ]; then
        model_display="${model_display} ${C_SEPARATOR}(${C_RESET}${C_DUSTY_BLUE}${effort_code}${C_RESET}${C_SEPARATOR})${C_RESET}"
    fi
    if [ -n "$model_ctx" ]; then
        model_display="${model_display}${C_SEPARATOR}/${C_RESET}${C_DUSTY_BLUE}${model_ctx}${C_RESET}"
    fi
else
    model_display="${C_GOLD_DIM}?${C_RESET}"
fi

# Context remaining percentage
if [ "$has_usage" = "1" ] && [ -n "$ctx_rem_pct" ] && [ "$ctx_size" -gt 0 ] 2>/dev/null; then
    ctx_remaining="$ctx_rem_pct"
    [ "$ctx_remaining" -lt 0 ] && ctx_remaining=0
    [ "$ctx_remaining" -gt 100 ] && ctx_remaining=100
    if [ "$ctx_remaining" -ge 80 ]; then
        ctx_color=$C_SAGE
    elif [ "$ctx_remaining" -ge 60 ]; then
        ctx_color=$C_GOLD
    else
        ctx_color=$C_CORAL
    fi
    context_info="${C_MUTED_BRIGHT}C${C_RESET}${C_SEPARATOR}:${C_RESET}${ctx_color}${ctx_remaining}%${C_RESET}"
else
    context_info="${C_MUTED_BRIGHT}C${C_RESET}${C_SEPARATOR}:${C_RESET}${C_SAGE}100%${C_RESET}"
fi

# Format a single quota window with burn-rate coloring (same formula as Claude Code)
# Args: $1=remaining_pct $2=reset_in_seconds $3=window_seconds $4=label
format_quota_window() {
    local remaining_pct="$1" remaining_s="$2" window_dur="$3" label="$4"
    local used_pct elapsed_pct ratio_x100 threshold_pct pct_color threshold_color

    [ "$remaining_pct" -lt 0 ] && remaining_pct=0
    [ "$remaining_pct" -gt 100 ] && remaining_pct=100
    used_pct=$((100 - remaining_pct))

    # If reset timer is unavailable (e.g. untouched 100% bucket), show remaining % without threshold
    if [ -z "$remaining_s" ] || { [ "$remaining_s" -le 0 ] && [ "$remaining_pct" -eq 100 ]; } 2>/dev/null; then
        if [ "$remaining_pct" -ge 80 ]; then
            pct_color=$C_SAGE
        elif [ "$remaining_pct" -ge 40 ]; then
            pct_color=$C_GOLD
        else
            pct_color=$C_CORAL
        fi
        printf "%b" "${C_MUTED_BRIGHT}${label}${C_RESET}${C_SEPARATOR}:${C_RESET}${pct_color}${remaining_pct}%${C_RESET}"
        return
    fi

    [ "$remaining_s" -lt 0 ] && remaining_s=0
    [ "$remaining_s" -gt "$window_dur" ] && remaining_s="$window_dur"

    # Burn rate ratio: used_pct / elapsed_pct (x100 for integer math)
    elapsed_pct=$(( (window_dur - remaining_s) * 100 / window_dur ))
    [ "$elapsed_pct" -lt 10 ] && elapsed_pct=10
    ratio_x100=$(( used_pct * 100 / elapsed_pct ))

    # Threshold: remaining % with perfectly even usage
    threshold_pct=$((100 - elapsed_pct))

    if [ "$ratio_x100" -lt 100 ]; then
        pct_color=$C_SAGE
        threshold_color=$C_SAGE_DIM
    elif [ "$ratio_x100" -lt 150 ]; then
        pct_color=$C_GOLD
        threshold_color=$C_GOLD_DIM
    else
        pct_color=$C_CORAL
        threshold_color=$C_CORAL_DIM
    fi

    printf "%b" "${C_MUTED_BRIGHT}${label}${C_RESET}${C_SEPARATOR}:${C_RESET}${pct_color}${remaining_pct}%${C_RESET}${C_SEPARATOR}/${C_RESET}${threshold_color}${threshold_pct}%${C_RESET}"
}

# Build quota display (5h session + weekly, or whichever buckets are present)
rate_display=""
if [ -n "$q5_rem_pct" ]; then
    rate_display=$(format_quota_window "$q5_rem_pct" "$q5_reset_s" 18000 "S")
fi
if [ -n "$qw_rem_pct" ]; then
    weekly_part=$(format_quota_window "$qw_rem_pct" "$qw_reset_s" 604800 "W")
    if [ -n "$rate_display" ]; then
        rate_display="${rate_display} ${weekly_part}"
    else
        rate_display="${weekly_part}"
    fi
fi
if [ -z "$rate_display" ] && [ -n "$qf_rem_pct" ]; then
    rate_display=$(format_quota_window "$qf_rem_pct" "$qf_reset_s" "$qf_win_s" "$qf_label")
fi
[ -z "$rate_display" ] && rate_display="${C_GOLD_DIM}?${C_RESET}"

# Get current directory and apply zsh-style shortening
raw_cwd="${raw_cwd:-$PWD}"
workspace_dir="${workspace_dir:-$raw_cwd}"
cwd="${raw_cwd/#$HOME/~}"
short_path=$(shorten_path "$cwd")

# Get git information if in a git repository
git_info=""
if [ -d "$workspace_dir/.git" ] || git -C "$workspace_dir" rev-parse --git-dir > /dev/null 2>&1; then
    git_work_dir="$workspace_dir"
    worktree_info=""
    git_dir=$(git -C "$raw_cwd" --no-optional-locks rev-parse --git-dir 2>/dev/null)
    if [[ "$git_dir" == *"/worktrees/"* ]]; then
        worktree_info=" ${C_TEAL_MID}⎇${C_RESET} "
        git_work_dir="$raw_cwd"
    fi

    branch=$(git -C "$git_work_dir" --no-optional-locks branch --show-current 2>/dev/null)
    if [ -z "$branch" ]; then
        branch=$(git -C "$git_work_dir" --no-optional-locks rev-parse --short HEAD 2>/dev/null)
    fi

    if [ -n "$branch" ]; then
        git_status=" ${C_SAGE}${branch}${C_RESET}"

        porcelain=$(git -C "$git_work_dir" --no-optional-locks status --porcelain=v1 2>/dev/null)
        if [ -n "$porcelain" ]; then
            git_status="${git_status} ${C_CORAL}✗${C_RESET}"
        else
            git_status="${git_status} ${C_SAGE}✓${C_RESET}"
        fi

        indicators=""
        has_added=0 has_deleted=0 has_modified=0 has_renamed=0 has_untracked=0 has_unmerged=0

        while IFS= read -r line; do
            [ -z "$line" ] && continue
            xy="${line:0:2}"
            x="${xy:0:1}"
            y="${xy:1:1}"
            case "$xy" in
                "??") has_untracked=1 ;;
                DD|AU|UD|UA|DU|AA|UU) has_unmerged=1 ;;
                *)
                    [ "$x" = "A" ] && has_added=1
                    if [ "$x" = "D" ] || [ "$y" = "D" ]; then has_deleted=1; fi
                    if [ "$x" = "M" ] || [ "$y" = "M" ]; then has_modified=1; fi
                    [ "$x" = "R" ] && has_renamed=1
                    ;;
            esac
        done <<< "$porcelain"

        [ "$has_added" -eq 1 ]     && indicators="${indicators} ${C_SAGE}✚${C_RESET}"
        [ "$has_deleted" -eq 1 ]   && indicators="${indicators} ${C_CORAL}✖${C_RESET}"
        [ "$has_modified" -eq 1 ]  && indicators="${indicators} ${C_TEAL_MID}✱${C_RESET}"
        [ "$has_renamed" -eq 1 ]   && indicators="${indicators} ${C_BOLD_MAGENTA}➜${C_RESET}"
        [ "$has_untracked" -eq 1 ] && indicators="${indicators} ${C_BOLD_WHITE}◼${C_RESET}"

        # Stashed changes
        stashed=$(git -C "$git_work_dir" --no-optional-locks stash list 2>/dev/null | wc -l | tr -d ' ')
        [ "$stashed" -gt 0 ] 2>/dev/null && indicators="${indicators} ${C_TEAL_MID}✭${C_RESET}"

        [ "$has_unmerged" -eq 1 ]  && indicators="${indicators} ${C_GOLD}═${C_RESET}"

        # Ahead/behind
        upstream=$(git -C "$git_work_dir" --no-optional-locks rev-parse --abbrev-ref @{upstream} 2>/dev/null)
        if [ -n "$upstream" ]; then
            ahead=$(git -C "$git_work_dir" --no-optional-locks rev-list --count @{upstream}..HEAD 2>/dev/null || echo "0")
            behind=$(git -C "$git_work_dir" --no-optional-locks rev-list --count HEAD..@{upstream} 2>/dev/null || echo "0")
            [ "$ahead" -gt 0 ] 2>/dev/null  && indicators="${indicators} ${C_GOLD}⬆${C_RESET}"
            [ "$behind" -gt 0 ] 2>/dev/null && indicators="${indicators} ${C_GOLD}⬇${C_RESET}"
        fi

        git_info="${worktree_info}${git_status}${indicators}"
    fi
fi

# Get current time in 24h format
current_time=$(date '+%H:%M')

# Memory indicator - show 󰈙 if GEMINI.md or AGENTS.md exists in workspace
memory_indicator=""
if [ -f "$workspace_dir/GEMINI.md" ] || [ -f "$workspace_dir/AGENTS.md" ]; then
    memory_indicator=" ${C_MUTED}󰈙${C_RESET}"
fi

# Build status line
version_segment=""
if [ -n "$agy_version" ]; then
    version_segment=" ${C_SEPARATOR}•${C_RESET} ${C_MUTED}${agy_version}${C_RESET}"
fi
output="${C_GOLD}${current_time}${C_RESET}${version_segment} ${C_SEPARATOR}•${C_RESET} ${model_display}${memory_indicator} ${C_SEPARATOR}•${C_RESET} ${context_info} ${C_SEPARATOR}•${C_RESET} ${rate_display} ${C_SEPARATOR}•${C_RESET} ${C_TEAL_SOFT}${short_path}${C_RESET}${git_info}"

printf "%b" "$output"
