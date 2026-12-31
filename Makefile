# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Chris <goabonga@pm.me>

PREFIX  ?= /usr/local
SYSCONFDIR ?= /etc
SHELLCHECK ?= shellcheck
BUILD   := build
BINDIR  := $(PREFIX)/bin
DATADIR := $(PREFIX)/share/session-gpd
MANDIR  := $(PREFIX)/share/man

BIN := bin/session-gpd
# The configurations of foot, installed in DATADIR.
DATA := share/foot.ini
MAN := doc/session-gpd.1
BUILT := $(addprefix $(BUILD)/,$(BIN) $(DATA) $(MAN))
SCRIPTS := $(BIN) $(wildcard scripts/*.sh)
TESTS   := $(wildcard tests/*.sh)
# What format-check reads besides the scripts.
TEXTS   := $(MAN) etc/session-gpd.conf $(DATA)
# The tests run a staged installation whose prefix is the staging tree itself,
# so that the installed files find each other there.
TESTROOT := $(CURDIR)/$(BUILD)/test
STAGE    := BUILD=$(BUILD)/stage PREFIX=$(TESTROOT)/usr SYSCONFDIR=$(TESTROOT)/etc

.PHONY: all help test format-check lint clean install

all: $(BUILT) ## Write the installation paths into the files, in build/ (default target).

# The installed files find each other through the installation paths written
# into them: they are rebuilt when a path changes.
PATHS := $(DATADIR) $(SYSCONFDIR)
$(BUILD)/paths: FORCE
	@mkdir -p $(BUILD)
	@echo '$(PATHS)' | cmp -s - $@ || echo '$(PATHS)' >$@

FORCE:

$(BUILD)/%: % $(BUILD)/paths
	@mkdir -p $(@D)
	sed -e 's|@DATADIR@|$(DATADIR)|g' \
		-e 's|@SYSCONFDIR@|$(SYSCONFDIR)|g' $< >$@
	@if [ -x $< ]; then chmod +x $@; fi

test: ## Run the tests on a staged installation.
	@$(MAKE) --no-print-directory $(STAGE) install >/dev/null
	@for t in tests/test-*.sh; do sh $$t $(TESTROOT) || exit 1; done

format-check: ## Check the syntax and the whitespace of the scripts without modifying files.
	sh scripts/format-check.sh $(SCRIPTS) $(TESTS) $(TEXTS)

# SC2016: the stub programs of the tests are single-quoted scripts.
lint: ## Analyse the scripts with shellcheck.
	$(SHELLCHECK) -x $(SCRIPTS)
	$(SHELLCHECK) -x -e SC2016 $(TESTS)

install: all ## Install under PREFIX, honouring DESTDIR.
	install -d $(DESTDIR)$(BINDIR)
	install -m755 $(addprefix $(BUILD)/,$(BIN)) $(DESTDIR)$(BINDIR)/
	install -d $(DESTDIR)$(DATADIR)
	install -m644 $(addprefix $(BUILD)/,$(DATA)) $(DESTDIR)$(DATADIR)/
	install -Dm644 etc/session-gpd.conf $(DESTDIR)$(SYSCONFDIR)/session-gpd.conf
	install -Dm644 $(BUILD)/$(MAN) $(DESTDIR)$(MANDIR)/man1/session-gpd.1

clean: ## Remove build artifacts.
	rm -rf $(BUILD)

help: ## Show the targets and the build options.
	@printf 'Usage: make [target] [VARIABLE=value ...]\n\nTargets:\n'
	@awk 'BEGIN {FS = ":.*## "} /^[a-zA-Z_-]+:.*## / {printf "  %-14s %s\n", $$1, $$2}' $(MAKEFILE_LIST)
	@printf '\nOptions:\n'
	@printf '  %-14s %s\n' \
		'PREFIX' 'Installation prefix (default: /usr/local).' \
		'SYSCONFDIR' 'Directory of session-gpd.conf (default: /etc).' \
		'SHELLCHECK' 'shellcheck executable (default: shellcheck).' \
		'DESTDIR' 'Installation staging directory.'
