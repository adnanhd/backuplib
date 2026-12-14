# Borg-up & Rsnap

**Borg-up** and **rsnap** are two command-line tools that back up one source directory each. `borg-up` keeps encrypted, deduplicated Borg archives; `rsnap` keeps rsync snapshots that hard-link unchanged files to the latest one. Both find their configuration file in the current directory or a parent, and `backup` and `snapshot` then run again, with the same options, in the nearest repository above.

## Features

### Borg-up (BorgBackup)
- Initialize a Borg repository with `repokey` encryption
- Create archives with lz4 compression and excludes
- Prune archives, interactively or by `--last`, `--first`, `--older`, `--newer`, `--all`
- Mount, extract and check the repository
- Diff two archives, or the live directory against one
- Show archive size, logs and the archive list

### Rsnap (rsync)
- Initialize a repository (writes `.myrsyncbackup`)
- Take snapshots that hard-link unchanged files (`--link-dest`)
- Prune snapshots, interactively or by `--last`, `--first`, `--older`, `--newer`, `--all`
- Restore a snapshot with optional `--delete` and `--exclude`
- Diff two snapshots, or the live directory against one
- Check snapshots for broken symlinks and unreadable files
- Show snapshot size, logs and the snapshot list

## Layout

`borg-up` and `rsnap` are dispatchers: each command is a module `libexec/<tool>/<command>.sh` that defines `run`, and shared code is in `lib/common.sh` and `lib/prune.sh`. Run from the checkout, a dispatcher uses the `lib/` and `libexec/` next to it; installed, it uses `PREFIX/lib/borg-rsnap` and `PREFIX/libexec/borg-rsnap`.

## Installation

```bash
make install                   # into ~/.local
make PREFIX=/usr/local install
make uninstall
```

| Component | Default location |
|-----------|------------------|
| Scripts (`borg-up`, `rsnap`) | `~/.local/bin/` |
| Libraries (`lib/*.sh`) | `~/.local/lib/borg-rsnap/` |
| Command modules (`libexec/`) | `~/.local/libexec/borg-rsnap/` |
| Bash completions | `~/.local/share/bash-completion/completions/` |
| Fish completions | `~/.config/fish/completions/` |
| Zsh completions | `~/.local/share/zsh/site-functions/` |
| Manual pages | `~/.local/share/man/man1/`, `~/.local/share/man/man5/` |

### Manual Pages and Zsh Completion

`man borg-up` and `man rsnap` document every command and option, and `man 5 borg-up.borgbackup` and `man 5 rsnap.myrsyncbackup` the configuration files. man-db finds `~/.local/share/man` from `~/.local/bin` on `PATH`. Zsh has `/usr/local/share/zsh/site-functions` on its default `fpath`; for `~/.local`, add `fpath=(~/.local/share/zsh/site-functions $fpath)` before `compinit`.

Each dispatcher states its commands, their groups and the options once, in its `COMMANDS` and `OPTIONS` tables, which `--help` prints in the layout of `systemctl --help`. The section-1 pages and the zsh completion are generated from the source by `scripts/gen-docs.py`, which reads the dispatcher, `libexec/` and `lib/` and never runs the tools, and renders `docs/<command>.rst` with pandoc into `man/<command>.1` and `site/<command>/index.html`; it also prints where the hand-written bash and fish completions disagree with the code. Rerun it after changing a command or an option (`make docs` does the same):

```bash
python3 scripts/gen-docs.py
```

The prose of each page is in `docs/<command>.rst`; the section-5 pages are written by hand in `docs/<command>.<topic>.5.rst`.

## Usage

### Borg-up

```bash
borg-up init [<path>]           # .borgbackup in <path> (default: here), borg init
borg-up backup [--dry-run]
borg-up prune                   # interactive
borg-up prune --last 3          # remove the newest 3
borg-up prune --first 3         # remove the oldest 3
borg-up prune --older 30        # remove those older than 30 days
borg-up prune --newer 7         # remove those newer than 7 days
borg-up prune --all
borg-up mount [<mount_point>] [<archive>]
borg-up extract [<destination>] [<archive>]
borg-up diff                    # Enter at the first prompt: live state vs archive
borg-up check                   # borg check
borg-up size                    # borg info of an archive
borg-up log [<index-or-substring>]
borg-up list
borg-up list config             # the data directory and where it came from
```

### Rsnap

```bash
rsnap init [<path>]             # .myrsyncbackup in <path> (default: here)
rsnap snapshot [--dry-run] [--force-full]   # --create is the same as --force-full
rsnap prune                     # interactive, or --last, --first, --older, --newer, --all as above
rsnap restore [<snapshot>] [--delete] [--exclude=<pattern>]
rsnap diff                      # Enter at the first prompt: live state vs snapshot
rsnap check
rsnap size
rsnap log [<index-or-substring>]
rsnap list
rsnap list config               # the data directory and where it came from
```

`rsnap restore` writes into the repository root (the directory holding `.myrsyncbackup`) from wherever it is run; `--delete` removes files the snapshot does not have.

## Configuration

`init` writes the configuration into the source directory; every other command sources it as a bash file.

```bash
# .borgbackup
SOURCE_DIR="./"
BORG_REPO="$BORG_BACKUP_ROOT/<source path, / written !>"
# .myrsyncbackup
SOURCE_DIR="./"
BACKUP_DIR="$RSYNC_BACKUP_ROOT/<source path, / written !>"
# either, optional
EXCLUDES=(".cache" "node_modules" "*.log")
```

Without `EXCLUDES`, both tools leave out `.cache`, `tmp` and `__pycache__`. Borg logs go to `$BORG_REPO/logs`; rsnap keeps snapshots in `$BACKUP_DIR/data` and logs in `$BACKUP_DIR/logs`.

## Environment Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `BORG_BACKUP_ROOT` | the data directory of `borg-up` | Root directory for Borg repositories |
| `RSYNC_BACKUP_ROOT` | the data directory of `rsnap` | Root directory for rsync snapshots |
| `BORG_UP_DATA_DIR`, `RSNAP_DATA_DIR` | `$XDG_DATA_HOME/<tool>`, else `~/.local/share/<tool>` | The data directory; `borg-up list config` and `rsnap list config` print it with `env`, `xdg` or `default` |

## Tests

```bash
make test                       # tests/test.sh
SCRATCH_PARENT=DIR tests/test.sh
KEEP=1 tests/test.sh            # keep the scratch trees
```

Every run happens in a throwaway tree (its own `HOME`, XDG directories, `BORG_BASE_DIR` and backup roots) under `$TMPDIR` or `SCRATCH_PARENT`. The tests need borg, rsync and python3; besides the unit tests, they check that every `--dry-run` leaves the tree unchanged and every unknown flag is refused, from the options `scripts/gen-docs.py --options` reads out of the source, and that `--help` keeps the layout of `systemctl --help`.

## License

MIT.
