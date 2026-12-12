SRC_DIR := ./src

SRC_FILES := \
	$(SRC_DIR)/config.zsh \
	$(SRC_DIR)/bind.zsh \
	$(SRC_DIR)/highlight.zsh \
	$(SRC_DIR)/widgets.zsh \
	$(SRC_DIR)/recorder.zsh \
	$(SRC_DIR)/strategies/*.zsh \
	$(SRC_DIR)/fetch.zsh \
	$(SRC_DIR)/async.zsh \
	$(SRC_DIR)/start.zsh

HEADER_FILES := \
	DESCRIPTION \
	URL \
	VERSION \
	LICENSE

PLUGIN_TARGET := zsh-autosuggestions.zsh

# Install test gems inside the repo unless the environment says otherwise
# (the Docker image sets its own BUNDLE_PATH)
export BUNDLE_PATH ?= $(CURDIR)/vendor/bundle

all: $(PLUGIN_TARGET)

$(PLUGIN_TARGET): $(HEADER_FILES) $(SRC_FILES)
	cat $(HEADER_FILES) | sed -e 's/^/# /g' -e 's/ $$//' > $@
	cat $(SRC_FILES) >> $@

.PHONY: clean
clean:
	rm -f $(PLUGIN_TARGET)

# Fail when a file in src/ is missing from SRC_FILES (it would be left out of
# the built file)
.PHONY: check-src
check-src:
	@missing="$(filter-out $(wildcard $(SRC_FILES)),$(wildcard $(SRC_DIR)/*.zsh $(SRC_DIR)/strategies/*.zsh))"; \
		test -z "$$missing" || { echo "not in SRC_FILES in the Makefile: $$missing" >&2; exit 1; }

.PHONY: deps
deps: plugins
	@bundle check >/dev/null 2>&1 || bundle install

# Other plugins for the interop specs in spec/integrations (syntax
# highlighters, zsh-autocomplete), pinned; a spec is skipped for one that is
# missing
PLUGINS_DIR := vendor/plugins
ZSH_SYNTAX_HIGHLIGHTING_REV := 0c549153c86faeac6078497c9c34a4abb11da001
FAST_SYNTAX_HIGHLIGHTING_REV := 3d574ccf48804b10dca52625df13da5edae7f553
ZSH_AUTOCOMPLETE_REV := 750cf53b56a2484ae2a3ab8892098d29b2755174

# Fetch plugin $(1) from github.com/$(2) at commit $(3), unless it is there
# already. The check reads a stamp file, not git, so a checkout git can't read
# (no git in a container, another uid) is kept; a new fetch goes to a temporary
# directory and replaces the old copy only when it succeeds.
define fetch_plugin
	@test "$$(cat $(PLUGINS_DIR)/$(1)/.zas-rev 2>/dev/null)" = "$(3)" || { \
		tmp=$(PLUGINS_DIR)/.fetch-$(1) && rm -rf $$tmp && mkdir -p $$tmp && \
		git -C $$tmp init -q && \
		git -C $$tmp fetch -q --depth 1 https://github.com/$(2) $(3) && \
		git -C $$tmp checkout -q FETCH_HEAD && \
		echo $(3) > $$tmp/.zas-rev && \
		rm -rf $(PLUGINS_DIR)/$(1) && mv $$tmp $(PLUGINS_DIR)/$(1); } || { \
		rm -rf $(PLUGINS_DIR)/.fetch-$(1); \
		echo "warning: could not fetch $(2); its specs will be skipped"; }
endef

.PHONY: plugins
plugins:
	$(call fetch_plugin,zsh-syntax-highlighting,zsh-users/zsh-syntax-highlighting,$(ZSH_SYNTAX_HIGHLIGHTING_REV))
	$(call fetch_plugin,fast-syntax-highlighting,zdharma-continuum/fast-syntax-highlighting,$(FAST_SYNTAX_HIGHLIGHTING_REV))
	$(call fetch_plugin,zsh-autocomplete,marlonrichert/zsh-autocomplete,$(ZSH_AUTOCOMPLETE_REV))

.PHONY: test
test: all deps
	@test -n "$$TEST_ZSH_BIN" && echo "Testing zsh binary: $(TEST_ZSH_BIN)" || true
	bundle exec rspec $(TESTS)
