SRC_DIR := ./src

SRC_FILES := \
	$(SRC_DIR)/config.zsh \
	$(SRC_DIR)/bind.zsh \
	$(SRC_DIR)/highlight.zsh \
	$(SRC_DIR)/widgets.zsh \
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
	cat $(HEADER_FILES) | sed -e 's/^/# /g' > $@
	cat $(SRC_FILES) >> $@

.PHONY: clean
clean:
	rm $(PLUGIN_TARGET)

.PHONY: deps
deps: highlighters
	@bundle check >/dev/null 2>&1 || bundle install

# Syntax highlighters for spec/integrations/syntax_highlighting_spec.rb,
# pinned; the spec is skipped for one that is missing
HIGHLIGHTERS_DIR := vendor/highlighters
ZSH_SYNTAX_HIGHLIGHTING_REV := 0c549153c86faeac6078497c9c34a4abb11da001
FAST_SYNTAX_HIGHLIGHTING_REV := 3d574ccf48804b10dca52625df13da5edae7f553

define fetch_highlighter
	@test "$$(git -C $(HIGHLIGHTERS_DIR)/$(1) rev-parse HEAD 2>/dev/null)" = "$(3)" || { \
		rm -rf $(HIGHLIGHTERS_DIR)/$(1) && mkdir -p $(HIGHLIGHTERS_DIR)/$(1) && \
		git -C $(HIGHLIGHTERS_DIR)/$(1) init -q && \
		git -C $(HIGHLIGHTERS_DIR)/$(1) fetch -q --depth 1 https://github.com/$(2) $(3) && \
		git -C $(HIGHLIGHTERS_DIR)/$(1) checkout -q FETCH_HEAD; } || \
		echo "warning: could not fetch $(2); its specs will be skipped"
endef

.PHONY: highlighters
highlighters:
	$(call fetch_highlighter,zsh-syntax-highlighting,zsh-users/zsh-syntax-highlighting,$(ZSH_SYNTAX_HIGHLIGHTING_REV))
	$(call fetch_highlighter,fast-syntax-highlighting,zdharma-continuum/fast-syntax-highlighting,$(FAST_SYNTAX_HIGHLIGHTING_REV))

.PHONY: test
test: all deps
	@test -n "$$TEST_ZSH_BIN" && echo "Testing zsh binary: $(TEST_ZSH_BIN)" || true
	bundle exec rspec $(TESTS)
