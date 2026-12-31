# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Chris <goabonga@pm.me>

PREFIX  ?= /usr/local
SHELLCHECK ?= shellcheck
BUILD   := build
BINDIR  := $(PREFIX)/bin
MANDIR  := $(PREFIX)/share/man

BIN := bin/session-gpd
MAN := doc/session-gpd.1
BUILT := $(addprefix $(BUILD)/,$(BIN) $(MAN))
SCRIPTS := $(BIN) $(wildcard scripts/*.sh)
TESTS   := $(wildcard tests/*.sh)
# What format-check reads besides the scripts.
TEXTS   := $(MAN)
# The tests run a staged installation whose prefix is the staging tree itself,
# so that the installed files find each other there.
TESTROOT := $(CURDIR)/$(BUILD)/test
STAGE    := BUILD=$(BUILD)/stage PREFIX=$(TESTROOT)/usr

.PHONY: all help test format-check lint clean install

all: $(BUILT) ## Copy the files to install into build/ (default target).

$(BUILD)/%: %
	@mkdir -p $(@D)
	cp $< $@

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
	install -Dm644 $(BUILD)/$(MAN) $(DESTDIR)$(MANDIR)/man1/session-gpd.1

clean: ## Remove build artifacts.
	rm -rf $(BUILD)

help: ## Show the targets and the build options.
	@printf 'Usage: make [target] [VARIABLE=value ...]\n\nTargets:\n'
	@awk 'BEGIN {FS = ":.*## "} /^[a-zA-Z_-]+:.*## / {printf "  %-14s %s\n", $$1, $$2}' $(MAKEFILE_LIST)
	@printf '\nOptions:\n'
	@printf '  %-14s %s\n' \
		'PREFIX' 'Installation prefix (default: /usr/local).' \
		'SHELLCHECK' 'shellcheck executable (default: shellcheck).' \
		'DESTDIR' 'Installation staging directory.'
