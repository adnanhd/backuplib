:title: RSNAP
:section: 1
:date: 2026-12-14
:footer: rsnap
:header: User Commands

.. The source of man/rsnap.1 and site/rsnap/index.html: scripts/gen-docs.py fills in the marked parts
   from the dispatcher, libexec/rsnap/*.sh and lib/*.sh, reading them only.

NAME
====

rsnap - incremental rsync snapshots of a directory tree, unchanged files hard-linked

SYNOPSIS
========

.. SYNOPSIS: make docs puts it here from the dispatcher

DESCRIPTION
===========

**rsnap** keeps a series of snapshots per backed-up directory. **init** marks a directory as a backup source by
writing a *.myrsyncbackup* file into it, see **rsnap.myrsyncbackup**\ (5), and creates its storage directory under
**$RSYNC_BACKUP_ROOT**, named after the directory's absolute path with every **/** turned into **!** (and every **!**
doubled).

Every other command looks for the nearest *.myrsyncbackup* in the current directory or its parents, changes into that
directory, and reads the file. Snapshots live in *$BACKUP_DIR/data/<time>*, with *data/latest* a symbolic link to the
newest; a command that needs a snapshot and is given none lists them and asks for one by number.

Arguments are read only after the command; the dispatcher itself knows only **-h** and **--help**. Every command
refuses an option it does not know with status 2 before it does anything, and every command takes **-h** and
**--help**.

OPTIONS
=======

.. COMMON OPTIONS: make docs puts them here from the dispatcher

COMMANDS
========

.. Each "command NAME" line below is where make docs puts the heading of NAME from the dispatcher; the text under it,
   up to the next such line, is NAME's.

.. command init

Initialize a backup repository for a directory. Without *PATH*, it initializes the current directory and sets up its
storage. It takes no options.

.. command log

Display a backup log file. *LOG* is the number of a log in the list or a part of its name; without it, the logs are
listed and one is asked for by number.

The log is shown with **less**\ (1).

.. command snapshot

Create a new backup snapshot.

The snapshot is named after the time it starts, *YYYY-MM-DD_HH:MM:SS*, and written with **rsync --archive --delete
--partial** from **SOURCE_DIR**, leaving out the **EXCLUDES** of *.myrsyncbackup*; files unchanged since *data/latest*
are hard links to it (**--link-dest**). **--force-full** and **--create** copy everything instead. The rsync log goes
to *$BACKUP_DIR/logs/<time>.log*. **--dry-run** is passed to **rsync**; it creates no directory, writes no log and
leaves *latest* alone.

When a directory above the repository root has a *.myrsyncbackup* of its own, a snapshot is then taken there too,
with the same options: a **--dry-run** stays a dry run in the parent, and **--force-full** copies the parent in full
too.

**--dry-run**
   Simulate the snapshot; nothing is written, here or in a parent repository.

**--force-full**, **--create**
   Copy every file instead of hard-linking unchanged ones to the latest snapshot.

.. command prune

Prune backup snapshots. The options are mutually exclusive; with none, prune runs in interactive mode.

Each snapshot directory is removed. In interactive mode the snapshots are listed and the numbers to remove are read,
or **all**; both modes ask for confirmation first.

**--last** X
   Remove the newest X snapshots.

**--first** X
   Remove the oldest X snapshots.

**--older** X
   Remove snapshots older than X days.

**--newer** X
   Remove snapshots newer than X days.

**--all**
   Remove all snapshots.

.. command restore

Restore a snapshot into the repository root.

The snapshot is copied with **rsync --archive** into the repository root, the directory that holds *.myrsyncbackup*,
from whichever directory below it the command runs, after a confirmation. The snapshot holds the whole tree, so that
is where it belongs. **--delete** is dangerous: it deletes every file the snapshot does not hold. **--exclude** also
takes the form **--exclude=PAT**.

**--delete**
   Delete files not present in the snapshot.

**--exclude** PAT
   Exclude files matching PAT from the restore.

.. command list

List all backup snapshots of the repository. **list config** prints the data directory and its source: the data
directory is the default root; its source is **env**, **xdg** or **default**.

.. command diff

Compare two snapshots. At the first prompt, an empty answer compares the live state, **current**; the second prompt
must select a snapshot.

The two snapshots, or the live directory and a snapshot, are compared with **diff -r**.

.. command size

Print the size of a snapshot with **du -sh**.

.. command check

Check snapshots for broken links and unreadable files.

EXIT STATUS
===========

**0**
   Success, also **-h** / **--help** after any command or none, and **init** on a directory that already has a
   *.myrsyncbackup*, and **restore** when the confirmation is declined.

**1**
   No command or an unknown command (the usage text goes to standard error), no *.myrsyncbackup* was found, a
   selection was invalid, **check** found a broken snapshot, or another error. A failing **rsync** ends the run with
   its own status.

**2**
   An option the command does not know, **init** given an option, more than one path or a path that is not a
   directory, or **prune** given more than one of its options, or one without its number.

**3**
   *.myrsyncbackup* is missing or does not set a variable the command needs.

ENVIRONMENT
===========

**RSYNC_BACKUP_ROOT**
   Where **init** creates storage directories; default the data directory.

**RSNAP_DATA_DIR**
   The data directory; default *$XDG_DATA_HOME/rsnap*, else *~/.local/share/rsnap*. **rsnap list config** prints it
   with env, xdg or default.

FILES
=====

*.myrsyncbackup*
   The backup source's configuration, in the directory it backs up; see **rsnap.myrsyncbackup**\ (5).

*$BACKUP_DIR/data/<time>/*, *$BACKUP_DIR/data/latest*
   The snapshots, and a link to the newest.

*$BACKUP_DIR/logs/\*.log*
   One rsync log per snapshot, read by **log**.

SEE ALSO
========

**rsnap.myrsyncbackup**\ (5), **rsync**\ (1), **borg-up**\ (1)
