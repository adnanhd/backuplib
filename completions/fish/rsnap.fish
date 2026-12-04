# Fish completions for rsnap (rsync backup script)

# Main subcommand completions with detailed descriptions:
complete -c rsnap -f -a "init" -d "Initialize a backup repository for a directory"
complete -c rsnap -f -a "snapshot" -d "Create a new backup snapshot"
complete -c rsnap -f -a "prune" -d "Prune backup snapshots"
complete -c rsnap -f -a "restore" -d "Restore a snapshot into the repository root"
complete -c rsnap -f -a "log" -d "Display a backup log file"
complete -c rsnap -f -a "list" -d "List all backup snapshots of the repository"
complete -c rsnap -f -a "diff" -d "Compare two snapshots"
complete -c rsnap -f -a "size" -d "Print the size of a snapshot with du -sh"
complete -c rsnap -f -a "check" -d "Check snapshots for broken links and unreadable files"

# Options for the snapshot command:
complete -c rsnap -n '__fish_seen_subcommand_from snapshot' -a "--dry-run" -d "Simulate actions without making changes."
complete -c rsnap -n '__fish_seen_subcommand_from snapshot' -a "--force-full" -d "Force a full snapshot (skip incremental linking)."
complete -c rsnap -n '__fish_seen_subcommand_from snapshot' -a "--create" -d "Alias for --force-full."

# Options for the prune command:
complete -c rsnap -n '__fish_seen_subcommand_from prune' -a "--last" -d "Remove the newest X snapshots."
complete -c rsnap -n '__fish_seen_subcommand_from prune' -a "--first" -d "Remove the oldest X snapshots."
complete -c rsnap -n '__fish_seen_subcommand_from prune' -a "--older" -d "Remove snapshots older than X days."
complete -c rsnap -n '__fish_seen_subcommand_from prune' -a "--newer" -d "Remove snapshots newer than X days."
complete -c rsnap -n '__fish_seen_subcommand_from prune' -a "--all" -d "Remove all snapshots."

# Options for the restore command:
complete -c rsnap -n '__fish_seen_subcommand_from restore' -a "--delete" -d "Delete files not present in the snapshot (dangerous!)."
complete -c rsnap -n '__fish_seen_subcommand_from restore' -a "--exclude" -d "Exclude files matching pattern from restore."
complete -c rsnap -n '__fish_seen_subcommand_from list' -a "config" -d "Print the data directory and its source"
