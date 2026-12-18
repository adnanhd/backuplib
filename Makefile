# python writes no bytecode into the checkout, so make docs and make test leave the tree clean
export PYTHONDONTWRITEBYTECODE = 1

PREFIX ?= $(HOME)/.local
MAN7DIR ?= $(PREFIX)/share/man/man7
# The recipes read these paths from the environment, so a path is never part of a command's text
export PREFIX MAN7DIR

# A library has no binary and no completions: its man page, section 7, is all that is installed. A tool's own
# make install copies lib/common.sh.
install: man/backuplib.7
	install -Dm644 man/backuplib.7 "$$MAN7DIR/backuplib.7"
	! command -v makewhatis >/dev/null || makewhatis "$$PREFIX/share/man"

# Writes man/backuplib.7 and site/backuplib/index.html; pandoc renders both from docs/backuplib.rst.
docs:
	BACKUPLIB_WRITE_DOCS=1 python3 -m pytest -q tests/test_pages.py

# The suites of archivectl and snapshotctl run the library; here are the page test and the order of the tool_dir places.
test:
	python3 -m pytest -q tests

.PHONY: install docs test
