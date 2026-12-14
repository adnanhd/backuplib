PREFIX ?= $(HOME)/.local
BINDIR ?= $(PREFIX)/bin
LIBDIR ?= $(PREFIX)/lib/borg-rsnap
LIBEXECDIR ?= $(PREFIX)/libexec/borg-rsnap
BASH_COMPLETIONS_DIR ?= $(PREFIX)/share/bash-completion/completions
FISH_COMPLETIONS_DIR ?= $(HOME)/.config/fish/completions
ZSH_COMPLETIONS_DIR ?= $(PREFIX)/share/zsh/site-functions
MAN1DIR ?= $(PREFIX)/share/man/man1
MAN5DIR ?= $(PREFIX)/share/man/man5

install: borg-up rsnap
	@echo "Installing scripts..."
	install -d $(BINDIR)
	install -m 755 borg-up rsnap $(BINDIR)
	@echo "Installing libraries..."
	install -d $(LIBDIR)
	install -m 644 lib/*.sh $(LIBDIR)
	@echo "Installing command modules..."
	install -d $(LIBEXECDIR)/borg-up
	install -d $(LIBEXECDIR)/rsnap
	install -m 644 libexec/borg-up/*.sh $(LIBEXECDIR)/borg-up
	install -m 644 libexec/rsnap/*.sh $(LIBEXECDIR)/rsnap
	@echo "Installing Bash completions..."
	install -d $(BASH_COMPLETIONS_DIR)
	install -m 644 completions/bash/borg-up.bash $(BASH_COMPLETIONS_DIR)/borg-up
	install -m 644 completions/bash/rsnap.bash $(BASH_COMPLETIONS_DIR)/rsnap
	@echo "Installing Fish completions..."
	install -d $(FISH_COMPLETIONS_DIR)
	install -m 644 completions/fish/borg-up.fish $(FISH_COMPLETIONS_DIR)/borg-up.fish
	install -m 644 completions/fish/rsnap.fish $(FISH_COMPLETIONS_DIR)/rsnap.fish
	@echo "Installing Zsh completions..."
	install -d $(ZSH_COMPLETIONS_DIR)
	install -m 644 completions/zsh/_borg-up $(ZSH_COMPLETIONS_DIR)/_borg-up
	install -m 644 completions/zsh/_rsnap $(ZSH_COMPLETIONS_DIR)/_rsnap
	@echo "Installing manual pages..."
	install -d $(MAN1DIR) $(MAN5DIR)
	install -m 644 man/borg-up.1 $(MAN1DIR)
	install -m 644 man/rsnap.1 $(MAN1DIR)
	install -m 644 man/borg-up.borgbackup.5 $(MAN5DIR)
	install -m 644 man/rsnap.myrsyncbackup.5 $(MAN5DIR)
	@echo "Installation complete."

uninstall:
	@echo "Uninstalling scripts..."
	rm -f $(BINDIR)/borg-up $(BINDIR)/rsnap
	rm -rf $(LIBDIR)
	rm -rf $(LIBEXECDIR)
	rm -f $(BASH_COMPLETIONS_DIR)/borg-up $(BASH_COMPLETIONS_DIR)/rsnap
	rm -f $(FISH_COMPLETIONS_DIR)/borg-up.fish $(FISH_COMPLETIONS_DIR)/rsnap.fish
	rm -f $(ZSH_COMPLETIONS_DIR)/_borg-up
	rm -f $(ZSH_COMPLETIONS_DIR)/_rsnap
	rm -f $(MAN1DIR)/borg-up.1
	rm -f $(MAN1DIR)/rsnap.1
	rm -f $(MAN5DIR)/borg-up.borgbackup.5
	rm -f $(MAN5DIR)/rsnap.myrsyncbackup.5
	@echo "Uninstallation complete."

# Writes man/*.1, man/*.5 and site/*/index.html from docs/*.rst and the source; pandoc renders them.
docs:
	python3 scripts/gen-docs.py

test:
	tests/test.sh

.PHONY: install uninstall docs test
