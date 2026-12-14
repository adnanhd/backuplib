# common.sh - Shared utilities for borg-up and rsnap
#
# This file is sourced by the main scripts and command modules.
# It provides common utility functions used across both tools.

# Exit codes
readonly EXIT_SUCCESS=0
readonly EXIT_ERROR=1
readonly EXIT_INVALID_ARGS=2
readonly EXIT_CONFIG_ERROR=3
readonly EXIT_OPERATION_FAILED=4

# Default excludes for backups
readonly DEFAULT_EXCLUDES=(".cache" "tmp" "__pycache__")

# Config file names
readonly CONFIG_BORG=".borgbackup"
readonly CONFIG_RSNAP=".myrsyncbackup"

# Cleanup registry for trap handlers
_CLEANUP_ITEMS=()

# -----------------------------------------------------------------------------
# die: Print error message to stderr and exit
# Usage: die "error message" [exit_code]
# -----------------------------------------------------------------------------
die() {
    echo "Error: $1" >&2
    exit "${2:-$EXIT_ERROR}"
}

# -----------------------------------------------------------------------------
# warn: Print warning message to stderr
# Usage: warn "warning message"
# -----------------------------------------------------------------------------
warn() {
    echo "Warning: $1" >&2
}

# -----------------------------------------------------------------------------
# find_repo_root: Search upward from a given directory for a config file
# Usage: find_repo_root <start_dir> <config_file>
# Returns: Prints the repository root path; returns 0 on success, 1 on failure
# -----------------------------------------------------------------------------
find_repo_root() {
    local dir config_file
    dir=$(realpath "$1")
    config_file="$2"
    while [ "$dir" != "/" ]; do
        if [ -f "$dir/$config_file" ]; then
            echo "$dir"
            return 0
        fi
        dir=$(dirname "$dir")
    done
    return 1
}

# -----------------------------------------------------------------------------
# find_parent_repo: Search upward from parent of given dir for a config file
# Usage: find_parent_repo <current_repo_dir> <config_file>
# Returns: Prints the parent repository path; returns 0 on success, 1 on failure
# -----------------------------------------------------------------------------
find_parent_repo() {
    local current_repo parent_dir config_file
    current_repo=$(realpath "$1")
    config_file="$2"
    parent_dir=$(dirname "$current_repo")
    while [ "$parent_dir" != "/" ]; do
        if [ -f "$parent_dir/$config_file" ]; then
            echo "$parent_dir"
            return 0
        fi
        parent_dir=$(dirname "$parent_dir")
    done
    return 1
}

# -----------------------------------------------------------------------------
# require_config: Source config file and validate required variables
# Usage: require_config <config_file> <var1> [var2] ...
# Exits with error if config file missing or required variables not defined
# -----------------------------------------------------------------------------
require_config() {
    local config_file="$1"
    shift

    if [ ! -f "$config_file" ]; then
        die "Configuration file '$config_file' not found." $EXIT_CONFIG_ERROR
    fi

    source "$config_file"

    for var in "$@"; do
        if [ -z "${!var:-}" ]; then
            die "Invalid config file. It must define $var." $EXIT_CONFIG_ERROR
        fi
    done
}

# -----------------------------------------------------------------------------
# select_from_list: Interactive selection from a numbered list
# Usage: select_from_list <prompt> <array_name> [<item_type>]
# Sets: SELECTED_INDEX (0-based) and SELECTED_VALUE on success
# Returns: 0 on success, 1 on empty list or invalid selection
# -----------------------------------------------------------------------------
select_from_list() {
    local prompt="$1"
    local -n items_ref="$2"
    local item_type="${3:-item}"
    local i=1

    if [ ${#items_ref[@]} -eq 0 ]; then
        echo "No ${item_type}s available."
        return 1
    fi

    for item in "${items_ref[@]}"; do
        echo "  $i) $item"
        ((i++))
    done

    local choice
    read -rp "$prompt" choice

    if ! [[ "$choice" =~ ^[0-9]+$ ]] || [ "$choice" -lt 1 ] || [ "$choice" -gt "${#items_ref[@]}" ]; then
        echo "Invalid selection."
        return 1
    fi

    SELECTED_INDEX=$((choice - 1))
    SELECTED_VALUE="${items_ref[$SELECTED_INDEX]}"
    return 0
}

# -----------------------------------------------------------------------------
# select_multiple_from_list: Interactive selection of multiple items
# Usage: select_multiple_from_list <prompt> <array_name> [<item_type>]
# Sets: SELECTED_INDICES (array of 0-based indices) on success
# Returns: 0 on success, 1 on empty list or invalid selection
# -----------------------------------------------------------------------------
select_multiple_from_list() {
    local prompt="$1"
    local -n items_ref="$2"
    local item_type="${3:-item}"
    local i=1 total="${#items_ref[@]}"

    if [ "$total" -eq 0 ]; then
        echo "No ${item_type}s available."
        return 1
    fi

    for item in "${items_ref[@]}"; do
        echo "  $i) $item"
        ((i++))
    done

    local selection
    read -rp "$prompt" selection

    # Handle 'all' selection
    if [ "$selection" = "all" ]; then
        SELECTED_INDICES=()
        for (( i = 0; i < total; i++ )); do
            SELECTED_INDICES+=("$i")
        done
        return 0
    fi

    # Parse space-separated indices
    local indices=($selection)
    SELECTED_INDICES=()

    for index in "${indices[@]}"; do
        if ! [[ "$index" =~ ^[0-9]+$ ]]; then
            echo "Invalid input: '$index' is not a number."
            return 1
        fi
        if [ "$index" -lt 1 ] || [ "$index" -gt "$total" ]; then
            echo "Invalid selection: $index is out of range (1-$total)."
            return 1
        fi
        SELECTED_INDICES+=($((index - 1)))
    done

    return 0
}

# -----------------------------------------------------------------------------
# build_exclude_params: Build exclusion parameters for backup tools
# Usage: build_exclude_params <tool_type> [excludes_array_name]
# Sets: EXCLUDE_PARAMS array with properly formatted exclude flags
# tool_type: "borg" or "rsync"
# -----------------------------------------------------------------------------
build_exclude_params() {
    local tool_type="$1"
    local excludes_var="${2:-}"
    EXCLUDE_PARAMS=()

    local -a excludes
    if [ -n "$excludes_var" ] && declare -p "$excludes_var" &>/dev/null; then
        local -n excludes_ref="$excludes_var"
        excludes=("${excludes_ref[@]}")
    elif declare -p EXCLUDES &>/dev/null 2>&1; then
        excludes=("${EXCLUDES[@]}")
    else
        excludes=("${DEFAULT_EXCLUDES[@]}")
    fi

    case "$tool_type" in
        borg)
            for ex in "${excludes[@]}"; do
                EXCLUDE_PARAMS+=("--exclude" "$ex")
            done
            ;;
        rsync)
            for ex in "${excludes[@]}"; do
                EXCLUDE_PARAMS+=("--exclude=$ex")
            done
            ;;
        *)
            die "Unknown tool type: $tool_type" $EXIT_INVALID_ARGS
            ;;
    esac
}

# -----------------------------------------------------------------------------
# parse_timestamp: Convert backup timestamp format to epoch seconds
# Usage: parse_timestamp "2024-01-15_10:30:00"
# Returns: Epoch seconds, or 0 if parsing fails
# -----------------------------------------------------------------------------
parse_timestamp() {
    local timestamp="$1"
    local formatted
    formatted=$(echo "$timestamp" | tr '_' ' ')
    date -d "$formatted" +%s 2>/dev/null || echo 0
}

# -----------------------------------------------------------------------------
# register_cleanup: Register a path for cleanup on exit
# Usage: register_cleanup "/path/to/temp/dir"
# -----------------------------------------------------------------------------
register_cleanup() {
    _CLEANUP_ITEMS+=("$1")
}

# -----------------------------------------------------------------------------
# run_cleanup: Execute cleanup of registered items
# Usage: Called automatically by trap, or manually
# -----------------------------------------------------------------------------
run_cleanup() {
    for item in "${_CLEANUP_ITEMS[@]}"; do
        if [ -d "$item" ]; then
            rm -rf "$item" 2>/dev/null || true
        elif [ -f "$item" ]; then
            rm -f "$item" 2>/dev/null || true
        fi
    done
    _CLEANUP_ITEMS=()
}

# -----------------------------------------------------------------------------
# setup_cleanup_trap: Set up EXIT trap for automatic cleanup
# Usage: setup_cleanup_trap
# -----------------------------------------------------------------------------
setup_cleanup_trap() {
    trap run_cleanup EXIT
}

# -----------------------------------------------------------------------------
# confirm_action: Prompt user for yes/no confirmation
# Usage: confirm_action "Do you want to proceed"
# Returns: 0 if confirmed (y/Y), 1 otherwise
# -----------------------------------------------------------------------------
confirm_action() {
    local prompt="$1"
    local ans
    read -rp "${prompt} [yN]? " ans
    [[ "$ans" =~ ^[Yy]$ ]]
}

# -----------------------------------------------------------------------------
# validate_positive_int: Check if value is a positive integer
# Usage: validate_positive_int "$value" || die "Invalid number"
# Returns: 0 if valid positive integer, 1 otherwise
# -----------------------------------------------------------------------------
validate_positive_int() {
    [[ "$1" =~ ^[0-9]+$ ]] && [ "$1" -gt 0 ]
}

# -----------------------------------------------------------------------------
# reject_options: Refuse option arguments for a command that takes none
# Usage: reject_options <command> "$@"
# -h/--help prints the caller's usage and exits 0; any other argument that
# starts with '-' exits with EXIT_INVALID_ARGS before the command does
# anything, so a mistyped flag never becomes a path, a name or a real run.
# -----------------------------------------------------------------------------
reject_options() {
    local cmd="$1"
    shift
    local arg
    for arg in "$@"; do
        case "$arg" in
            -h|--help)
                usage 0
                ;;
            -*)
                die "$cmd: unknown option '$arg'" $EXIT_INVALID_ARGS
                ;;
        esac
    done
}

# -----------------------------------------------------------------------------
# tool_dir and escaped are copies of those of backuplib's common.sh; PROG is
# set by each dispatcher.
# -----------------------------------------------------------------------------
# help_print [VERB]: the help of PROG, or of its command VERB, in the layout
# of systemctl --help. COMMANDS holds the rows "group|synopsis|description",
# OPTIONS the rows "option|description" and, for an option a command
# describes in its own words, "verb option|description"; ARGUMENTS, if set,
# the rows "verb|argument|description". PROG's help: the synopsis line,
# ABOUT, the commands under a "<group> Commands:" heading each, in the order
# the groups first appear, then -h --help and every option. VERB's help: its
# synopsis line, with [OPTION...] for its options when the line would pass
# column 79, its description, the commands nested under it, its arguments,
# then -h --help and its options. Both end with the man page. A description
# starts at column 31 and folds at column 79; synopsis words past column 27
# go on lines indented by four.
help_print() {
    {
        printf 'C|%s\n' "${COMMANDS[@]}"
        printf 'O|%s\n' "-h --help|Show this help" "${OPTIONS[@]}"
        [ -z "${ARGUMENTS+set}" ] || printf 'A|%s\n' "${ARGUMENTS[@]}"
    } | LC_ALL=C awk -F '|' -v prog="$PROG" -v about="$ABOUT" -v verb="${1:-}" '
        function words(s, out,    n, i, c, depth, w) {
            n = 0; w = ""; depth = 0
            for (i = 1; i <= length(s); i++) {
                c = substr(s, i, 1)
                if (c == "[") depth++
                if (c == "]") depth--
                if (c == " " && depth == 0) { if (w != "") out[++n] = w; w = "" }
                else w = w c
            }
            if (w != "") out[++n] = w
            return n
        }
        function entry(head, args, text,    n, i, k, w, left, nl, right, nr, line) {
            nl = 1; left[1] = head
            n = words(args, w)
            for (i = 1; i <= n; i++) {
                if (length(left[nl]) + 1 + length(w[i]) <= 27) left[nl] = left[nl] " " w[i]
                else left[++nl] = "  " w[i]
            }
            nr = 0; line = ""
            n = split(text, w, " ")
            for (i = 1; i <= n; i++) {
                if (line != "" && length(line) + 1 + length(w[i]) <= 48) line = line " " w[i]
                else { if (line != "") right[++nr] = line; line = w[i] }
            }
            if (line != "") right[++nr] = line
            for (i = 1; i <= nl; i++) {
                if (length(left[i]) > 27 && i <= nr) {
                    for (k = nr; k >= i; k--) right[k + 1] = right[k]
                    right[i] = ""; nr++
                }
            }
            for (i = 1; i <= (nl > nr ? nl : nr); i++) {
                line = sprintf("  %-29s%s", i <= nl ? left[i] : "", i <= nr ? right[i] : "")
                sub(/ +$/, "", line)
                print line
            }
        }
        function option(name, text) {
            entry((name ~ /^--/ ? "   " : "") name, "", text)
        }
        function names(field, name,    w, n, i) {
            n = split(field, w, " ")
            for (i = 1; i <= n; i++) if (w[i] == name) return 1
            return 0
        }
        # the rows whose command words are PREFIX or begin with "PREFIX ",
        # all with PREFIX "", under their group headings
        function commands(prefix,    g, i, seen, order, groups) {
            groups = 0
            for (i = 1; i <= nc; i++) {
                if (prefix != "" && index(head[i], prefix " ") != 1) continue
                if (!(group[i] in seen)) { seen[group[i]] = 1; order[++groups] = group[i] }
            }
            for (g = 1; g <= groups; g++) {
                printf "\n%s Commands:\n", order[g]
                for (i = 1; i <= nc; i++) {
                    if (group[i] != order[g] || prefix != "" && index(head[i], prefix " ") != 1) continue
                    entry(head[i], args[i], desc[i])
                }
            }
        }
        $1 == "C" {
            n = words($3, w)
            nc++; group[nc] = $2; desc[nc] = $4; head[nc] = w[1]; args[nc] = ""
            for (j = 2; j <= n && w[j] ~ /^[a-z][a-z-]*$/; j++) head[nc] = head[nc] " " w[j]
            for (; j <= n; j++) args[nc] = args[nc] (args[nc] == "" ? "" : " ") w[j]
        }
        $1 == "O" && $2 ~ /^-/ { no++; opt[no] = $2; odesc[no] = $3 }
        $1 == "O" && $2 !~ /^-/ {
            nv++; vverb[nv] = substr($2, 1, index($2, " ") - 1)
            vopt[nv] = substr($2, index($2, " ") + 1); vdesc[nv] = $3
        }
        $1 == "A" && $2 != "" { na++; averb[na] = $2; aname[na] = $3; adesc[na] = $4 }
        END {
            if (verb == "") {
                printf "%s [OPTION...] COMMAND ...\n\n%s\n", prog, about
                commands("")
                print "\nOptions:"
                for (i = 1; i <= no; i++) option(opt[i], odesc[i])
                printf "\nSee the %s(1) man page for details.\n", prog
                exit
            }
            for (r = 1; r <= nc && head[r] != verb; r++) ;
            line = prog " " verb (args[r] == "" ? "" : " " args[r])
            n = words(args[r], w)
            if (length(line) > 79) {
                line = prog " " verb " [OPTION...]"
                for (j = 1; j <= n; j++) if (w[j] !~ /^\[-/) line = line " " w[j]
            }
            printf "%s\n\n%s.\n", line, desc[r]
            commands(verb)
            for (i = 1; i <= na; i++) {
                if (averb[i] != verb) continue
                if (!shown++) print "\nArguments:"
                entry(aname[i], "", adesc[i])
            }
            print "\nOptions:"
            option(opt[1], odesc[1])
            for (j = 1; j <= n; j++) {
                if (w[j] !~ /^\[-/) continue
                name = substr(w[j], 2); sub(/[] ].*$/, "", name)
                for (i = 1; i <= nv && !(vverb[i] == verb && names(vopt[i], name)); i++) ;
                if (i <= nv) { option(vopt[i], vdesc[i]); continue }
                for (i = 2; i <= no && !names(opt[i], name); i++) ;
                if (i <= no) option(opt[i], odesc[i])
            }
            printf "\nSee the %s(1) man page for details.\n", prog
        }'
}

# tool_dir KIND [path|source|record]: the KIND directory of PROG, KIND one
# of cache, state, config, data: <TOOL>_<KIND>_DIR (env), else
# $XDG_<KIND>_HOME/PROG (xdg), else ~/.cache, ~/.local/state, ~/.config or
# ~/.local/share, then /PROG (default); <TOOL> is PROG upper-cased with - as
# _. Prints the path, where it came from, or the record
# "KIND<TAB>path<TAB>source" of list config.
tool_dir() {
    local kind="$1" tool var xdg base path source
    tool="${PROG^^}"
    var="${tool//-/_}_${kind^^}_DIR"
    case "$kind" in
        cache) xdg=XDG_CACHE_HOME base=.cache ;;
        state) xdg=XDG_STATE_HOME base=.local/state ;;
        config) xdg=XDG_CONFIG_HOME base=.config ;;
        data) xdg=XDG_DATA_HOME base=.local/share ;;
        *) die "tool_dir: no such kind '$kind'" ;;
    esac
    if [ -n "${!var:-}" ]; then
        path="${!var}" source=env
    elif [[ "${!xdg:-}" == /* ]]; then
        path="${!xdg}/$PROG" source=xdg
    else
        path="$HOME/$base/$PROG" source=default
    fi
    case "${2:-path}" in
        path) printf '%s\n' "$path" ;;
        source) printf '%s\n' "$source" ;;
        record) printf '%s\t%s\t%s\n' "$kind" "$(escaped "$path")" "$source" ;;
    esac
}

# An awk function for every record printer, run with LC_ALL=C: esc writes a
# path the way tierctl writes a record field, a backslash, tab, newline and
# carriage return as \\, \t, \n and \r, and each other control byte and each
# byte that is no part of a UTF-8 character as \xNN.
AWK_ESCAPE='
function esc(s,    out, i, n, c, b, m) {
    if (s !~ /[\001-\037\\\177-\377]/) return s
    if (!esc_ord[" "]) for (i = 1; i < 256; i++) esc_ord[sprintf("%c", i)] = i
    n = length(s); out = ""
    for (i = 1; i <= n; i++) {
        c = substr(s, i, 1); b = esc_ord[c]
        if (c == "\\") out = out "\\\\"
        else if (c == "\t") out = out "\\t"
        else if (c == "\n") out = out "\\n"
        else if (c == "\r") out = out "\\r"
        else if (b < 32 || b == 127) out = out sprintf("\\x%02x", b)
        else if (b < 128) out = out c
        else if ((m = esc_utf8(s, i, n))) { out = out substr(s, i, m); i += m - 1 }
        else out = out sprintf("\\x%02x", b)
    }
    return out
}
function esc_utf8(s, i, n,    b, m, lo, hi, k, c) {
    b = esc_ord[substr(s, i, 1)]
    if (b >= 194 && b <= 223) m = 2; else if (b >= 224 && b <= 239) m = 3; else if (b >= 240 && b <= 244) m = 4; else return 0
    if (i + m - 1 > n) return 0
    lo = b == 224 ? 160 : b == 240 ? 144 : 128; hi = b == 237 ? 159 : b == 244 ? 143 : 191
    c = esc_ord[substr(s, i + 1, 1)]; if (c < lo || c > hi) return 0
    for (k = 2; k < m; k++) { c = esc_ord[substr(s, i + k, 1)]; if (c < 128 || c > 191) return 0 }
    return m
}'

# escaped TEXT: TEXT written the way esc writes a path in a record
escaped() {
    TEXT="$1" LC_ALL=C awk "$AWK_ESCAPE"'BEGIN { print esc(ENVIRON["TEXT"]) }'
}
