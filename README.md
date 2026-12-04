# backuplib

Shared shell library of archivectl (Borg archives) and snapshotctl (rsync hard-link snapshots), used as their `lib` submodule:

```sh
git submodule add ../backuplib.git lib
```

A tool's dispatcher sets `PROG` (its name), `CONFIG` (its configuration file), `IGNORE` (its ignore file) and `SCRIPT_PATH`, defines `usage`, and sources `lib/common.sh`; each command's module defines `show_help`, which `-h` prints. The library has no tests of its own: the pytest suites of archivectl and snapshotctl run it through the tools.

## common.sh

- `EXIT_ERROR`, `EXIT_INVALID_ARGS`, `EXIT_CONFIG_ERROR`: the exit statuses 1, 2 and 3 that `die` is given
- `tool_dir KIND [path|source|record]`: the `cache`, `state`, `config` or `data` directory of `PROG`: `<TOOL>_<KIND>_DIR` (`env`), else `$XDG_<KIND>_HOME/PROG` (`xdg`), else `~/.cache`, `~/.local/state`, `~/.config` or `~/.local/share` and `/PROG` (`default`); `<TOOL>` is `PROG` upper-cased with `-` as `_` (`ARCHIVECTL_STATE_DIR`). It prints the path, its source, or the record `KIND<TAB>path<TAB>source` that `list config` prints
- `help_print [VERB]`: the help of `PROG`, or of its command `VERB`, in the layout of `systemctl --help`, from `ABOUT`, the rows `group|synopsis|description` of `COMMANDS`, `option|description` of `OPTIONS` (`verb option|description` for an option one command describes in its own words) and, if set, `verb|argument|description` of `ARGUMENTS`; the commands go under a `<group> Commands:` heading each, a command's help lists its nested commands, `Arguments:` and its options, descriptions start at column 31 and fold at column 79
- `die`, `say`: a message on stderr; `say` also appends it to the log `open_log` opened, `<state directory>/<repository root as safe_name>.log`, mode 600 in a 700 directory
- `enter_repo`: change into the nearest directory holding `CONFIG` and read it (`find_repo_root`, `require_config`); with `CONFIG_KEYS` set, a line that sets any other variable ends the run with status 3, naming the nearest key (`check_keys FILE KEY...`), and so does a key other than `<KIND>_BACKUP_ROOT` in the file `config` of the config directory
- `spelling_hint WORD CANDIDATE...`: `; did you mean CANDIDATE?` for the candidate fewest edits away from WORD, a swap of two neighbours counting one, when that is at most a third of its length, else nothing; for the error a typo gets
- `print_version`: `PROG VERSION (COMMIT DATE)`, the `INSTALLED_VERSION` that `make install` stamps into the installed dispatcher, or else the newest `v` tag, the commit with `-dirty` when a tracked file differs, and the commit date of the checkout that holds `SCRIPT_PATH`; for `-V`
- `write_config`: write a configuration with every value quoted for the shell (`printf %q`)
- `parse_select_options`, `reject_options`: option parsing for the `list` filters and `--human-readable` (`HUMAN=true`), and for commands without arguments; an unknown `list` argument names the nearest option or word of `LIST_WORDS`
- `size` (`AWK_HUMAN`): an awk function that writes a byte count as a record shows it, in K, M, G, T as `du -h` does when `HUMAN=true`
- `select_records`: keep the records `id<TAB>date...`, the date `YYYY-MM-DD HH:MM:SS`, older or newer than N days, then the first or last N, then all but the last N
- `read_ids`: the ids `delete` is given, or else reads on stdin; both at once, or neither with a terminal on stdin, end the run with status 2
- `escaped`, `rsync_records`, `compare_trees`: one record `path<TAB>added|removed|modified` per path an rsync dry run would change, or whose content or type differs between two trees; a backslash, tab or newline in a path is written `\\`, `\t` or `\n` (`AWK_ESCAPE`)
- `create_in_parent`: run `create` in the repository above this one, if any, and return its status
- `build_exclude_params`: the patterns to leave out (`EXCLUDE_PATTERNS`) and their `--exclude` flags (`EXCLUDE_PARAMS`) for borg or rsync, from the lines of the `IGNORE` file in the repository root (`ignore_lines`), or `.cache`, `tmp` and `__pycache__` without one; `ignore_pattern` reads a line as `.gitignore` does: no `/` matches at any depth, a `/` at the start or inside matches from the top, a trailing `/` is dropped for borg, and a borg line with a style prefix (`sh:`, `fm:`, `re:`, `pp:`, `pf:`) is passed as it is; for rsync a `!` line is an `--include`, the lines go last first (git takes the last line that matches, rsync the first rule), and with a `!` line `--prune-empty-dirs` leaves out a directory that holds nothing let back in
- `safe_name`, `storage_for`, `default_root`: a path as one readable file name, the leading `/` dropped and every other `/` written `__` (`/srv/data/test` is `srv__data__test`), with `%`, a newline, an `_` at either end of a part or next to another `_`, and a leading `!` written `%25`, `%0A`, `%5F` and `%21`, and `/` itself `%2F`, so that two paths never share one; a name over 199 bytes is cut to 135 bytes, `~` and the SHA-256 of the path. `storage_for` is the storage path under a root named by `safe_name`. `default_root KIND` is the root that `<KIND>_BACKUP_ROOT` names in the file `config` of the config directory, else the data directory.
