# Fish completions for borg-up (Borg backup) script

# Subcommand completions with detailed descriptions:
complete -c borg-up -f -a "init" -d "Initialize repository: creates .borgbackup and sets up the repository (repokey encryption)."
complete -c borg-up -f -a "backup" -d "Create backup archive: archives SOURCE_DIR (relative) using lz4 compression."
complete -c borg-up -f -a "prune" -d "Purge archives: remove old archives. Options: --last, --first, --older, --newer, --all; interactive if no option."
complete -c borg-up -f -a "mount" -d "Mount archive: mount a backup archive locally (interactive if not provided)."
complete -c borg-up -f -a "extract" -d "Extract archive: extract a backup archive to a destination directory."
complete -c borg-up -f -a "check" -d "Check repository: run 'borg check' to verify repository integrity."
complete -c borg-up -f -a "log" -d "Display log: view a backup log file."
complete -c borg-up -f -a "list" -d "List archives: list all available backup archives."
complete -c borg-up -f -a "diff" -d "Diff archives: compare two archives; leave first prompt empty for current state."
complete -c borg-up -f -a "size" -d "Size: display size and info for a selected archive."

# Options for the "backup" subcommand:
complete -c borg-up -n '__fish_seen_subcommand_from backup' -a "--dry-run" -d "Simulate the backup (dry run)"

# Options for the "prune" subcommand:
complete -c borg-up -n '__fish_seen_subcommand_from prune' -a "--last" -d "Remove the newest X archives"
complete -c borg-up -n '__fish_seen_subcommand_from prune' -a "--first" -d "Remove the oldest X archives"
complete -c borg-up -n '__fish_seen_subcommand_from prune' -a "--older" -d "Remove archives older than X days"
complete -c borg-up -n '__fish_seen_subcommand_from prune' -a "--newer" -d "Remove archives newer than X days"
complete -c borg-up -n '__fish_seen_subcommand_from prune' -a "--all" -d "Remove all archives"
complete -c borg-up -n '__fish_seen_subcommand_from list' -a "config" -d "Print the data directory and where it came from"
