:title: backuplib
:section: 7
:footer: backuplib
:header: Miscellaneous Information Manual

NAME
====

backuplib - the shell library that archivectl and snapshotctl share

SYNOPSIS
========

::

   PROG=snapshotctl                  # the tool's name, which begins every message
   CONFIG=.snapshotctl               # the configuration file of a source
   IGNORE=.snapshotctlignore         # the ignore file beside it
   SCRIPT_PATH="$(realpath "$0")"
   source "$(dirname "$SCRIPT_PATH")/lib/common.sh"

DESCRIPTION
===========

``common.sh`` gives archivectl (Borg archives) and snapshotctl (rsync snapshots) one way to find their directories and
configuration, print their help, read their ignore files, name their storage, filter and read records, and log what a
run writes.
Each tool keeps it as its ``lib`` submodule.
The library has no command of its own.

INSTALLATION
============

::

   git submodule add ../backuplib.git lib    # in the tool's repository

The tool's ``make install`` copies ``lib/common.sh`` beside its own modules in ``PREFIX/lib/<tool>``.

USAGE
=====

The tool's dispatcher sets four variables, defines ``usage`` and sources the library. Each command's module defines
``show_help``, which ``-h`` prints.

::

   PROG=snapshotctl                  # the tool's name, which begins every message
   CONFIG=.snapshotctl               # the configuration file of a source
   IGNORE=.snapshotctlignore         # the ignore file beside it
   SCRIPT_PATH="$(realpath "$0")"
   source "$(dirname "$SCRIPT_PATH")/lib/common.sh"

A command then calls what it needs:

::

   enter_repo BACKUP_DIR              # cd to the nearest directory upwards with CONFIG, read it, require BACKUP_DIR
   open_log                           # from here on, say also writes the log
   parse_select_options "$@"          # the list filters: --older N, --newer N, --first N, --last N, --except-last N
   snapshot_entries | select_records  # keep the tool's records "id<TAB>date..." that the filters select
   read_ids "$@"                      # IDS: the ids given, else the first field of each line on stdin
   build_exclude_params rsync         # EXCLUDE_PARAMS: the ignore file as rsync options

FUNCTIONS
=========

``die MESSAGE [STATUS]``, ``say MESSAGE``
   Print ``PROG: MESSAGE`` on stderr; ``die`` then exits with STATUS (1), ``say`` also appends MESSAGE to the log after
   the time and ``[PID]``

``tool_dir KIND [path|source|record]``
   The ``cache``, ``state``, ``config`` or ``data`` directory of ``PROG``, where it came from, or both as a record

``default_root KIND``
   The storage root: ``<KIND>_BACKUP_ROOT`` from the file ``config`` of the config directory, else the data directory

``human_setting KIND``, ``human_record KIND``
   ``HUMAN_READABLE`` of that file, ``true`` or ``false``, or nothing; the record of it for ``list config``

``units KIND FLAG``
   Export ``HUMAN=true`` when FLAG is ``true``, as ``--human-readable`` makes it, or while stdout is a terminal unless
   ``HUMAN_READABLE`` is ``false``

``in_units FIELD...``
   The records on stdin with each FIELD, a byte count, in IEC units while ``HUMAN`` is ``true``

``open_log``
   Open the log that ``say`` appends to; a tool calls it only when it writes, so a dry run leaves no log

``enter_repo VAR...``
   Change into the nearest directory at or above this one that holds ``CONFIG``, and read it; each VAR must be set

``find_repo_root DIR NAME``, ``require_config FILE VAR...``, ``check_keys FILE KEY...``
   The steps of ``enter_repo``: find the file, source it, refuse unknown keys

``write_config FILE NAME=VALUE...``
   Write a configuration for ``REPO_ROOT``, every value quoted for the shell (``printf %q``), into a new file moved in
   its place, so that a run reading it meanwhile reads it whole

``hold LOCK WHAT [shared]``, ``hold_dir DIR WHAT [shared]``, ``release FD``
   Lock the file LOCK, made readable by its owner only when missing, or the directory DIR, for this run alone or shared
   with other readers, who need no write permission, in ``HELD``; a run that has to wait says ``PROG: waiting for WHAT``
   on stderr first; ``release`` gives the lock back

``hold_tree DIR [shared|read]``, ``release_tree``
   Lock the directory tree DIR, by its ``lock_file``, in ``TREE_FD``: alone for a run that writes in it, shared for one
   that reads it, and with ``read`` only when the lock file exists, so that a run that writes nothing makes none

``lock_file PATH``
   The lock file in the state directory for PATH, a path beside which no lock file may go, named by ``safe_name``

``help_print [VERB]``
   The help of ``PROG``, or of its command VERB, in the layout of ``systemctl --help``

``print_version``
   ``PROG VERSION (COMMIT DATE)``, for ``-V``

``spelling_hint WORD CANDIDATE...``
   ``; did you mean CANDIDATE?`` for the nearest candidate, else nothing

``parse_select_options ARG...``
   Read the ``list`` filters and ``--human-readable`` into ``SELECT_*`` and ``HUMAN``

``reject_options CMD ARG...``
   For a command that takes no arguments: ``-h`` prints its help, any other argument is refused

``human_option CMD ARG...``
   For a command whose one option is ``--human-readable``: set ``HUMAN_FLAG``, refuse any other argument naming the
   nearest

``select_records``
   Of the records ``id<TAB>date...`` on stdin, oldest first and dated ``YYYY-MM-DD HH:MM:SS``, keep those older or newer
   than N days, then the first or last N, then all but the last N

``read_ids [ID...]``
   Set ``IDS`` to the ids given, or else to the first field of each line on stdin, once each

``escaped TEXT``, ``AWK_ESCAPE``
   Write a backslash, tab or newline in a path as ``\\``, ``\t`` or ``\n``, so that a record stays one line

``AWK_HUMAN``
   The awk function ``size(N)``: N bytes, or with ``HUMAN=true`` in the environment in IEC units as ``du -h`` writes
   them: 94, 4.0K, 822G, 1.8T

``rsync_records ARG...``
   Run ``rsync --dry-run`` and print one record ``path<TAB>added|removed|modified`` per change it would make

``compare_trees OLD NEW [OPTION...]``
   The same record for each path whose content or type differs from OLD to NEW

``create_in_parent OPTION...``
   Run ``create`` in the nearest source above this one, if any, its record going to stderr, and return its status

``build_exclude_params borg|rsync``
   Set ``EXCLUDE_PATTERNS`` from the ignore file and ``EXCLUDE_PARAMS`` to the options that leave them out

``ignore_lines``, ``ignore_pattern borg|rsync LINE``
   The lines of the ignore file, and one line as a borg or rsync pattern

``safe_name PATH``, ``storage_for ROOT DIR``
   A path as one file name; the storage of the source DIR under ROOT

The comment above each function in ``common.sh`` gives its arguments and output in full.

DIRECTORIES
===========

``tool_dir KIND`` takes the first of its places, and with ``source`` or ``record`` says which one it took. A tool's
``list config`` prints the records.

::

   tool_dir state             # the state directory, ~/.local/state/snapshotctl by default
   tool_dir state source      # default
   tool_dir state record      # state<TAB>DIR<TAB>default

``env``
   ``<TOOL>_<KIND>_DIR``, ``<TOOL>`` being ``PROG`` upper-cased with ``-`` as ``_``, as ``SNAPSHOTCTL_STATE_DIR``

``sdmr``
   for ``cache`` only, ``$SDMR_CACHE_HOME/PROG``, when the variable holds an absolute path: the base of every sdmr
   tool's cache folder

``xdg``
   ``$XDG_<KIND>_HOME/PROG``, when the variable holds an absolute path

``default``
   ``~/.cache``, ``~/.local/state``, ``~/.config`` or ``~/.local/share``, then ``/PROG``

The log of ``open_log`` is ``<state directory>/<REPO_ROOT as safe_name>.log``, mode 600 in a directory of mode 700. Each
line of ``say`` is ``YYYY-MM-DDTHH:MM:SS [PID] MESSAGE``, PID the run's process id, so that the lines of runs at once
tell apart.

HELP
====

``help_print`` builds both helps from tables the tool defines:

::

   ABOUT="Keeps numbered rsync snapshots of a directory, unchanged files hard-linked."
   COMMANDS=("Snapshot|delete [-n] [ID...]|Delete the snapshots named or piped in")    # group|synopsis|description
   OPTIONS=("-n --dry-run|Report what would be written and write nothing"            # option|description
            "delete -n --dry-run|Report what would be deleted and delete nothing")    # verb option|description
   ARGUMENTS=("delete|[ID...]|The snapshots, else the ids piped in")                  # verb|argument|description

A ``verb option|description`` row gives an option in the words of one command. The commands go under one
``<group> Commands:`` heading each, and a command's help lists the commands nested under it, its ``Arguments:`` and its
options. Descriptions start at column 31 and fold at column 79.

IGNORE FILES
============

``build_exclude_params`` reads the ``IGNORE`` file in the top directory of the source as ``.gitignore`` is read:

Blank, or starting with ``#``
   Skipped

A name with no ``/``
   Matches at any depth

A pattern with a ``/`` at the start or inside
   Matches from the top of the source

A pattern ending in ``/``
   The ``/`` is dropped for borg, which cannot say directory only

Starting with ``sh:``, ``fm:``, ``re:``, ``pp:`` or ``pf:``
   A borg pattern, passed to borg as it is

Starting with ``!``
   For rsync, lets back in what an earlier line left out

Without the file, ``.cache``, ``tmp`` and ``__pycache__`` are left out. git takes the last line that matches and rsync
the first rule, so rsync gets the lines last first, each ``!`` line as an ``--include``. With a ``!`` line,
``--prune-empty-dirs`` also leaves out a directory that holds nothing let back in.

STORAGE NAMES
=============

``safe_name`` writes a path as one readable file name that no other path shares, and ``storage_for ROOT DIR`` is
``ROOT/<safe_name DIR>``.

::

   safe_name /srv/data/test    # srv__data__test
   safe_name /srv/_tmp         # srv__%5Ftmp
   safe_name /srv/100%         # srv__100%25
   safe_name /                 # %2F

The leading ``/`` is dropped and every other ``/`` is written ``__``. ``%``, a newline, an ``_`` at either end of a part
or next to another ``_``, and a leading ``!`` are written ``%25``, ``%0A``, ``%5F`` and ``%21``. A name over 199 bytes
becomes its first 135 bytes, ``~`` and the SHA-256 of the path.

CONFIGURATION
=============

``enter_repo`` reads ``CONFIG`` with the shell's ``source``. ``default_root KIND`` reads the file ``config`` of the
config directory, where only ``<KIND>_BACKUP_ROOT`` and ``HUMAN_READABLE`` may be set, as ``RSYNC_BACKUP_ROOT`` for
``default_root rsync``. ``HUMAN_READABLE=false`` keeps the byte counts of records as bytes on a terminal too:

::

   # ~/.config/snapshotctl/config
   RSYNC_BACKUP_ROOT=/srv/backup/rsync
   HUMAN_READABLE=false

The library reads these variables of the tool:

``PROG``, ``CONFIG``, ``IGNORE``, ``SCRIPT_PATH``
   The tool's name, configuration file, ignore file and dispatcher; required

``ABOUT``, ``COMMANDS``, ``OPTIONS``, ``ARGUMENTS``
   The tables of ``help_print``; ``ARGUMENTS`` may be unset

``CONFIG_KEYS``
   The keys ``CONFIG`` may set; a line that sets any other variable ends the run, naming the nearest key

``LIST_WORDS``
   The words ``list`` takes besides the filters, offered as the nearest spelling of an unknown argument

``INSTALLED_VERSION``
   The version that ``make install`` stamps into the installed dispatcher, which ``print_version`` prints

It sets ``REPO_ROOT`` (``enter_repo``), ``LOG_FILE`` (``open_log``), ``HELD`` (``hold``, ``hold_dir``), ``TREE_FD``
(``hold_tree``), ``SELECT_OLDER``, ``SELECT_NEWER``, ``SELECT_FIRST``, ``SELECT_LAST``, ``SELECT_EXCEPT_LAST`` and
``HUMAN`` (``parse_select_options``), ``IDS`` (``read_ids``), and ``EXCLUDE_PATTERNS`` and ``EXCLUDE_PARAMS``
(``build_exclude_params``).

Without ``INSTALLED_VERSION``, ``print_version`` reads the checkout that holds ``SCRIPT_PATH``: its newest ``v`` tag,
its commit, ``-dirty`` when a tracked file differs, and the commit date.

EXIT STATUS
===========

``die`` takes the status, 1 by default.
The library names three:

``EXIT_ERROR``, 1
   An error, such as no ``CONFIG`` in the current directory or its parents

``EXIT_INVALID_ARGS``, 2
   A wrong invocation: an unknown ``list`` argument, a filter without a number, an argument to a command that takes none,
   ids given and piped in together, or neither with a terminal on stdin

``EXIT_CONFIG_ERROR``, 3
   A configuration that is missing, cannot be read, leaves a required variable empty or sets an unknown key

An unknown key or ``list`` argument is named with the nearest spelling, which is the candidate the fewest edits away, a swap of
two neighbours counting as one, when that is at most a third of the word's length.

DEVELOPMENT
===========

The library has no tests of its own.
The pytest suites of archivectl and snapshotctl run it through the tools, with the change checked out in ``lib/``:

::

   make test       # in archivectl or snapshotctl

Here ``make test`` runs only the test of the pages.

::

   make docs       # write man/backuplib.7 and site/backuplib/index.html from docs/backuplib.rst
   make install    # man/backuplib.7 into PREFIX/share/man/man7, PREFIX being ~/.local unless given

docs/backuplib.rst is the one source of the man page and the site page; pandoc renders both with docs/man.lua and
docs/template.html.
A test fails when a committed page differs from what ``make docs`` would write.
backuplib is a library, so it has no binary and no completions.

SEE ALSO
========

archivectl(1), snapshotctl(1)
