# common.sh - shared functions of archivectl and snapshotctl
#
# Sourced by each tool's dispatcher, which sets PROG (the tool's name),
# CONFIG (its configuration file), IGNORE (its ignore file) and SCRIPT_PATH,
# and defines usage; each command's module defines show_help, its own help.

readonly EXIT_ERROR=1
readonly EXIT_INVALID_ARGS=2
readonly EXIT_CONFIG_ERROR=3

# Patterns left out of a backup when the source has no ignore file
readonly DEFAULT_EXCLUDES=(".cache" "tmp" "__pycache__")

# Set by open_log only, so that a dry run never writes a log
LOG_FILE=""

# die MESSAGE [STATUS]: print MESSAGE on stderr and exit with STATUS (1)
die() {
    echo "$PROG: $1" >&2
    exit "${2:-$EXIT_ERROR}"
}

# say MESSAGE: print MESSAGE on stderr and append it to LOG_FILE, if open,
# after the time and [PID], the run's process id, as rsync writes its lines
say() {
    echo "$PROG: $1" >&2
    if [ -n "$LOG_FILE" ]; then
        echo "$(date '+%Y-%m-%dT%H:%M:%S') [$$] $1" >>"$LOG_FILE"
    fi
}

# safe_name PATH: PATH as one file name that no other path shares: the
# leading / dropped, every other / written __, % as %25, a newline as %0A,
# and an _ that begins or ends a component or stands next to another _ as
# %5F, so that __ always stands for a /; / itself is %2F, and a ! that
# begins the name %21. A name longer
# than 199 bytes becomes its first 135 bytes, ~ and the SHA-256 of PATH,
# 200 bytes, which leaves room under NAME_MAX for a suffix and no short
# name can equal.
safe_name() {
    local LC_ALL=C path="${1#/}" name="" c i
    [ -n "$path" ] || name=%2F
    for ((i = 0; i < ${#path}; i++)); do
        c="${path:i:1}"
        case "$c" in
            /) name+=__ ;;
            %) name+=%25 ;;
            $'\n') name+=%0A ;;
            !) if [ "$i" -eq 0 ]; then name+=%21; else name+=!; fi ;;
            _)
                if [ "$i" -eq 0 ] || [ "$i" -eq $((${#path} - 1)) ] ||
                   [[ "${path:i-1:1}" == [/_] || "${path:i+1:1}" == [/_] ]]; then
                    name+=%5F
                else
                    name+=_
                fi
                ;;
            *) name+="$c" ;;
        esac
    done
    shorten "$name" "$1"
}

# shorten NAME PATH: NAME, or past 199 bytes its first 135 bytes, ~ and the
# SHA-256 of PATH
shorten() {
    local LC_ALL=C name="$1"
    if [ ${#name} -gt 199 ]; then
        name="${name:0:135}~$(printf '%s' "$2" | sha256sum | cut -c1-64)"
    fi
    printf '%s\n' "$name"
}

# storage_for ROOT DIR: the storage path under ROOT for the source DIR, named by safe_name
storage_for() {
    printf '%s\n' "$1/$(safe_name "$2")"
}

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
# of cache, state, config, data: <TOOL>_<KIND>_DIR (env), else for cache
# only $SDMR_CACHE_HOME/PROG (sdmr), else $XDG_<KIND>_HOME/PROG (xdg), else
# ~/.cache, ~/.local/state, ~/.config or ~/.local/share, then /PROG
# (default); <TOOL> is PROG upper-cased with - as _; a relative SDMR_CACHE_HOME
# or XDG variable is ignored. Prints the path, where it came from, or the
# record "KIND<TAB>path<TAB>source" of list config.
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
    elif [ "$kind" = cache ] && [[ "${SDMR_CACHE_HOME:-}" == /* ]]; then
        path="$SDMR_CACHE_HOME/$PROG" source=sdmr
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

# default_root KIND: where storage goes when the environment names no root:
# <KIND>_BACKUP_ROOT as the file config in the config directory sets it,
# else the data directory
default_root() {
    local key="${1^^}_BACKUP_ROOT" file root=""
    file="$(tool_dir config)/config"
    if [ -f "$file" ]; then
        check_keys "$file" "$key" HUMAN_READABLE
        root=$(source "$file" >/dev/null && printf '%s' "${!key:-}") ||
            die "cannot read $file." $EXIT_CONFIG_ERROR
    fi
    printf '%s\n' "${root:-$(tool_dir data)}"
}

# human_setting KIND: HUMAN_READABLE, true or false, as the file config in
# the config directory sets it, else nothing; that file may set it and
# <KIND>_BACKUP_ROOT alone, and HUMAN_READABLE no other value
human_setting() {
    local file value=""
    file="$(tool_dir config)/config"
    [ -f "$file" ] || return 0
    check_keys "$file" "${1^^}_BACKUP_ROOT" HUMAN_READABLE
    value=$(unset HUMAN_READABLE && source "$file" >/dev/null && printf '%s' "${HUMAN_READABLE:-}") ||
        die "cannot read $file." $EXIT_CONFIG_ERROR
    case "$value" in
        ""|true|false) printf '%s' "$value" ;;
        *) die "$file: HUMAN_READABLE cannot be '$value'$(spelling_hint "$value" true false)" $EXIT_CONFIG_ERROR ;;
    esac
}

# human_record KIND: the record "HUMAN_READABLE<TAB>value<TAB>source" of
# list config, its source config when the file config sets it, else default
human_record() {
    local value
    value=$(human_setting "$1") || exit $?
    printf 'HUMAN_READABLE\t%s\t%s\n' "${value:-true}" "$([ -n "$value" ] && echo config || echo default)"
}

# units KIND FLAG: export HUMAN=true, the byte counts of records in IEC
# units, when FLAG is true, as --human-readable makes it, or while stdout
# is a terminal unless human_setting KIND is false; else HUMAN=false. Run
# it outside the pipe that prints.
units() {
    local value
    value=$(human_setting "$1") || exit $?
    HUMAN=false
    if [ "$2" = true ] || { [ -t 1 ] && [ "$value" != false ]; }; then
        HUMAN=true
    fi
    export HUMAN
}

# in_units FIELD...: the records on stdin with each FIELD, a byte count, as
# size of AWK_HUMAN shows it; as they are while HUMAN is not true
in_units() {
    if [ "${HUMAN:-false}" != true ]; then
        cat
        return
    fi
    FIELDS="$*" LC_ALL=C awk -F '\t' -v OFS='\t' "$AWK_HUMAN"'
        BEGIN { n = split(ENVIRON["FIELDS"], f, " ") }
        { for (i = 1; i <= n; i++) if (f[i] <= NF) $f[i] = size($f[i]); print }'
}

# open_log: log this run to <state directory>/<REPO_ROOT as a name>.log,
# readable by the user only
open_log() {
    local dir
    dir=$(tool_dir state)
    LOG_FILE="$dir/$(safe_name "$REPO_ROOT").log"
    ( umask 077 && mkdir -p "$dir" && : >>"$LOG_FILE" )
    chmod 700 "$dir"
    chmod 600 "$LOG_FILE"
}

# write_config FILE NAME=VALUE...: write the configuration FILE for
# REPO_ROOT, every value quoted for the shell that sources it, into a new
# file moved in its place, so that a run reading FILE meanwhile reads it whole
write_config() {
    local file="$1" pair tmp
    shift
    tmp=$(mktemp -- "$file.XXXXXX")
    {
        printf '# Backup repository configuration for %q\n' "$REPO_ROOT"
        for pair in "$@"; do
            printf '%s=%q\n' "${pair%%=*}" "${pair#*=}"
        done
    } >"$tmp"
    chmod "$(printf '%o' $((0666 & ~8#$(umask))))" -- "$tmp"
    mv -f -- "$tmp" "$file"
}

# lock_file PATH: the file in the state directory that locks PATH, for a
# PATH beside which no lock file may go, as a source or a repository
lock_file() {
    printf '%s/%s.lock\n' "$(tool_dir state)" "$(safe_name "$1")"
}

# hold LOCK WHAT [shared]: HELD, a descriptor of the file LOCK, made with
# its directory when missing, readable by its owner only, locked by this
# run alone or, with shared, with other readers, who open it for reading
# only; while another run holds it, "PROG: waiting for WHAT" goes to
# stderr and the run waits. Fails when LOCK cannot be opened.
hold() {
    [ -d "$(dirname -- "$1")" ] || ( umask 077 && mkdir -p -- "$(dirname -- "$1")" ) || return
    [ -e "$1" ] || ( umask 077 && : >>"$1" ) || return
    if [ "${3:-}" = shared ] && [ -f "$1" ]; then
        exec {HELD}<"$1" || return
    else
        exec {HELD}>>"$1" || return
    fi
    wait_for "$2" "${3:-}"
}

# hold_dir DIR WHAT [shared]: hold for the directory DIR itself, which is
# not made; fails, saying nothing, when DIR cannot be opened
hold_dir() {
    { exec {HELD}<"$1"; } 2>/dev/null || return
    wait_for "$2" "${3:-}"
}

# wait_for WHAT [shared]: lock HELD as hold says
wait_for() {
    local mode=--exclusive
    [ "${2:-}" != shared ] || mode=--shared
    flock -n "$mode" "$HELD" || { say "waiting for $1"; flock "$mode" "$HELD"; }
}

# release FD: give back the lock on the descriptor FD that hold gave
release() {
    local fd="$1"
    exec {fd}>&-
}

# hold_tree DIR [shared|read]: TREE_FD, a descriptor holding the lock of
# the directory tree DIR, lock_file of its real path, for a run that
# writes in it alone, with shared for one that reads it, and with read
# shared too, but only when a run has made the lock file, so that a run
# that writes nothing makes none and TREE_FD is empty then
hold_tree() {
    local dir lock
    TREE_FD=""
    dir=$(realpath -m -- "$1")
    lock=$(lock_file "$dir")
    case "${2:-}" in
        read) [ -f "$lock" ] || return 0; hold "$lock" "$dir" shared ;;
        shared) hold "$lock" "$dir" shared ;;
        *) hold "$lock" "$dir" ;;
    esac || die "cannot lock $dir."
    TREE_FD=$HELD
}

# release_tree: give back the lock hold_tree took
release_tree() {
    [ -z "${TREE_FD:-}" ] || release "$TREE_FD"
    TREE_FD=""
}

# find_repo_root DIR NAME: the nearest directory at or above DIR holding NAME
find_repo_root() {
    local dir
    dir=$(realpath "$1")
    while [ "$dir" != / ]; do
        if [ -f "$dir/$2" ]; then
            echo "$dir"
            return 0
        fi
        dir=$(dirname "$dir")
    done
    return 1
}

# spelling_hint WORD CANDIDATE...: "; did you mean CANDIDATE?" for the
# candidate fewest edits away from WORD, a swap of two neighbours one
# edit, at most a third of WORD's length (one at least), or nothing
spelling_hint() {
    local word="$1"
    shift
    [ $# -gt 0 ] || return 0
    printf '%s\n' "$@" | WORD="$word" LC_ALL=C awk '
        BEGIN { word = ENVIRON["WORD"] }
        function edits(a, b,    i, j, m, n, d, cost) {
            m = length(a); n = length(b)
            for (i = 0; i <= m; i++) d[i, 0] = i
            for (j = 0; j <= n; j++) d[0, j] = j
            for (i = 1; i <= m; i++)
                for (j = 1; j <= n; j++) {
                    cost = substr(a, i, 1) != substr(b, j, 1)
                    d[i, j] = d[i - 1, j - 1] + cost
                    if (d[i - 1, j] + 1 < d[i, j]) d[i, j] = d[i - 1, j] + 1
                    if (d[i, j - 1] + 1 < d[i, j]) d[i, j] = d[i, j - 1] + 1
                    if (i > 1 && j > 1 && substr(a, i, 1) == substr(b, j - 1, 1) &&
                        substr(a, i - 1, 1) == substr(b, j, 1) && d[i - 2, j - 2] + 1 < d[i, j])
                        d[i, j] = d[i - 2, j - 2] + 1
                }
            return d[m, n]
        }
        { d = edits(word, $0); if (best == "" || d < fewest) { best = $0; fewest = d } }
        END {
            limit = int(length(word) / 3); if (limit < 1) limit = 1
            if (best != "" && fewest <= limit) printf "; did you mean %s?", best
        }'
}

# check_keys FILE KEY...: dies with status 3 when a line of FILE sets a
# variable that is none of the KEYs, naming the nearest key
check_keys() {
    local file="$1" name
    shift
    while IFS= read -r name; do
        [[ " $* " == *" $name "* ]] ||
            die "$file: unknown key $name$(spelling_hint "$name" "$@")" $EXIT_CONFIG_ERROR
    done < <(sed -nE 's/^[[:space:]]*(export[[:space:]]+)?([A-Za-z_][A-Za-z0-9_]*)[+]?=.*/\2/p' -- "$file")
}

# print_version: "PROG VERSION (COMMIT DATE)": INSTALLED_VERSION, which make
# install stamps into the installed dispatcher, or else, for the checkout
# that holds SCRIPT_PATH, its newest v tag, its commit, -dirty when a
# tracked file differs from it, and the commit's date
print_version() {
    local dir tag stamp
    local -a git
    if [ -n "${INSTALLED_VERSION:-}" ]; then
        printf '%s %s\n' "$PROG" "$INSTALLED_VERSION"
        return
    fi
    dir=$(dirname "$SCRIPT_PATH")
    git=(git --no-optional-locks -C "$dir")
    stamp=$("${git[@]}" log -1 --format='%h %cs' 2>/dev/null) ||
        die "$dir is no git checkout and the copy has no installed version."
    tag=$("${git[@]}" describe --tags --abbrev=0 --match 'v[0-9]*' 2>/dev/null) || tag=v0.0.0
    [ -z "$("${git[@]}" status --porcelain --untracked-files=no)" ] || stamp="${stamp/ /-dirty }"
    printf '%s %s (%s)\n' "$PROG" "${tag#v}" "$stamp"
}

# require_config FILE VAR...: source FILE, which must set every VAR and,
# when the tool lists them in CONFIG_KEYS, no other key
require_config() {
    local file="$1" var
    shift
    [ -f "$file" ] || die "configuration file '$file' not found." $EXIT_CONFIG_ERROR
    [ -z "${CONFIG_KEYS+set}" ] || check_keys "$(realpath -s -- "$file")" "${CONFIG_KEYS[@]}"
    source "$file"
    for var in "$@"; do
        [ -n "${!var:-}" ] || die "$file must set $var." $EXIT_CONFIG_ERROR
    done
}

# enter_repo VAR...: change into REPO_ROOT, the nearest directory at or
# above this one holding CONFIG, and read CONFIG, which must set every VAR
enter_repo() {
    REPO_ROOT=$(find_repo_root "$(pwd)" "$CONFIG") ||
        die "no $CONFIG in the current directory or its parents."
    cd "$REPO_ROOT"
    require_config "$CONFIG" "$@"
}

# ignore_lines: the patterns of REPO_ROOT/IGNORE, one a line as written,
# blank lines and lines starting with # left out; DEFAULT_EXCLUDES when the
# source has no ignore file
ignore_lines() {
    if [ -f "$REPO_ROOT/$IGNORE" ]; then
        sed -e 's/[[:space:]]*$//' -e '/^$/d' -e '/^#/d' "$REPO_ROOT/$IGNORE"
    else
        printf '%s\n' "${DEFAULT_EXCLUDES[@]}"
    fi
}

# ignore_pattern borg|rsync LINE: LINE of an ignore file as the tool's
# pattern, read as .gitignore reads it: a pattern with no / matches a name
# at any depth, one with a / at the start or inside matches from the
# source's top, a trailing / is dropped for borg, which cannot say
# directory only; a borg pattern with its style prefix (sh:, fm:, re:,
# pp:, pf:) is passed as it is; for rsync a line starting with ! keeps its
# ! before the pattern of the rest, a pattern to let back in
ignore_pattern() {
    local line="$2" bare
    case "$1:$line" in
        borg:sh:*|borg:fm:*|borg:re:*|borg:pp:*|borg:pf:*) printf '%s\n' "$line"; return ;;
        rsync:!*) printf '!%s\n' "$(ignore_pattern rsync "${line#!}")"; return ;;
    esac
    bare="${line%/}"
    case "$1:$bare" in
        borg:/*) printf 'sh:%s\n' "${bare#/}" ;;
        borg:*/*) printf 'sh:%s\n' "$bare" ;;
        borg:*) printf 'sh:**/%s\n' "$bare" ;;
        rsync:/*) printf '%s\n' "$line" ;;
        rsync:*/*) printf '/%s\n' "$line" ;;
        rsync:*) printf '%s\n' "$line" ;;
    esac
}

# build_exclude_params borg|rsync: EXCLUDE_PATTERNS, the lines of the ignore
# file (or DEFAULT_EXCLUDES) as the tool's patterns, and EXCLUDE_PARAMS,
# the options that leave them out. git takes the last line that matches a
# path and rsync the first rule, so rsync gets the lines last first, a !
# line as --include; with one, a directory that holds nothing let back in
# is left out too (--prune-empty-dirs), as git keeps no empty directory.
build_exclude_params() {
    local line pattern i negated=false
    EXCLUDE_PATTERNS=()
    while IFS= read -r line; do
        EXCLUDE_PATTERNS+=("$(ignore_pattern "$1" "$line")")
    done < <(ignore_lines)
    EXCLUDE_PARAMS=()
    if [ "$1" = borg ]; then
        for pattern in "${EXCLUDE_PATTERNS[@]}"; do
            EXCLUDE_PARAMS+=(--exclude "$pattern")
        done
        return 0
    fi
    for ((i = ${#EXCLUDE_PATTERNS[@]} - 1; i >= 0; i--)); do
        pattern="${EXCLUDE_PATTERNS[i]}"
        if [[ "$pattern" == '!'* ]]; then
            EXCLUDE_PARAMS+=(--include="${pattern#!}")
            negated=true
        else
            EXCLUDE_PARAMS+=(--exclude="$pattern")
        fi
    done
    [ "$negated" = false ] || EXCLUDE_PARAMS+=(--prune-empty-dirs)
}

# reject_options CMD ARG...: -h prints the command's help, any other argument is refused
reject_options() {
    local cmd="$1"
    shift
    case "${1:-}" in
        "") ;;
        -h|--help) show_help ;;
        *) die "$cmd takes no arguments: '$1'" $EXIT_INVALID_ARGS ;;
    esac
}

# human_option CMD ARG...: for a command whose one option is
# --human-readable: HUMAN_FLAG=true with it, -h prints its help, and any
# other argument is refused naming the nearest option
human_option() {
    local cmd="$1"
    shift
    HUMAN_FLAG=false
    while [ $# -gt 0 ]; do
        case "$1" in
            --human-readable) HUMAN_FLAG=true ;;
            -h|--help) show_help ;;
            *) die "$cmd: unknown argument '$1'$(spelling_hint "$1" --human-readable -h --help)" $EXIT_INVALID_ARGS ;;
        esac
        shift
    done
}

# parse_select_options ARG...: SELECT_OLDER and SELECT_NEWER in days,
# SELECT_FIRST, SELECT_LAST and SELECT_EXCEPT_LAST in records, from the
# options of the same name, and HUMAN=true with --human-readable; an
# unknown argument names the nearest of these options and of the words
# the tool lists in LIST_WORDS
parse_select_options() {
    SELECT_OLDER="" SELECT_NEWER="" SELECT_FIRST="" SELECT_LAST="" SELECT_EXCEPT_LAST="" HUMAN=false
    local name
    while [ $# -gt 0 ]; do
        case "$1" in
            --human-readable) HUMAN=true; shift ;;
            --older|--newer|--first|--last|--except-last)
                [[ "${2:-}" =~ ^[0-9]+$ ]] || die "$1 needs a number." $EXIT_INVALID_ARGS
                name="${1#--}"
                name="${name//-/_}"
                printf -v "SELECT_${name^^}" '%s' "$2"
                shift 2
                ;;
            -h|--help) show_help ;;
            *) die "list: unknown argument '$1'$(spelling_hint "$1" --human-readable --older --newer --first --last \
                   --except-last ${LIST_WORDS[@]+"${LIST_WORDS[@]}"})" $EXIT_INVALID_ARGS ;;
        esac
    done
}

# select_records: of the records "id<TAB>date..." read oldest first, the
# date YYYY-MM-DD HH:MM:SS, print
# those older than SELECT_OLDER and newer than SELECT_NEWER days, then only
# the first SELECT_FIRST and the last SELECT_LAST of them, then all but the
# last SELECT_EXCEPT_LAST
select_records() {
    local now older="" newer=""
    now=$(date +%s)
    if [ -n "$SELECT_OLDER" ]; then
        older=$(date -d "@$((now - SELECT_OLDER * 86400))" '+%Y-%m-%d %H:%M:%S')
    fi
    if [ -n "$SELECT_NEWER" ]; then
        newer=$(date -d "@$((now - SELECT_NEWER * 86400))" '+%Y-%m-%d %H:%M:%S')
    fi
    awk -F '\t' -v older="$older" -v newer="$newer" -v first="$SELECT_FIRST" -v last="$SELECT_LAST" \
        -v except_last="$SELECT_EXCEPT_LAST" '
        (older == "" || $2 < older) && (newer == "" || $2 > newer) { kept[++n] = $0 }
        END {
            from = 1; to = n
            if (first != "" && first + 0 < to) to = first + 0
            if (last != "" && to - last + 1 > from) from = to - last + 1
            if (except_last != "") to -= except_last
            for (i = from; i <= to; i++) print kept[i]
        }'
}

# read_ids [ID...]: IDS, the IDs given, or else the first field of every
# line on stdin that is not blank, once each; ids given while input is
# piped in, or neither, the input being a terminal, end the run with status 2
read_ids() {
    if [ $# -gt 0 ]; then
        [ ! -p /dev/stdin ] && [ ! -f /dev/stdin ] ||
            die "delete takes the ids as arguments or on standard input, not both." $EXIT_INVALID_ARGS
        mapfile -t IDS < <(printf '%s\n' "$@" | awk '!seen[$0]++')
        return 0
    fi
    [ ! -t 0 ] ||
        die "usage: $PROG delete [-n] <id>..., or the ids on standard input, as in: $PROG list --older 30 | $PROG delete -n" $EXIT_INVALID_ARGS
    mapfile -t IDS < <(cut -f1 | awk 'NF && !seen[$0]++')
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

# An awk function: size(N), N bytes as a record shows them, with HUMAN=true
# in the environment in IEC units as du -h and numfmt --to=iec write them:
# below 1024 N itself, else in the largest of K, M, G, T, P and E it
# reaches, rounded up, to one decimal below 10: 94, 4.0K, 10K, 822G, 1.8T.
# The arithmetic is exact below 1P; a field that is no count stays as it is.
AWK_HUMAN='
function size(n,    u, i, unit, whole, rest, tenths) {
    if (ENVIRON["HUMAN"] != "true" || n !~ /^[0-9]+$/ || n + 0 < 1024) return n
    n += 0
    split("K M G T P E", u, " ")
    unit = 1024
    for (i = 1; n >= unit * 1024 && i < 6; i++) unit *= 1024
    whole = int(n / unit)
    rest = n - whole * unit
    if (whole < 10) {
        tenths = int(rest * 10 / unit)
        if (tenths * unit < rest * 10) tenths++
        tenths += whole * 10
        return tenths == 100 ? "10" u[i] : sprintf("%d.%d%s", int(tenths / 10), tenths % 10, u[i])
    }
    if (rest > 0) whole++
    return whole == 1024 ? "1.0" u[i + 1] : whole u[i]
}'

# escaped TEXT: TEXT written the way esc writes a path in a record
escaped() {
    TEXT="$1" LC_ALL=C awk "$AWK_ESCAPE"'BEGIN { print esc(ENVIRON["TEXT"]) }'
}

# An awk program, run with LC_ALL=C, that turns the lines of rsync
# --8-bit-output --out-format="%i %n" into records "path<TAB>change";
# rsync writes a control character in a name as \#ooo.
AWK_RSYNC='
function unrsync(s,    out, i) {
    if (index(s, "\\#") == 0) return s
    out = ""
    for (i = 1; i <= length(s); i++) {
        if (substr(s, i, 2) == "\\#" && substr(s, i + 2, 3) ~ /^[0-7][0-7][0-7]$/) {
            out = out sprintf("%c", substr(s, i + 2, 1) * 64 + substr(s, i + 3, 1) * 8 + substr(s, i + 4, 1))
            i += 4
        } else out = out substr(s, i, 1)
    }
    return out
}
{
    flags = substr($0, 1, 11); name = substr($0, 13); sub(/\/$/, "", name)
    if (flags ~ /^\*deleting/) change = "removed"
    else if (flags !~ /^[<>ch][fdLDS]/) next
    else if (substr(flags, 3) == "+++++++++") change = "added"
    else change = "modified"
    print esc(unrsync(name)) "\t" change
}'

# rsync_records RSYNC_ARGUMENT...: run rsync --dry-run with ARGUMENTs and
# print a record "path<TAB>added|removed|modified" per change it would make
rsync_records() {
    rsync --dry-run --8-bit-output --out-format='%i %n' "$@" | LC_ALL=C awk "$AWK_ESCAPE$AWK_RSYNC"
}

# compare_trees OLD NEW [RSYNC_OPTION...]: one record "path<TAB>added",
# "removed" or "modified" per path whose content or type differs from OLD
# to NEW; rsync shows a path whose type changed as new, so one OLD holds too
# is modified
compare_trees() {
    local old="$1" new="$2" path change raw
    shift 2
    rsync_records --archive --checksum --delete "$@" "$new/" "$old/" |
        while IFS=$'\t' read -r path change; do
            if [ "$change" = added ]; then
                printf -v raw '%b' "$path"
                if [ -e "$old/$raw" ] || [ -L "$old/$raw" ]; then
                    change=modified
                fi
            fi
            printf '%s\t%s\n' "$path" "$change"
        done
}

# create_in_parent OPTION...: run "create OPTION..." in the nearest
# repository above REPO_ROOT, if there is one, its record going to stderr
create_in_parent() {
    local parent
    [ "$REPO_ROOT" != / ] || return 0
    parent=$(find_repo_root "$(dirname "$REPO_ROOT")" "$CONFIG") || return 0
    say "creating in the parent repository $parent"
    ( cd "$parent" && "$SCRIPT_PATH" create "$@" ) >&2
}
