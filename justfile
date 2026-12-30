# zsh-autosuggestions tasks; `just` lists them

set shell := ["bash", "-euo", "pipefail", "-c"]

default:
    @just --list

# Build zsh-autosuggestions.zsh from src/
build:
    make

# Run the specs (TESTS=spec/x_spec.rb for some); through test-progress when installed
test *ARGS:
    #!/usr/bin/env bash
    set -euo pipefail
    tp=$(command -v test-progress || echo "$HOME/.shell/scripts/test-progress")
    if [[ -x $tp ]]; then
        exec "$tp" run -- make test {{ARGS}}
    fi
    exec make test {{ARGS}}

# It runs as your uid, so files it writes in the repo stay yours
# Run the specs against one zsh from ZSH_VERSIONS, built in Docker
test-zsh VERSION:
    docker build --build-arg TEST_ZSH_VERSION={{VERSION}} -t zsh-autosuggestions-test:{{VERSION}} .
    docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp -v "$PWD:/zsh-autosuggestions" zsh-autosuggestions-test:{{VERSION}} make test

# It builds to a temporary file, so the checked-in file is left alone; CI checks the committed one
# Fail when zsh-autosuggestions.zsh does not match src/
check-built:
    #!/usr/bin/env bash
    set -euo pipefail
    tmp=$(mktemp)
    trap 'rm -f "$tmp"' EXIT
    make -s -B PLUGIN_TARGET="$tmp" "$tmp"
    cmp -s "$tmp" zsh-autosuggestions.zsh || { echo "zsh-autosuggestions.zsh is out of date: run make (and commit it)" >&2; exit 1; }

# Also fails when the plugin changed since VERSION's tag and [Unreleased] is empty (skipped without the tag)
# Fail when VERSION has no CHANGELOG.md section or compare link
check-changelog:
    #!/usr/bin/env bash
    set -euo pipefail
    v=$(sed 's/^v//' VERSION)
    grep -q "^## \[$v\] - " CHANGELOG.md || { echo "CHANGELOG.md has no ## [$v] section for VERSION" >&2; exit 1; }
    grep -q "^\[$v\]: .*\.\.\.v$v$" CHANGELOG.md || { echo "CHANGELOG.md has no [$v]: compare link" >&2; exit 1; }
    if git rev-parse -q --verify "refs/tags/v$v" >/dev/null && ! git diff --quiet "v$v" -- src zsh-autosuggestions.plugin.zsh; then
        awk '/^## \[Unreleased\]/ { on = 1; next } /^## \[/ { on = 0 } on && NF' CHANGELOG.md | grep -q . ||
            { echo "src/ changed since v$v, but CHANGELOG.md's [Unreleased] is empty" >&2; exit 1; }
    fi

# Parse every zsh and Ruby file, shellcheck the scripts, check the built file and CHANGELOG
lint: check-built check-changelog
    make -s check-src
    for f in src/*.zsh src/strategies/*.zsh zsh-autosuggestions.zsh zsh-autosuggestions.plugin.zsh; do zsh -n "$f"; done
    for f in spec/*.rb spec/*/*.rb; do ruby -c "$f" >/dev/null; done
    shellcheck install_test_zsh.sh
