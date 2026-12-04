# Fish completions for borg-up (Borg backup) script

# Subcommand completions with detailed descriptions:
complete -c borg-up -f -a "init" -d "Initialize a Borg repository for a directory"
complete -c borg-up -f -a "backup" -d "Create a new backup archive"
complete -c borg-up -f -a "prune" -d "Purge backup archives"
complete -c borg-up -f -a "mount" -d "Mount a backup archive from the repository"
complete -c borg-up -f -a "extract" -d "Extract a backup archive to a destination directory"
complete -c borg-up -f -a "check" -d "Check the repository with borg check"
complete -c borg-up -f -a "log" -d "Display a backup log file"
complete -c borg-up -f -a "list" -d "List all backup archives in the repository"
complete -c borg-up -f -a "diff" -d "Compare two archives"
complete -c borg-up -f -a "size" -d "Print an archive's size and info with borg info"

# Options for the "backup" subcommand:
complete -c borg-up -n '__fish_seen_subcommand_from backup' -a "--dry-run" -d "Simulate the backup (dry run)"

# Options for the "prune" subcommand:
complete -c borg-up -n '__fish_seen_subcommand_from prune' -a "--last" -d "Remove the newest X archives"
complete -c borg-up -n '__fish_seen_subcommand_from prune' -a "--first" -d "Remove the oldest X archives"
complete -c borg-up -n '__fish_seen_subcommand_from prune' -a "--older" -d "Remove archives older than X days"
complete -c borg-up -n '__fish_seen_subcommand_from prune' -a "--newer" -d "Remove archives newer than X days"
complete -c borg-up -n '__fish_seen_subcommand_from prune' -a "--all" -d "Remove all archives"
complete -c borg-up -n '__fish_seen_subcommand_from list' -a "config" -d "Print the data directory and its source"
