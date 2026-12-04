# rsnap list command
# List all available backup snapshots

run() {
    if [ "${1:-}" = config ]; then
        shift
        reject_options "list config" "$@"
        tool_dir data record
        return
    fi
    reject_options list "$@"
    local repo_root
    repo_root=$(find_repo_root "$(pwd)" ".myrsyncbackup") || {
        echo "No backup repository found in the current directory or its parents (missing .myrsyncbackup)."
        exit 1
    }
    cd "$repo_root" || exit 1

    require_config ".myrsyncbackup" BACKUP_DIR

    local data_dir="${BACKUP_DIR}/data"

    local backups
    mapfile -t backups < <(find "${data_dir}" -maxdepth 1 -mindepth 1 -type d ! -name "latest" -printf "%f\n" | sort)
    local total="${#backups[@]}"
    echo "Available snapshots ($total) in '${BACKUP_DIR}':"
    if [ "$total" -gt 0 ]; then
        find "${data_dir}" -maxdepth 1 -mindepth 1 -type d ! -name "latest" -printf "%f\n" | sort | sed 's/^/- /'
    fi
}
