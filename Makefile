# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Chris <goabonga@pm.me>

PREFIX  ?= /usr/local
BUILD   := build
BINDIR  := $(PREFIX)/bin

BIN := bin/session-gpd
BUILT := $(addprefix $(BUILD)/,$(BIN))
# The tests run a staged installation whose prefix is the staging tree itself,
# so that the installed files find each other there.
TESTROOT := $(CURDIR)/$(BUILD)/test
STAGE    := BUILD=$(BUILD)/stage PREFIX=$(TESTROOT)/usr

.PHONY: all help test clean install

all: $(BUILT) ## Copy the files to install into build/ (default target).

$(BUILD)/%: %
	@mkdir -p $(@D)
	cp $< $@

test: ## Run the tests on a staged installation.
	@$(MAKE) --no-print-directory $(STAGE) install >/dev/null
	@for t in tests/test-*.sh; do sh $$t $(TESTROOT) || exit 1; done

install: all ## Install under PREFIX, honouring DESTDIR.
	install -d $(DESTDIR)$(BINDIR)
	install -m755 $(addprefix $(BUILD)/,$(BIN)) $(DESTDIR)$(BINDIR)/

clean: ## Remove build artifacts.
	rm -rf $(BUILD)

help: ## Show the targets and the build options.
	@printf 'Usage: make [target] [VARIABLE=value ...]\n\nTargets:\n'
	@awk 'BEGIN {FS = ":.*## "} /^[a-zA-Z_-]+:.*## / {printf "  %-14s %s\n", $$1, $$2}' $(MAKEFILE_LIST)
	@printf '\nOptions:\n'
	@printf '  %-14s %s\n' \
		'PREFIX' 'Installation prefix (default: /usr/local).' \
		'DESTDIR' 'Installation staging directory.'
