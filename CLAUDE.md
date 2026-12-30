# CLAUDE.md

Personal fork of [zsh-users/zsh-autosuggestions](https://github.com/zsh-users/zsh-autosuggestions).
`origin` is the fork (njhoffman), `upstream` is zsh-users. `main` tracks upstream `master`.

## Layout

- `src/*.zsh`, `src/strategies/*.zsh`: the source. Edit these, never the built file by hand.
- `zsh-autosuggestions.zsh`: the built, committed plugin (`make`). It is what users
  source, so rebuild and commit it with every source change. The header comes from
  `DESCRIPTION`, `URL`, `VERSION` and `LICENSE`; the Makefile lists the concatenation order.
- `zsh-autosuggestions.plugin.zsh`: the oh-my-zsh/antigen entry point, sources the built file.
- `spec/`: rspec integration tests. Each example starts `zsh -f` in a private tmux
  server (`tmux -L <random>`), sources the built file and drives it with send-keys.
- `ZSH_VERSIONS`, `Dockerfile`, `install_test_zsh.sh`: the CI matrix (zsh 5.8.1, 5.9, 5.9.2 and 5.9.3; 5.8 is the minimum),
  one Docker image per zsh version. A separate, non-blocking job builds zsh master fresh (also weekly);
  `just test-zsh master` runs it locally.

## Build and test

- `make` rebuilds `zsh-autosuggestions.zsh`; `make test` rebuilds, installs missing gems
  (`make deps`), then runs `bundle exec rspec`.
- Gems go to `vendor/bundle` in the repo (gitignored; the Makefile sets `BUNDLE_PATH` unless it
  is already set). Bundler 4 no longer falls back to the user gem dir when the system one is
  read-only, so a plain `bundle install` outside make fails here. Ruby 3.3.
- One file: `make test TESTS=spec/strategies/history_spec.rb`. Another zsh: `TEST_ZSH_BIN=/path/zsh`.
- `just` lists the tasks: `build`, `test` (through test-progress when installed, else `make test`),
  `test-zsh VERSION` (Docker image with that zsh built from source), `check-built` and `lint`
  (`check-src`, `zsh -n` on every zsh file, `ruby -c` on the specs, shellcheck on `install_test_zsh.sh`, `check-built`, and `check-changelog` (VERSION has its CHANGELOG section and link; [Unreleased] has entries once `src/` differs from VERSION's tag);
  CI runs it).
- Full suite: `TEST_PROGRESS_MODE=pane just test` under Monitor. The suite passes in full on zsh 5.9;
  a failure is a regression.
- Test shells must not touch real history or pick up the vi keymap: `spec/terminal_session.rb`
  starts them with `HISTFILE= SHELL_HISTORY=off EDITOR= VISUAL=`, and with `ZDOTDIR` and `XDG_STATE_HOME`
  set to a scratch directory per session, so `compinit` (which writes `$ZDOTDIR/.zcompdump`) and the recorder
  never write into `$HOME`. Keep it that way; spec/integrations/test_shell_spec.rb checks it.

## Conventions

- Tabs in zsh, 2 spaces in Ruby (`.editorconfig`).
- Code must keep working on every zsh in `ZSH_VERSIONS` (5.8 and later); the version check at the top of
  `src/config.zsh` refuses older shells. Guard features newer than 5.8 with `is-at-least`.
- Functions run with `emulate -L zsh` where they touch options; never leak globals
  (declare loop variables `local`).
- Internal names are `_zsh_autosuggest_*` / `_ZSH_AUTOSUGGEST_*`; user options are
  `ZSH_AUTOSUGGEST_*`, set only if unset in `src/config.zsh`, and documented in README.md.
- Every behavior change gets a spec.

## Versioning

- Version lives in `VERSION` (with a leading `v`, as upstream writes it; it ends up in the
  built file's header). Tags are annotated `vX.Y.Z`.
- Upstream tags (v0.7.1 and earlier) are fetched from `upstream`; never push upstream's tags to `origin`.
- CHANGELOG.md is Keep a Changelog, ending in link references: a release adds its `[X.Y.Z]:` compare
  link and moves `[Unreleased]:` to compare from its tag. TODO.md is the backlog, including triaged upstream
  issues, PRs and fork changes (numbers refer to zsh-users/zsh-autosuggestions).
