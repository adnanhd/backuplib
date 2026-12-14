:title: BORG-UP
:section: 1
:date: 2026-12-14
:footer: borg-up
:header: User Commands

.. The source of man/borg-up.1 and site/borg-up/index.html: scripts/gen-docs.py fills in the marked parts
   from the dispatcher, libexec/borg-up/*.sh and lib/*.sh, reading them only.

NAME
====

borg-up - encrypted, compressed BorgBackup archives of a directory tree

SYNOPSIS
========

.. SYNOPSIS: make docs puts it here from the dispatcher

DESCRIPTION
===========

**borg-up** keeps one Borg repository per backed-up directory. **init** marks a directory as a backup source by
writing a *.borgbackup* file into it, see **borg-up.borgbackup**\ (5), and creates the repository under
**$BORG_BACKUP_ROOT**, named after the directory's absolute path with every **/** turned into **!** (and every **!**
doubled), encrypted with **repokey**.

Every other command looks for the nearest *.borgbackup* in the current directory or its parents, changes into that
directory, and reads the file. A command that needs an archive and is given none lists the archives and asks for one
by number.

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

Initialize a Borg repository for a directory. Without *PATH*, it initializes the current directory. It takes no
options.

.. command check

Check the repository with **borg check**.

.. command log

Display a backup log file. *LOG* is the number of a log in the list or a part of its name; without it, the logs are
listed and one is asked for by number.

The log is shown with **less**\ (1).

.. command backup

Create a new backup archive.

The archive is named after the time it starts, *YYYY-MM-DD_HH:MM:SS*, and is written with **borg create
--compression lz4** from **SOURCE_DIR**, leaving out the **EXCLUDES** of *.borgbackup*. Its output also goes to
*$BORG_REPO/logs/<time>.log*. **--dry-run** is passed to **borg create** and writes no log, so the repository is left
as it was.

When a directory above the repository root has a *.borgbackup* of its own, the backup then runs there too, with the
same options: a **--dry-run** stays a dry run in the parent.

**--dry-run**
   Simulate the backup; nothing is written, here or in a parent repository.

.. command prune

Purge backup archives. The options are mutually exclusive; with none, prune runs in interactive mode.

Each archive is removed with **borg delete**. In interactive mode the archives are listed and the numbers to remove
are read, or **all**; both modes ask for confirmation first.

**--last** X
   Remove the newest X archives.

**--first** X
   Remove the oldest X archives.

**--older** X
   Remove archives older than X days.

**--newer** X
   Remove archives newer than X days.

**--all**
   Remove all archives.

.. command mount

Mount a backup archive from the repository. The mount point is created when missing. Unmount with **borg umount**
*mount_point* or **umount**\ (8).

.. command extract

Extract a backup archive to a destination directory.

.. command list

List all backup archives in the repository. **list config** prints the data directory and its source: the data
directory is the default root; its source is **env**, **xdg** or **default**.

.. command diff

Compare two archives. At the first prompt, an empty answer compares the live state, the current directory.

Two archives are compared with **borg diff**. The live state is compared by extracting the archive into a temporary
directory, removed afterwards, and running **diff -r** against it.

.. command size

Print an archive's size and info with **borg info**.

EXIT STATUS
===========

**0**
   Success, also **-h** / **--help** after any command or none, and **init** on a directory that already has a
   *.borgbackup*.

**1**
   No command or an unknown command (the usage text goes to standard error), no *.borgbackup* was found, a selection
   was invalid, or another error. A failing **borg** command ends the run with its own status.

**2**
   An option the command does not know, **init** given an option, more than one path or a path that is not a
   directory, or **prune** given more than one of its options, or one without its number.

**3**
   *.borgbackup* is missing or does not set a variable the command needs.

ENVIRONMENT
===========

**BORG_BACKUP_ROOT**
   Where **init** creates repositories; default the data directory.

**BORG_UP_DATA_DIR**
   The data directory; default *$XDG_DATA_HOME/borg-up*, else *~/.local/share/borg-up*. **borg-up list config**
   prints it with env, xdg or default.

**BORG_PASSPHRASE**, **BORG_PASSCOMMAND**, ...
   Read by **borg** itself, which every command runs; see **borg**\ (1).

FILES
=====

*.borgbackup*
   The backup source's configuration, in the directory it backs up; see **borg-up.borgbackup**\ (5).

*$BORG_BACKUP_ROOT/<name>/*
   The repository **init** creates.

*$BORG_REPO/logs/\*.log*
   One log per backup, read by **log**.

SEE ALSO
========

**borg-up.borgbackup**\ (5), **borg**\ (1), **rsnap**\ (1)
