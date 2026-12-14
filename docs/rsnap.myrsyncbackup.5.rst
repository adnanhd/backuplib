:title: RSNAP.MYRSYNCBACKUP
:section: 5
:date: 2026-12-14
:footer: rsnap
:header: File Formats

.. The source of man/rsnap.myrsyncbackup.5, written by hand from lib/common.sh (require_config, build_exclude_params)
   and libexec/rsnap/*.sh; keep it in step with them.

NAME
====

rsnap.myrsyncbackup, .myrsyncbackup - backup source configuration for rsnap

SYNOPSIS
========

*<directory>/.myrsyncbackup*

DESCRIPTION
===========

**rsnap init** writes *.myrsyncbackup* into the directory it is to back up. Every other command of **rsnap**\ (1)
finds the nearest one in the current directory or its parents, changes into the directory that holds it, and reads it
with the shell's **source** builtin: the file is a bash script, run with the user's rights, and may set any variable.

These variables are read:

**BACKUP_DIR**
   Where the snapshots (*data/*) and their logs (*logs/*) are kept. Required by every command but **init**. **init**
   sets it to *$RSYNC_BACKUP_ROOT/<name>*.

**SOURCE_DIR**
   What **snapshot** copies, relative to the directory of the file. Required by **snapshot**; **init** sets it to
   **./**.

**EXCLUDES**
   A bash array of patterns **snapshot** passes to **rsync** as **--exclude=**\ *pattern* each. When it is not set the
   patterns are **.cache**, **tmp** and **\__pycache\_\_**.

A file that is missing, or that leaves a required variable empty, ends the command with status 3.

EXAMPLES
========

::

   # Backup repository configuration for /srv/data/papers
   SOURCE_DIR="./"
   BACKUP_DIR="/srv/backup/rsync/!srv!data!papers"
   EXCLUDES=(".cache" "node_modules" "*.log")

SEE ALSO
========

**rsnap**\ (1), **rsync**\ (1)
