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

# Run the specs against one zsh from ZSH_VERSIONS, built in Docker (as your
# uid, so files it writes in the repo stay yours)
test-zsh VERSION:
    docker build --build-arg TEST_ZSH_VERSION={{VERSION}} -t zsh-autosuggestions-test:{{VERSION}} .
    docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp -v "$PWD:/zsh-autosuggestions" zsh-autosuggestions-test:{{VERSION}} make test

# Fail when the committed zsh-autosuggestions.zsh does not match src/
check-built:
    make -B
    git diff --exit-code -- zsh-autosuggestions.zsh || { echo "zsh-autosuggestions.zsh is out of date: run make and commit it" >&2; exit 1; }

# Parse every zsh and Ruby file, shellcheck the scripts, and check the built file
lint: check-built
    for f in src/*.zsh src/strategies/*.zsh zsh-autosuggestions.zsh zsh-autosuggestions.plugin.zsh; do zsh -n "$f"; done
    for f in spec/*.rb spec/*/*.rb; do ruby -c "$f" >/dev/null; done
    shellcheck install_test_zsh.sh
