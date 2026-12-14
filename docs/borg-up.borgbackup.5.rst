:title: BORG-UP.BORGBACKUP
:section: 5
:date: 2026-12-14
:footer: borg-up
:header: File Formats

.. The source of man/borg-up.borgbackup.5, written by hand from lib/common.sh (require_config, build_exclude_params)
   and libexec/borg-up/*.sh; keep it in step with them.

NAME
====

borg-up.borgbackup, .borgbackup - backup source configuration for borg-up

SYNOPSIS
========

*<directory>/.borgbackup*

DESCRIPTION
===========

**borg-up init** writes *.borgbackup* into the directory it is to back up. Every other command of **borg-up**\ (1)
finds the nearest one in the current directory or its parents, changes into the directory that holds it, and reads it
with the shell's **source** builtin: the file is a bash script, run with the user's rights, and may set any variable.

These variables are read:

**BORG_REPO**
   The Borg repository. Required by every command but **init**. **init** sets it to *$BORG_BACKUP_ROOT/<name>*.

**SOURCE_DIR**
   What **backup** archives, relative to the directory of the file. Required by **backup**; **init** sets it to
   **./**.

**EXCLUDES**
   A bash array of patterns **backup** passes to **borg create** as **--exclude** *pattern* each. When it is not set
   the patterns are **.cache**, **tmp** and **\__pycache\_\_**.

A file that is missing, or that leaves a required variable empty, ends the command with status 3.

EXAMPLES
========

::

   # Borg backup configuration for /srv/data/papers
   SOURCE_DIR="./"
   BORG_REPO="/srv/backup/borg/!srv!data!papers"
   EXCLUDES=(".cache" "node_modules" "*.log")

SEE ALSO
========

**borg-up**\ (1), **borg**\ (1)
