# TODO

Backlog for the njhoffman fork of zsh-autosuggestions. It holds findings from a read of `src/` and `spec/`,
a baseline test run (zsh 5.9, tmux 3.9), and a triage of the upstream open issues (170), the open and recently
closed pull requests (44 + 60) and 69 active forks. `#N` refers to zsh-users/zsh-autosuggestions.
To apply an upstream PR, take only `src/` and `spec/`:
`gh pr diff N -R zsh-users/zsh-autosuggestions | git apply -3 --exclude=zsh-autosuggestions.zsh`, then `make`.

Reviewed: 2026-12-30

Categories: bug feature refactor docs test chore perf compat ci cleanup improvement

## Completed

### Fork setup and tooling (completed 2026-12-12)

- [x] **Fork versioning, changelog and Claude notes.** (p1) [chore] (added 2026-12-11) (done 2026-12-11 22:31) Start at v0.8.0, Keep a Changelog, CLAUDE.md, this file.
- [x] **Pin the test shell environment.** (p1) [test] (added 2026-12-11) (done 2026-12-11 22:31) `HISTFILE= SHELL_HISTORY=off EDITOR= VISUAL=` in `spec/terminal_session.rb`.
    Test shells could write to an inherited `HISTFILE`, and `EDITOR=nvim` put `zsh -f` in vi mode, failing
    4 specs (kill ring, bracketed paste, 2 wrapped-widget specs).
- [x] **Refresh the Ruby test toolchain.** (p1) [chore] (added 2026-12-11) (done 2026-12-11 22:56) `Gemfile.lock` (2016: rspec 3.5, byebug 9, bundler 1.13) does not install on Ruby 3.3.
    Also `.ruby-version` 2.5.3, `Dockerfile` `ruby:2.5.3-alpine`, `.rubocop.yml` TargetRubyVersion 2.3.
    Today the suite runs only against a scratch bundle (see CLAUDE.md). Fix: `bundle lock --update`
    on Ruby 3.3, drop `pry-byebug` (only `require 'pry'` is used: keep `pry`), move the Dockerfile to a
    current ruby-alpine, and check that rspec-wait 1.x keeps `wait_for` semantics (baseline passes with it).
- [x] **Add a justfile with test and lint recipes.** (p2) [chore] (added 2026-12-11) (done 2026-12-12 00:05) One entry point that `test-progress` and CI share.
    `just build` (make), `just test` (rspec through `test-progress run`), `just test-zsh VERSION` (Docker image for
    one zsh from `ZSH_VERSIONS`), `just lint` (`zsh -n` on src, rubocop on spec).
- [x] **Update GitHub Actions.** (p2) [chore] (added 2026-12-11) (done 2026-12-12 00:05) `actions/checkout@v3` and `actions/cache@v3` run on deprecated Node versions.
    `.github/workflows/integration.yml`: move to `@v4`, and decide whether the fork runs the full 12-version matrix
    (each zsh is built from source in Docker; cached, but slow on a cold cache).
- [x] **CI check that the built file matches src.** (p2) [chore] (added 2026-12-11) (done 2026-12-12 00:05) Run `make` and fail on a diff in `zsh-autosuggestions.zsh` (#444).
    Every upstream PR that edited only the built file (#832, #725, #757, #724) shows how easy drift is.
- [x] **Point URL and README at the fork.** (p3) [docs] (added 2026-12-11) (done 2026-12-11 22:39) `URL` (copied into the built file's header) and the install docs still name zsh-users.
    Decide whether the fork is installed from njhoffman/zsh-autosuggestions; if so update `URL`, README install
    snippets and INSTALL.md clone URLs, and keep the upstream credit.
- [x] **Decide the minimum zsh version.** (p3) [refactor] (added 2026-12-11) (done 2026-12-11 22:39) Raised to 5.8. `ZSH_VERSIONS` starts at 4.3.11; most workarounds in src exist for zsh < 5.4.
    Raising the floor to 5.0.8 allows the `(b)` flag (TODOs in `src/strategies/history.zsh:19`,
    `match_prev_cmd.zsh:30`); to 5.4 drops the zpty `zshexit` hack and the `KEYS_QUEUED_COUNT` fallback; to 5.8
    drops the `command true` fork in `src/async.zsh`. Fewer versions also make CI cheaper.

### Async mode (completed 2026-12-12)

- [x] **Async delivery overwrites $LASTWIDGET.** (p1) [bug] (added 2026-12-11) (done 2026-12-11 23:08) Breaks consecutive kills, `copy-earlier-word` and `up-line-or-beginning-search` with async on, the default (#696, #363, #526; PR #858).
    The `zle -F` handler runs `zle autosuggest-suggest`, which becomes LASTWIDGET. #858 calls it with `-f nolast` on
    zsh >= 5.9 and re-asserts `zle -f kill` for older zsh via a new `ZSH_AUTOSUGGEST_ZLE_KILL_WIDGETS`. Rebase its
    async hunk onto `builtin exec`; add specs: two `backward-kill-word` append to CUTBUFFER with async on, and an
    `up-line-or-beginning-search` repeat (start from `spec/kill_ring_spec.rb`). Supersedes #551 and #795.
- [x] **Consecutive kills don't append in async mode.** (p1) [bug] (added 2026-12-11) (done 2026-12-11 23:21) Option 2: no fetch after kill widgets in async mode. A suggestion delivered between two kills makes the second one start a new cut buffer entry (#363, #526).
    Sync mode is fixed (kill-flag wrappers, `ZSH_AUTOSUGGEST_ZLE_KILL_WIDGETS`). In async mode zle drops the kill
    state when the `zle -F` handler runs a widget: neither `zle -f kill` inside the delivery widget nor
    `-f nolast` keeps it (tested on 5.9; `$LASTWIDGET` itself is preserved). Options: fetch synchronously after kill
    widgets (no handler involved; slow strategies would block), skip fetching after kills until a non-kill widget,
    or find the zle code path that clears it (zle_main.c handler loop) and ask zsh-workers. Spec pending in
    `spec/kill_ring_spec.rb`.
- [x] **Async fd and process handling fixes.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 23:24) Replay upstream's unmerged `fixes/romkatv-async-fixes` branch (PR #753, also in the Menchen fork).
    8 small commits to `src/async.zsh`: clear globals after a response, avoid an unset param without zsh/system,
    `kill -TERM --`, check MONITOR right after the fork, `echo -nE -`. Keep `builtin exec` (#628) and skip the branch's
    stale config.zsh/widgets.zsh diffs (they revert 0.7.1). The branch clears `_ZSH_AUTOSUGGEST_ASYNC_PID`; the
    variable is `_ZSH_AUTOSUGGEST_CHILD_PID`, so fix that typo or a stale PID gets killed on the next request.
- [x] **File descriptor leak on the error path.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 23:24) "too many open files" after long sessions (#815, #800).
    `_zsh_autosuggest_async_response` closes the fd only on success/hup. On `err`/`nval` it removes the handler but leaves
    the fd open. The cancel check `{ true <&$FD }` also passes when the fd number was reused by something else (#800:
    a zshaddhistory hook), and the plugin then closes a foreign fd. Close on every branch and only ever touch the fd
    the plugin opened. Check overlap with the romkatv branch first.
- [x] **Aliased echo corrupts async suggestions.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 23:24) An `echo` alias or function defined after sourcing applies inside `<( ... )` (#843, #779, #803; PR #853).
    `alias echo='echo -n'` kills every suggestion; a suggestion starting with `-` is read as an option. Use
    `builtin print -r -- $sysparams[pid]` and `builtin print -rn -- "$suggestion"`, and `builtin` for `read`/`kill` in
    `src/async.zsh`, `src/util.zsh` and `src/strategies/completion.zsh`. Spec: suggestion `-x foo`, and `alias echo=false`.
- [x] **Ctrl-C sometimes keeps the line on zsh < 5.8.** (p3) [bug] (added 2026-12-11) (done 2026-12-11 22:39) Moot: zsh 5.8 is the minimum. The `is-at-least 5.8 || command true` workaround races with the terminal (#861).
    Only RHEL 8-era zsh. Moot if the minimum zsh is raised to 5.8; otherwise skip (PR #868 was judged no gain on 5.9).

### Widget wrapping and binding (completed 2026-12-12)

- [x] **Builtin widget shim drops its arguments.** (p1) [bug] (added 2026-12-11) (done 2026-12-11 23:03) `zle .$widget` without `-- "$@"` breaks select-word-style kills and `insert-last-word -- -1 1` (#857, #748; PR #866).
    `src/bind.zsh`: `eval "_zsh_autosuggest_orig_${(q)widget}() { zle .${(q)widget} -- \"\$@\" }"`. Also quote
    `$@` in `_zsh_autosuggest_invoke_original_widget` so empty arguments survive. Cherry-pick #866 as is.
- [x] **replace-string loses the command buffer.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 23:28) Fixed by argument forwarding (0.10.0); #867's spec added. The wrapper treats read-from-minibuffer's `zle undo N` as an edit (#848; PR #867).
    Take only #867's widgets.zsh hunk (invoke `*-undo` with args directly) and its spec, on top of #866.
- [x] **User options break the plugin's functions.** (p2) [compat] (added 2026-12-11) (done 2026-12-11 23:39) POSIX_IDENTIFIERS, FORCE_FLOAT, NOUNSET, KSH_ARRAYS (#838, #679, #650, #565, #756; PR #870).
    #870 is applied (0.10.0: `${#VAR}` everywhere, POSIX_IDENTIFIERS spec). Still open: add `emulate -L zsh` to the
    `_zsh_autosuggest_widget_*` wrappers and highlight helpers, but not around the call to the original widget, and
    load the plugin body under `emulate zsh -c` so KSH_ARRAYS at source time cannot drop widget definitions.
- [x] **IFS-dependent eval wrapping completion widgets.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 23:26) `IFS=$'\n'` gives "zle: not enough arguments for -C" (#825, #732, #509; PR #832 is built-file only).
    `src/bind.zsh`: replace the eval with `local -a w=("${(@s.:.)widgets[$widget]}");
    zle -C -- "$prefix$bind_count-$widget" "$w[2]" "$w[3]"`. Spec with `IFS=$'\n'` set before sourcing.
- [x] **Widgets starting with `_` can never be wrapped.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 23:34) `_\*` is always ignored, even for widgets listed in CLEAR/ACCEPT/... (#737, #531; PRs #749, #718).
    `_zsh_autosuggest_bind_widgets`: drop a `_*` widget from the ignore set when it is listed in one of the action
    arrays. Do not take #749 (wraps every `_` widget) or #718 (forks `$(bindkey)` every precmd).
- [x] **run-help and which-command include the suggestion.** (p2) [bug] (added 2026-12-11) (done 2026-12-12 04:45) Ignored by default, so POSTDISPLAY lands in the pushed line (`run-help gitatus`) (#854).
    Moving them to CLEAR breaks them: they take the command from the widget name and run `.run-help`. Give them a
    wrapper that clears POSTDISPLAY and calls the original under its own name (`zle -A`), or clear in a
    `add-zle-hook-widget line-finish` hook. PR #864 was judged too fragile.
- [x] **Non-ASCII widget names rebind forever.** (p3) [bug] (added 2026-12-11) (done 2026-12-12 00:41) Non-ASCII names bind once on 5.8.1 and 5.9; the real bug left was a `$` in the name expanded in the bind count. `(q)` quotes the generated name differently from the `case` pattern; `.foo is protected` errors (#585, #653; PRs #725, #757).
    Iterate `${(k)widgets}` instead of parsing `zle -la`, filter `.*` explicitly, and build function names without
    `(q)` (or through a lookup table).
- [x] **Bind at once when sourced after the first prompt.** (p3) [feature] (added 2026-12-11) (done 2026-12-12 00:44) zsh-defer and zinit turbo loaders get no suggestions until the next precmd (#481; PR #506).
    In `src/start.zsh`: if zle is active or precmd has run, call `_zsh_autosuggest_start` directly (about 6 lines).
- [x] **Work without function_argzero.** (p2) [compat] (added 2026-12-11) (done 2026-12-11 23:24) `zsh-autosuggestions.plugin.zsh` relies on `$0` (PR #759, by the maintainer).
    Add `0=${(%):-%N}` before the `source`. Cherry-pick as is.
- [x] **zsh-autocomplete and menu-select interplay.** (p3) [compat] (added 2026-12-11) (done 2026-12-12 06:32) Fixed in the pty with zle -C; spec pins zsh-autocomplete. Menu select: the suggestion hides in the menu and returns after a selection (spec); no bug found. The completion strategy finds its widget via `widgets[(r)completion:.complete-word:_main_complete]`, empty under zsh-autocomplete (#751, #726, #201, #747, #816, #649, #664).
    In the pty, create a private `zle -C autosuggest-complete .complete-word _main_complete`. The rest (menu-select
    highlighting, suggestion after a menu selection) needs repros.
- [x] **zsh-syntax-highlighting interop.** (p3) [compat] (added 2026-12-11) (done 2026-12-12 06:23) Retested on zsh 5.9 and 5.8.1: no change needed; the redraw hook of #529 is not needed (z-sy-h uses its own on 5.9). The spec fails #483 on the v0.8.0 build. Stale highlighting after accept; #529 asks for `add-zle-hook-widget zle-line-pre-redraw` (#483, #158, #529, #673).
    Retest against current z-sy-h after the highlight and partial-accept fixes; consider the redraw hook for the
    highlight refresh instead of wrapping.
- [x] **vi-mode accept edge cases.** (p3) [bug] (added 2026-12-11) (done 2026-12-12 00:52) #830 and #528 were the stale suggestion fixed in 0.10.0 (the 0.9.0 build fails the new specs); #709 does not reproduce on 5.9. `vi-forward-word` doubles a path; `l` drops a completion's trailing `/` (#709, #830, #528).
    Check the vicmd cursor handling in `_zsh_autosuggest_accept`/`_zsh_autosuggest_partial_accept` after the stale
    suggestion fix.

### Strategies (completed 2026-12-12)

- [x] **match_prev_cmd never matches commands with glob characters.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 23:30) Upstream's revert was about the (b) flag on old zsh, not this. The previous command is escaped, then compared quoted, so `ls *.txt` is compared with `ls \*.txt`.
    `src/strategies/match_prev_cmd.zsh`: drop `_zsh_autosuggest_escape_command` and compare literally (upstream tried
    in 7f8ff28 and reverted in a1babef; find out why first). Verified by the PR review. Specs with `*` and `"` in the
    previous command.
- [x] **match_prev_cmd leaks a global and forks per fetch.** (p3) [bug] (added 2026-12-11) (done 2026-12-11 23:30) The loop variable `key` is not declared local, and `$(_zsh_autosuggest_escape_command ...)` forks on every keystroke.
    Declare `local key`; with the escaping removed (item above) the fork goes away. If escaping stays, return it in
    `REPLY` instead of a command substitution. `_zsh_autosuggest_escape_command` would then be unused: remove it.
- [x] **match_prev_cmd: configurable depth.** (p3) [feature] (added 2026-12-11) (done 2026-12-12 05:28) Took MAX_CMDS only; matching several previous commands is not done (it forks per depth). Replace the hard-coded 200 and match several previous commands (PR #621).
    Take only `ZSH_AUTOSUGGEST_MATCH_PREV_MAX_CMDS` after the escaping fix; the multi-command part forks per depth.
- [x] **Completion strategy never falls back.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 23:27) With no completion it returns the input itself, so `(completion history)` never reaches history (closed PR #841).
    `src/strategies/completion.zsh`: unset `suggestion` when it equals `$1`. Spec in `spec/strategies/completion_spec.rb`.
- [x] **Completion strategy fires whatever is bound to ^J.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 23:28) `zpty -w` adds a newline, so the child zsh runs the user's ^J widget (#814).
    Use `zpty -wn`, then check that the capture still finishes (the parent reads up to the second NUL).
- [x] **Completion line-feed specs fail locally.** (p2) [test] (added 2026-12-11) (done 2026-12-11 23:45) A real bug: `stty -onlcr` had no effect, the pty turned \n into \r\n. `spec/strategies/completion_spec.rb:19` and `:65` get `baz \` without the `bar` line on zsh 5.9 + tmux 3.9.
    Baseline run 2026-12-11: 68 of the 71 examples that run pass; the third failure is the auto_cd PATH item. Find out whether this is the
    stty/onlcr handling in `_zsh_autosuggest_capture_completion_widget`, a zsh 5.9 change, or tmux capture; compare
    with the 5.9 Docker image from CI.
- [x] **Unknown strategy names error on every keystroke.** (p3) [bug] (added 2026-12-11) (done 2026-12-12 00:45) `_zsh_autosuggest_strategy_$strategy` is called without checking it exists.
    `src/fetch.zsh`: skip (and warn once) when `${+functions[_zsh_autosuggest_strategy_$strategy]}` is 0, so a typo in
    `ZSH_AUTOSUGGEST_STRATEGY` does not print "command not found" on each key.
- [x] **Completion-strategy ignore controls.** (p3) [docs] (added 2026-12-11) (done 2026-12-12 00:49) Documented; the suggested new ignore controls are features left for later. `ZSH_AUTOSUGGEST_COMPLETION_IGNORE` is one extended glob, not a list (#580, #719, #773, #657).
    Document `'(pacman -S*|git *)'`. Possible additions: skip on slow or remote paths, after an unquoted `#`, and an
    ignore pattern matched against the suggestion.

### Performance (completed 2026-12-12)

- [x] **Re-binding every widget on every prompt.** (p2) [perf] (added 2026-12-11) (done 2026-12-11 23:43) 9.6 ms to 0.8 ms per prompt with 598 widgets. 20-200 ms per prompt; 70% of prompt time in one zprof (#544, #548, #470).
    `_zsh_autosuggest_start` re-evals about 200 wrappers each precmd, and re-sourcing .zshrc stacks
    `_zsh_autosuggest_bound_N_*` layers. Keep a fingerprint of `${(kv)widgets}` plus the action arrays and skip the
    rebind when unchanged; this keeps wrapping late-loaded plugins. Measure with zprof before and after.
- [x] **Async request forks and blocks per keystroke.** (p3) [perf] (added 2026-12-11) (done 2026-12-12 05:58) The parent waits on `read` for the child's pid before returning to zle.
    `src/async.zsh`: measure the cost of that wait. Debounce while typing fast (seletskiy fork) and a
    hard timeout for slow strategies (PythonNut fork) are ideas worth measuring.
    Measured (2026-12-12): fork plus the pid read cost 1.4 ms a keystroke under a full config (the read 0.4 ms of it);
    well under key repeat, so no debounce. Slow strategies already run in the child, off the line editor.

### Tests and docs (completed 2026-12-12)

- [x] **Implement the pending specs.** (p3) [test] (added 2026-12-11) (done 2026-12-12 00:46) 5 pending: buffer max size, two highlight style specs, original widget prefix, `zle -U` input stack.
    Closed PR #762 implements the buffer-max-size and input-stack ones (sleep, then expect); write the highlight
    specs with `content(esc_seqs: true)`.
- [x] **auto_cd spec depends on PATH.** (p3) [test] (added 2026-12-11) (done 2026-12-11 23:45) `spec/integrations/auto_cd_spec.rb:9` lists `src2man`, `srconv`... from the host PATH instead of completing `src/`.
    Run the test shell with a minimal PATH, or complete a directory name no command starts with.
- [x] **Regression spec for the -end search widgets.** (p3) [test] (added 2026-12-11) (done 2026-12-12 00:47) `history-beginning-search-*-end` must stay in the default clear list (#619).
- [x] **README FAQ.** (p3) [docs] (added 2026-12-11) (done 2026-12-12 00:49) Most color reports are `fg=8` matching the theme (#538, #560, #765, #806, #785; also #277, #610, #579, #656, #658, #554, #540, #513, #804).
    Cover: invisible suggestion color, the `autosuggest-*` widgets and binding them, per-character accept
    (`forward-char` to PARTIAL_ACCEPT), slow paste with bracketed-paste-magic, MANUAL_REBIND, how to see the
    installed version. Add #717's note: widgets that call `autosuggest-*` must be in IGNORE_WIDGETS.
- [x] **Document ZSH_AUTOSUGGEST_COMPLETIONS_PTY_NAME.** (p3) [docs] (added 2026-12-11) (done 2026-12-12 00:49) Set in `src/config.zsh` but missing from README's configuration list.

### Suggestion correctness (completed 2026-12-12)

- [x] **Stale suggestion kept when keys arrive together.** (p1) [bug] (added 2026-12-11) (done 2026-12-11 22:57) Can run a different command than the one typed (#862; PRs #869, #865).
    `_zsh_autosuggest_modify` (`src/widgets.zsh`) restores `orig_postdisplay` whenever `PENDING`/`KEYS_QUEUED_COUNT`
    is non-zero, even when the widget changed the buffer: `echo hx` + Right + Enter in one burst runs
    `echo hxello world`. Take #869's logic (keep the suggestion only while `orig_buffer$orig_postdisplay` still starts
    with `$BUFFER`, trimmed with `${s:$#BUFFER}`) and #865's spec in `spec/integrations/zle_input_stack_spec.rb`, plus a
    spec for a buffer that got shorter. Likely also behind the paste ghosts (#351, #766, #521, #847) and the fast
    Esc+l case (#528): retest those after.
- [x] **Suggestion color stays on accepted text.** (p1) [bug] (added 2026-12-11) (done 2026-12-11 23:01) zsh 5.9 rewrites `region_highlight` entries, so the exact-string removal misses (#698, #688, #820, #559, #789; PR #850).
    `_zsh_autosuggest_highlight_reset` (`src/highlight.zsh`) removes by string; `fg=1` comes back as `fg=red`.
    Tag the entry with `memo=zsh-autosuggestions` on zsh >= 5.9 and remove by memo; keep the string match for older
    zsh. #850 does this with specs (`spec/highlight_spec.rb`); rebase it on the POSIX_IDENTIFIERS item, drop its
    CHANGELOG hunk, and tighten its `<= 1` negative checks. Supersedes #790.
- [x] **Partial accept duplicates the last word.** (p1) [bug] (added 2026-12-11) (done 2026-12-11 23:02) Seen with custom `forward-word` widgets and zsh-syntax-highlighting (#483, #158; PR #507 by the upstream maintainer).
    Clear POSTDISPLAY while the original widget runs and restore it if the cursor did not pass the buffer.
    Change #507's `unset POSTDISPLAY` to `POSTDISPLAY=` (as in #634) and add a spec with a custom widget calling
    `zle vi-forward-word` on the last word.
- [x] **Disabled branch returns the wrong status.** (p3) [bug] (added 2026-12-11) (done 2026-12-12 00:39) `_zsh_autosuggest_modify` returns `$?` (the `if` test) instead of `$retval` when suggestions are disabled.
    `src/widgets.zsh`, "Bail out if suggestions are disabled": a wrapped widget that fails (status 1) reports success
    while `autosuggest-disable` is on. Fix: `return $retval`; spec with a widget that returns 1.
- [x] **Plugin assumes it owns POSTDISPLAY.** (p3) [bug] (added 2026-12-11) (done 2026-12-12 05:04) Accept/partial-accept/modify treat any POSTDISPLAY as a suggestion (#661).
    Keep the last suggestion in a variable and act only while POSTDISPLAY equals it. This also hardens the stale
    suggestion fix.
- [x] **Leading whitespace suggests odd history.** (p3) [bug] (added 2026-12-11) (done 2026-12-12 04:59) A leading space matches entries that start with a space (#558, #480, #553).
    Options: no suggestion while the buffer is only whitespace, and an opt-in to match ignoring leading spaces
    (HIST_IGNORE_SPACE users).
- [x] **Holding Enter prints blank lines.** (p3) [bug] (added 2026-12-11) (done 2026-12-12 14:02) Reproduced in xterm on a private Xvfb (xdotool held Return and 40 at 30 ms; tmux never shows it): upstream 0.7.1 left blank lines in 3 of 6 runs, the fork in 0 of 8, no plugin 0. Upstream with ZSH_AUTOSUGGEST_MANUAL_REBIND 0 of 4, a 20 ms precmd without the plugin 0 of 4: the cause is upstream rebinding every widget at each prompt while Enters are queued; the fork's rebind-on-change (fingerprint) already fixes it. Probably the `zle -R` the clear wrapper issues after accept-line under key repeat (#821).
    Check whether skipping `zle -R` for accept-line fixes it.
    Not reproduced (2026-12-12): zsh 5.9 in tmux, 40 Enters in a burst and at 10 and 30 ms intervals print the
    same prompts with and without the plugin. Likely terminal-specific (the report is NixOS 25.05); check in a real terminal.

### Features (completed 2026-12-12)

- [x] **histdb-backed strategy.** (p2) [feature] (added 2026-12-11) (done 2026-12-12 05:05) Moved in from the shell config's histdb.zsh, names kept; ranking by directory, host, exit status, count and recency. Rank history by cwd, parent dir, decayed frequency, recency and exit status from zsh-histdb (ytret fork, `histdb_fish_like`).
    Fits this setup (histdb is in use). Caveats from the fork review: its SQL `LIKE` does not escape `%`/`_`, and it
    starts sqlite on every keystroke, so it needs async mode. Port with escaping, a fallback to `history`, and specs.
- [x] **Directory-aware history strategy.** (p2) [feature] (added 2026-12-11) (done 2026-12-12 07:16) With a recorder of its own (src/recorder.zsh): 0.7 ms a command, 0.14 ms a hit and 3 ms a miss at 10k records. Suggest commands last run in `$PWD` first (#697, #844, #812; adamatom fork).
    `$history` has no cwd: needs a recorder (zshaddhistory/precmd hook writing `pwd<TAB>status<TAB>cmd` under
    `$XDG_STATE_HOME`) or the histdb strategy above. Decide one source of context first.
    With zsh-histdb, `histdb_top_recent` and `histdb_recent_here` do this (2026-12-12); still open for plain history,
    which records no directory.
- [x] **Case-insensitive suggestions.** (p2) [feature] (added 2026-12-11) (done 2026-12-12 05:31) Opt-in `ZSH_AUTOSUGGEST_CASE_INSENSITIVE` (#239, #542, #596; Zarainia fork, PR #818).
    History strategies use `(#i)`; the completion strategy keeps the user's matcher-list. Accepting must take the
    suggestion's case for the typed part, since `_zsh_autosuggest_suggest` strips `${suggestion#$BUFFER}`. Do not
    take #818 as is: it breaks multi-line suggestions by changing the async framing.
- [x] **Cycle through alternative suggestions.** (p3) [feature] (added 2026-12-11) (done 2026-12-12 05:47) Over $history directly (500 most recent matches, deduplicated); no default key binding. `autosuggest-next`/`autosuggest-previous` widgets (#781, #675, #652; m-lima fork, closed PR #839).
    Offset into `${(k)history[(R)$pattern]}` with dedupe, reset on modify. #839 used `$(fc -ln)`, which lists only the
    last 16 events; m-lima's version loses whitespace in async mode.
- [x] **Skip failed commands.** (p3) [feature] (added 2026-12-11) (done 2026-12-12 07:16) Needs exit status per history entry (#855, #546).
    Comes for free with the histdb strategy or the directory recorder. `histdb_top_recent` already skips failed
    commands (2026-12-12); still open for plain history.
- [x] **Minimum buffer size.** (p3) [feature] (added 2026-12-11) (done 2026-12-12 05:28) `ZSH_AUTOSUGGEST_BUFFER_MIN_SIZE` (PR #741).
    Reimplement: #741 drops the empty-buffer guard, forks a subshell per key, and its negative specs pass vacuously.
- [x] **Suggest on an empty buffer.** (p3) [feature] (added 2026-12-11) (done 2026-12-12 05:45) Opt-in so a custom strategy can suggest at the prompt (#798).
    Needs a zle-line-init fetch and lifting the `$#BUFFER > 0` checks.
- [x] **Per-strategy highlight style.** (p3) [feature] (added 2026-12-11) (done 2026-12-12 05:38) An associative array keyed by strategy, not one variable per strategy. `ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE_<strategy>` (#600).
    `_zsh_autosuggest_fetch_suggestion` records the strategy that won.
- [x] **Command-specific strategies.** (p3) [feature] (added 2026-12-11) (done 2026-12-12 05:38) An associative array keyed by command name: names such as docker-compose aren't valid parameter names. `ZSH_AUTOSUGGEST_STRATEGY_<cmd>` chosen from the first word (#690).
- [x] **Only suggest paths that exist.** (p3) [feature] (added 2026-12-11) (done 2026-12-12 05:39) Opt-in `[[ -e ]]` check on the last word of a history suggestion (#426).

### Review 2026-12-12: correctness (completed 2026-12-12)

Found by a source review, live probing in private shells and a docs audit (four reviewers); each item reproduced
unless marked unverified.

- [x] **Per-strategy style lost after typing into a suggestion.** (p2) [bug] (added 2026-12-12) (done 2026-12-12 07:33) `ZSH_AUTOSUGGEST_HIGHLIGHT_STYLES`
    falls back to `ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE` after typing the next suggested character, after a partial accept
    and in modify's PENDING branch: `_zsh_autosuggest_hide` clears `_ZSH_AUTOSUGGEST_SHOWN_STRATEGY` and those paths
    re-show without restoring it (`src/widgets.zsh`). Let only suggest and hide touch it, or save and restore.
    Spec: one typed character and `M-f` keep the style.
- [x] **autosuggest-next skips the newest match when nothing is showing.** (p2) [bug] (added 2026-12-12) (done 2026-12-12 07:33) With no suggestion
    shown (cleared, strategies found nothing, or `^N` before the async response) the list has only history matches and
    the index starts at 0, so the first step shows the second match. Start at -1 when the list was not seeded.
- [x] **ZSH_AUTOSUGGEST_EXISTING_PATHS drops valid suggestions.** (p2) [bug] (added 2026-12-12) (done 2026-12-12 07:33) `_zsh_autosuggest_paths_exist`
    tests literally: `cd -`, `pushd +1`, `cd ~root`, `ls $HOME/x`, `ls sub/*.zsh`, `curl https://...`,
    `git checkout origin/main`, and `cd /tmp && ls` (checks `ls` because the first word is cd) all count as missing.
    Check only the last command segment; count a word that can't be checked (`$`, globs, `://`, `-`/`+N`, `~user`)
    as existing, or expand `~user`; consider CDPATH for cd. Update the README rule.
- [x] **EMPTY_BUFFER line-init errors under NO_UNSET.** (p2) [bug] (added 2026-12-12) (done 2026-12-12 07:33) `_zsh_autosuggest_line_init` runs with
    the user's options and reads `$ZSH_AUTOSUGGEST_BUFFER_MIN_SIZE` bare: every prompt prints `parameter not set` and
    nothing is suggested. Add `emulate -L zsh`; add NO_UNSET with EMPTY_BUFFER to the user-options spec.
- [x] **completion strategy aborts the fetch under NO_UNSET.** (p3) [bug] (added 2026-12-12) (done 2026-12-12 07:33) When it adds nothing it does
    `unset suggestion`; `_zsh_autosuggest_fetch_suggestion` then expands `$suggestion` with the user's options, so
    `(completion history)` never reaches history. Use `suggestion=`. (A reviewer also flagged
    `${(t)ZSH_AUTOSUGGEST_COMMAND_STRATEGIES}` under NO_UNSET; not reproduced on 5.9, guard it with `${+...}` anyway
    and check 5.8.)
- [x] **Pending async request survives early returns.** (p3) [bug] (added 2026-12-12) (done 2026-12-12 07:33) `_zsh_autosuggest_modify` returns
    without cancelling below `ZSH_AUTOSUGGEST_BUFFER_MIN_SIZE` and on the async kill path, so a response for the
    longer buffer still lands (`git` then backspace shows a suggestion for `gi` below the minimum); likewise
    `autosuggest-disable` doesn't cancel and `_zsh_autosuggest_suggest` doesn't check `_ZSH_AUTOSUGGEST_DISABLED`.
    Unverified (reasoned).
- [x] **vi accept does nothing on an empty buffer.** (p3) [bug] (added 2026-12-12) (done 2026-12-12 07:33) With `ZSH_AUTOSUGGEST_EMPTY_BUFFER`, `l`,
    `$` and `A` in vicmd on an empty line don't accept: `_zsh_autosuggest_accept` computes `max_cursor_pos` as -1.
- [x] **histdb error text can become the suggestion.** (p3) [bug] (added 2026-12-12) (done 2026-12-12 07:33) `_histdb_query` prints `error in <SQL>`
    on stdout when sqlite3 fails (lock timeout, schema); typing `e`/`er`... offers it. Reject that output, or call
    sqlite3 directly. Unverified (reasoned). Also: SQLite `lower()` folds only ASCII.
- [x] **autosuggest-capture-completion is wrapped.** (p3) [bug] (added 2026-12-12) (done 2026-12-12 07:33) Inherited: the widget's name doesn't start
    with `_`, so binding wraps it as a modify widget (`user:_zsh_autosuggest_bound_1_autosuggest-capture-completion`),
    which can start a fetch inside the completion pty in sync mode. Rename it `_zsh_autosuggest_capture_completion`.
- [x] **Cycling relabels a suggestion as history.** (p3) [bug] (added 2026-12-12) (done 2026-12-12 07:33) When `autosuggest-next` wraps back to the
    first entry, a suggestion that came from completion or histdb is shown with the history style. Keep each entry's
    strategy in the list.
- [x] **Unknown names in COMMAND_STRATEGIES are not warned about.** (p3) [improvement] (added 2026-12-12) (done 2026-12-12 07:33)
    `_zsh_autosuggest_warn_unknown_strategies` walks only `ZSH_AUTOSUGGEST_STRATEGY`; a typo for `git` silently gives
    no suggestion on every git line.
- [x] **Small cleanups from the review.** (p3) [cleanup] (added 2026-12-12) (done 2026-12-12 07:33) Clear `_ZSH_AUTOSUGGEST_FULL` in hide; drop the
    always-true `zmodload zsh/parameter || return` (completion.zsh); `src/strategies/histdb.zsh` header still says
    "case matters".
    Done but the first: hide must keep `_ZSH_AUTOSUGGEST_FULL` (and the shown strategy), because typing into a
    suggestion hides and shows it again; `_zsh_autosuggest_suggest` owns both now.
- [x] **No suggestion for a line restored by push-line.** (p3) [bug] (added 2026-12-12) (done 2026-12-12 10:09) line-init fetches for a line the prompt starts with (push-line, print -z) at a prompt (CONTEXT start); a clear widget that empties the line fetches with EMPTY_BUFFER. The Ctrl-C leftover stays: nothing redraws after send-break. After `M-q`, the pushed line comes
    back at the next prompt without a suggestion. Related cosmetic: Ctrl-C leaves the grey suggestion on the abandoned
    line; with EMPTY_BUFFER, `Down` back to an empty line shows none (a clear widget). Check upstream behavior first.
    A line-finish hook that clears POSTDISPLAY doesn't fix the Ctrl-C part (#851): nothing redraws after send-break.

### Upstream, zsh and compatibility (completed 2026-12-12)

From a scan of upstream issues and PRs not in the 2026-12-11 triage, 30-odd recently pushed forks, zsh NEWS and
neighbouring plugins.

- [x] **Test zsh 5.9.2 in CI.** (p2) [ci] (added 2026-12-12) (done 2026-12-12 08:01) 5.9.1 and 5.9.2 are out; `ZSH_VERSIONS` had 5.8.1
    and 5.9. Added 5.9.2: the full suite passes (272 examples).
- [x] **Test zsh master (5.10).** (p3) [ci] (added 2026-12-12) (done 2026-12-12 11:22) Non-blocking test-zsh-master CI job (built fresh, weekly cron too); image adds pcre2-dev. Master (5.9.999.3-test) found one break: process substitutions no longer lead their own process group, so cancelling a request missed the child; cancel now falls back to the pid. Suite passes on master; completion pty fetch 15 ms as on 5.9.2 (no querywait cost). Master changes what we touch: `read -d ''` NUL handling (the async response), region_highlight
    `layer=`/`faint` (a layer could keep highlighters from overriding the suggestion; `faint` as a default style,
    guarded), terminal queries at ZLE start waiting up to `.term.querywait` (check the completion pty doesn't pay
    it), and vi cursor shapes (`zle_cursorform`, see #823).
- [x] **Completion strategy runs the user's zle hooks in the pty.** (p3) [compat] (added 2026-12-12) (done 2026-12-12 09:57) Not reproduced on 5.9, sync or async: a paste in vi normal mode fires no zle-keymap-select beyond Escape's, and hooks in the pty writing to $TTY don't reach the terminal. No change. #823: with completion,
    pasting in vi normal mode changes the cursor to the insert shape. Remove `zle-line-init`/`zle-keymap-select`/
    `zle-line-finish` hooks in `_zsh_autosuggest_capture_setup`. Needs a repro.
- [x] **WARN_CREATE_GLOBAL warnings.** (p3) [compat] (added 2026-12-12) (done 2026-12-12 08:34) Arrays are assigned in typeset (config.zsh, precmd_functions); spec sources from a function under both options. rwe fork (3f3f2a4, d168f25) fixes warnings, also when
    sourced inside a function. Add WARN_CREATE_GLOBAL to `spec/options/user_options_spec.rb` to see whether the
    fork has them.
- [x] **Retest crash and widget-name reports.** (p3) [compat] (added 2026-12-12) (done 2026-12-12 11:05) None reproduce on 5.8.1, 5.9 or 5.9.2 (probe in private tmux): #745 six backspaces after sourcing leave the shell alive; #775 no widget error, manydots expands and Backspace undoes it; #809 CJK input keeps cursor columns right (macOS IME composition not testable here); f-sy-h #65 both plugins sourced twice, no nesting error. Found instead: on 5.8 an async suggestion becomes $LASTWIDGET (no nolast), which breaks manydots' Backspace undo; a zle -F -w handler does too, so it is documented in README, not fixed. #745 `free(): invalid pointer` after
    backspaces (likely zsh; retest 5.9.2/master); #775 zsh-manydots-magic "No such widget ...orig.backward-delete-char";
    fast-syntax-highlighting #65 "maximum nested function level" in highlight_reset (the rebind fingerprint may
    already prevent it); #809 CJK input with a suggestion shown.

### Performance (completed 2026-12-12)

- [x] **Take the samhvw8 perf branch.** (p2) [perf] (added 2026-12-12) (done 2026-12-12 08:02) Took d881bc1, ceb043e, e3f4477 adapted (miss key with the options and newest entry; recent scan with the filters; sysread parsing the strategy line); left 20b5a63. Measured upstream-fork patches: skip the history search
    when a shorter prefix already missed (d881bc10b0; 1.2 to 0.09 ms a key at 10k entries), check the 128 most recent
    entries before the full `(r)` scan (ceb043ee19; 2.97 to 0.16 ms at 50k), and read the async pipe with `sysread`
    (e3f447739e: `read` inside zle waits for the terminal to drain). Adapt to the strategy line in the async
    response and to case-insensitive/existing-paths; skip 20b5a6335e (inline history fetch, conflicts with the
    kill handling).

### Features (review 2026-12-12) (completed 2026-12-12)

- [x] **Unambiguous-only completion.** (p3) [feature] (added 2026-12-12) (done 2026-12-12 14:14) ZSH_AUTOSUGGEST_COMPLETION_UNAMBIGUOUS: the post-completion hook sets compstate[insert]=unambiguous when nmatches > 1, else inserts the single match. #512: an opt-in that uses `compstate[unambiguous]`
    instead of inserting the first match.
- [x] **Less specific suggestions.** (p3) [feature] (added 2026-12-12) (done 2026-12-12 14:01) ZSH_AUTOSUGGEST_COMMON_PREFIX (chosen over a next-word cut: the issue asks for the shared part): the history strategy suggests what the 10 (or N) newest distinct usable matches in the last 128 commands share beyond the typed text; typing or accepting that part fetches the newest in full. #705: suggest only to the end of the next word, or the
    common prefix of the matches.
- [x] **Suggest within a pipeline.** (p3) [feature] (added 2026-12-12) (done 2026-12-12 13:51) New `pipe` strategy: after a top-level |, the rest of the newest pipeline whose segment after a pipe starts with the typed text, up to ; && || or newline. 128-event scan then one (r) lookup; miss cache (a miss costs 14 ms at 50k, then 0.05 ms). HISTORY_IGNORE, CASE_INSENSITIVE (history's case), filters. #784: after `|`, match against earlier pipe segments.
- [x] **Command strategies see through prefixes.** (p3) [feature] (added 2026-12-12) (done 2026-12-12 11:53) _zsh_autosuggest_command_name walks the (z) words typed in full: an exact key wins, else past assignments, precommand modifiers, sudo/doas/env/nice/nohup/time with options, and aliases (5 levels). sudo -u USER hides the command (documented). `ZSH_AUTOSUGGEST_COMMAND_STRATEGIES` keys
    on the first word: `FOO=1 git`, `sudo git` and aliases (`g` for git) don't match. Skip assignments and
    precommand modifiers; resolve aliases.
- [x] **Skip entries whose command is gone.** (p3) [feature] (added 2026-12-12) (done 2026-12-12 12:03) ZSH_AUTOSUGGEST_EXISTING_COMMANDS in _zsh_autosuggest_usable: every command of a list/pipeline past assignments and wrappers; aliases, functions, builtins, reserved words, $path checked on disk (stale hash counts as gone), paths, AUTO_CD dirs, suffix aliases. 0.07 ms a line; 35 ms worst case for 200 gone candidates. taquangtrung fork ef5996c: drop history
    entries whose first word is no longer a command (`whence`); an opt-in beside `ZSH_AUTOSUGGEST_EXISTING_PATHS`.

### Tests, docs and CI (review 2026-12-12) (completed 2026-12-12)

- [x] **check-built misses drift on a fresh checkout.** (p2) [ci] (added 2026-12-12) (done 2026-12-12 07:33) Git writes the built file after `src/`,
    so `make` in the `check-built` recipe does nothing and the lint job passes a stale built file. Use `make -B`.
- [x] **Interop specs skip silently in CI.** (p3) [ci] (added 2026-12-12) (done 2026-12-12 08:34) When `make plugins` can't fetch a plugin (or
    zsh-autocomplete can't clone zsh-async at run time), the specs skip and CI stays green. Fail instead when
    `REQUIRE_PLUGINS=1`, set in CI.
- [x] **README gaps.** (p3) [docs] (added 2026-12-12) (done 2026-12-12 08:34) `ZSH_AUTOSUGGEST_ORIGINAL_WIDGET_PREFIX` is undocumented; the README says
    defaults live in `src/config.zsh`, but `ZSH_AUTOSUGGEST_USE_ASYNC` is set in `src/start.zsh`; the existing-paths
    fallback says "200 most recent", which for match_prev_cmd is `ZSH_AUTOSUGGEST_MATCH_PREV_MAX_CMDS`;
    `histdb_top_recent`'s 100-character limit isn't mentioned; a FAQ note on zsh-vi-mode `A` (fixed in zvm #434).
- [x] **Spec gaps.** (p3) [test] (added 2026-12-12) (done 2026-12-12 09:56) histdb with CASE_INSENSITIVE was already covered; completion's exemption from EXISTING_PATHS is left untested (it would need a completer naming a missing path). Cycling with HISTORY_IGNORE, CASE_INSENSITIVE and EXISTING_PATHS (the README
    claims all three), while disabled, and on a leading-space line; existing paths: a custom strategy gives way to the
    next, completion is exempt, `~`/`~/x`; empty buffer with BUFFER_MIN_SIZE and `(completion history)`;
    `autosuggest-fetch` ignoring the size limits; command strategies with two strategies and an unknown name;
    `ZSH_AUTOSUGGEST_COMPLETIONS_PTY_NAME`; histdb with CASE_INSENSITIVE.

### Review 2026-12-12, second pass (completed 2026-12-12)

- [x] **The history miss cache keeps misses the filters caused.** (p1) [bug] (added 2026-12-12) (done 2026-12-12 08:49) 0.17.2's cache stores a miss
    when EXISTING_PATHS or SKIP_FAILED rejected every match, though that depends on $PWD, the filesystem and exit
    statuses: a file created, a cd from a widget, or a command that later succeeds stays unsuggested until the next
    history entry. Cache only a miss of the pattern itself.
- [x] **Async responses and the recorder overwrite `$REPLY`.** (p1) [bug] (added 2026-12-12) (done 2026-12-12 08:49) `_zsh_autosuggest_async_read_all`
    (0.17.2) and the recorder's encode/mtime helpers set a global REPLY: after `read`, `$REPLY` is empty or holds the
    command line. Declare it local in the response handler and both hooks.
- [x] **A pending request keeps running beside the command.** (p2) [bug] (added 2026-12-12) (done 2026-12-12 08:49) accept-line doesn't cancel a
    request still running, so its child runs on beside the command and its answer is dropped at the next prompt.
    Cancel in `_zsh_autosuggest_line_finish`. (The reported fd leak into the command didn't reproduce: the command
    gets fds 0 to 3 only.)
- [x] **`set -x` floods the screen.** (p2) [bug] (added 2026-12-12) (done 2026-12-12 08:49) #817: every keystroke prints dozens of trace lines
    (`is-at-least`, the response handler, bind_widgets at precmd). `setopt localoptions noxtrace` in the entry
    points; compute the `is-at-least 5.9` check in the response handler once at load.
- [x] **A suggestion that arrives inside a nested key loop goes stale.** (p2) [bug] (added 2026-12-12) (done 2026-12-12 09:02) zle runs `zle -F`
    handlers during isearch, quoted-insert and execute-named-cmd; with a strategy slower than the keystrokes, the
    suggestion arriving there survives the widget and can be accepted onto another line (`ls /tmpit status`).
    Hide again after the original widget returns, or refuse to accept a suggestion that doesn't extend `$BUFFER`.
- [x] **SKIP_FAILED scans every record twice per keystroke.** (p2) [perf] (added 2026-12-12) (done 2026-12-12 09:07) `_failed` walks all records for a
    command never recorded (5 ms at 10k, 12 ms at 20k), and fetch checks the strategy's hit again. Keep a command to
    last-status associative array, built at load and updated at precmd; skip the re-check for strategies that filter.
- [x] **The recorder reloads the whole file after another shell writes.** (p2) [perf] (added 2026-12-12) (done 2026-12-12 09:07) 28 to 36 ms at 20k
    lines on every prompt while other shells are busy. Read only the appended bytes (sysseek, sysread) when the file
    grew; reload fully when it shrank. Also: a trim rewrites with `>|` (not atomic), and an append by another shell
    between the mtime check and our own append is never loaded; write the trim to a temp file and mv it.
- [x] **match_prev_cmd scans all of history per keystroke.** (p3) [perf] (added 2026-12-12) (done 2026-12-12 09:16) `${(k)history[(R)...]}` costs 11 to 17 ms
    at 50k entries (31 ms with EXISTING_PATHS). Walk event numbers down from HISTCMD and stop after the limit.
    `MATCH_PREV_MAX_CMDS=0` with a filter suggests nothing, without one the newest match: reject 0 or treat it as 1.
- [x] **EXISTING_PATHS misjudges ordinary words.** (p3) [bug] (added 2026-12-12) (done 2026-12-12 09:23) Input redirections (`sort < ./gone`) are not checked; copy destinations documented. Brace expansions (`ls real/{a,b}`) count as
    missing paths; a trailing redirection is taken as the last word (`ls ./gone 2>/dev/null` is kept, `cmd > ./out.log`
    dropped); git ranges and dots (`git log ..origin/main`, `echo ...`) count as paths. Copy/move destinations the
    command creates are inherent to the last-word rule: document.
- [x] **histdb strategies ignore HISTORY_IGNORE and can't fall back.** (p3) [bug] (added 2026-12-12) (done 2026-12-12 09:39) They return one row, so
    neither ZSH_AUTOSUGGEST_HISTORY_IGNORE nor the existing-paths/skip-failed filters have an older row to use. Fetch
    a few rows and filter in zsh, or document it.
- [x] **Spec harness: quotes, load output, leaks.** (p2) [test] (added 2026-12-12) (done 2026-12-12 09:30) `send_string` mangles `'` (`it's` arrives as
    `itss`; send through an argv, not sh); `clear_screen` before each example hides anything printed while the plugin
    loads (expect an empty screen first); a failure in setup leaks the tmux server (`ensure session.destroy`);
    `plugin_missing` raises at load time, so REQUIRE_PLUGINS stops the whole run (raise in `before(:all)`);
    histdb_spec still skips silently without sqlite3. Specs missing: RECORDER_SIZE trimming, a custom kill widget,
    the directory strategy with CASE_INSENSITIVE and HISTORY_IGNORE.
- [x] **CI hardening.** (p3) [ci] (added 2026-12-12) (done 2026-12-12 09:36) The ruby:3.3-alpine base stays floating: a pinned digest would need updating by hand for security fixes. `fail-fast: false` so one zsh failing doesn't hide the others;
    `timeout-minutes` and `permissions: contents: read`; `install_test_zsh.sh` curls api.github.com without `-f` (a
    rate limit reaches tar as "not in gzip format"; use `-fsSL` and codeload, with retries; no checksum, since `master` has none to check); the floating
    `ruby:3.3-alpine` base and unpinned apk packages drift under a cache key that doesn't change; running `make test`
    in the image leaves root-owned files in vendor/plugins on the host (run as the host uid); shellcheck and
    `ruby -c` in `just lint`.
- [x] **Docs and build nits.** (p3) [docs] (added 2026-12-12) (done 2026-12-12 09:38) README says HISTORY_IGNORE affects only history and match_prev_cmd
    (directory and autosuggest-next too), CASE_INSENSITIVE omits directory, zpty "since 4.0.1" is noise, the Oh My
    Zsh link is the old wiki; CHANGELOG lacks link references; `.rubocop.yml` is dead (no rubocop, removed cop
    names); blank LICENSE lines become `# ` with a trailing space in the header; a new `src/*.zsh` missing from the
    Makefile's list goes unnoticed; `clean` uses `rm` without `-f`.
- [x] **FAQ: accept and keep the cursor.** (p3) [docs] (added 2026-12-12) (done 2026-12-12 09:40) #728: a few lines of user config (save CURSOR, accept,
    restore), not a widget.

### Widgets and options (completed 2026-12-30)

Items from the 2026-12-29 review were each run in a private `zsh -f` (zsh 5.9; strategy items also on 5.8.1).

- [x] **A yank leaves the old suggestion on screen, and accepting it runs the wrong line.** (p1) [bug] (added 2026-12-29) (done 2026-12-29 23:44)
    `yank` and `yank-pop` are in the default `ZSH_AUTOSUGGEST_IGNORE_WIDGETS` (`src/config.zsh:109`), so
    `POSTDISPLAY` is not updated. Repro: history `echo hello world`; type `xyz`, `C-u`, type `ec` (shows
    `ho hello world`), `C-y`: the screen shows `ecxyz` + `ho hello world`, and `C-e Enter` runs `ecxyzho hello world`.
    Typing after the yank keeps the stale text through the modify shortcut. Fix idea: wrap both as modify widgets and
    set `zle -f yank` after the original, as the kill wrappers set `zle -f kill`, so `yank-pop` still follows a yank.
- [x] **ERR_RETURN / ERR_EXIT: toggle and Down fetch nothing, or exit the shell.** (p1) [bug] (added 2026-12-29) (done 2026-12-29 23:45)
    `_zsh_autosuggest_warn_unknown_strategies` ends in `(( ${#unknown} )) && zle -M ...` and so returns 1 when every
    strategy is known (checked: `rc=1`). `fetch`, `clear`, `enable` and `toggle` run under the user's options, so with
    `ERR_RETURN` the fetch stops there, and with `ERR_EXIT` the shell exits (seen: the tmux session ended on `C-t C-t`).
    Fix: `return 0` at its end, and `emulate -L zsh` in those widgets after the original widget runs. Spec both options.
- [x] **NO_UNSET with EMPTY_BUFFER: Down to an empty line prints an error.** (p2) [bug] (added 2026-12-29) (done 2026-12-29 23:45)
    `_zsh_autosuggest_clear` (`src/widgets.zsh:87`) reads `$ZSH_AUTOSUGGEST_BUFFER_MIN_SIZE` bare under the user's
    options: `_zsh_autosuggest_clear:13: ZSH_AUTOSUGGEST_BUFFER_MIN_SIZE: parameter not set`, and no suggestion.
    Same fix as the ERR_RETURN item (`emulate -L zsh`, or `${...-}`).
- [x] **EXISTING_COMMANDS drops valid lines.** (p2) [bug] (added 2026-12-29) (done 2026-12-29 23:45) `_zsh_autosuggest_commands_exist`
    (`src/fetch.zsh:122-152`) skips a wrapper's options but not their values, checks array-assignment elements as
    commands, and checks redirections. Dropped wrongly: `sudo -u root ls`, `doas -u root ls`, `nice -n 10 ls`,
    `env -u FOO ls`, `exec -a foo ls`, `arr=(foo bar)`, `path=(~/bin $path)`, `fpath+=(~/zfunc)`, `x=(a b) ls`,
    `exec 2>/dev/null`, `2>/dev/null ls`, `< in cat`, `f() { ls }`. Needs a table of wrapper options that take a
    value (sudo `-u -g -C -D -h -p -r -t -U`, nice `-n`, env `-u -C -S`, exec `-a`, doas `-u -C`), skipping of the
    `( ... )` after `name=` / `name+=`, and of redirection words with their targets.
- [x] **COMMAND_STRATEGIES lookup has the same gaps.** (p3) [bug] (added 2026-12-29) (done 2026-12-29 23:45) `_zsh_autosuggest_command_name`
    (`src/fetch.zsh:173-208`) returns no key for `sudo -u root git `, `nice -n 5 git `, `env -u FOO git `,
    `x=(a b) git `, and for quoted names `\git ` and `"git "` (the word is not `(Q)`-unquoted). Share the word walker
    with the EXISTING_COMMANDS fix. The README states that `sudo -u root` hides the command: update it with the fix.
- [x] **COMMON_PREFIX with EXISTING_PATHS or EXISTING_COMMANDS suggests nothing.** (p2) [bug] (added 2026-12-29) (done 2026-12-29 23:45)
    Fetch re-checks the shared part (`src/fetch.zsh:247`), which names a partial path or command that does not exist.
    Repro: files `d/file1.txt`, `d/file2.txt`, history `cat ./d/file1.txt` and `cat ./d/file2.txt`: `cat ` suggests
    `cat ./d/file`, and nothing once `EXISTING_PATHS=1`. Each full match already passed the check, so skip the re-check
    for a shared-part result (mark it in `_zsh_autosuggest_history_common`).
- [x] **COMMON_PREFIX: a partial accept of the whole shared part does not refetch.** (p3) [bug] (added 2026-12-29) (done 2026-12-30 03:11)
    `_zsh_autosuggest_partial_accept` lacks the refetch that 0.21.0 added to accept and to typing. Repro: history
    `: checkout -b 'branch-x'` and `: checkout -b 'fix-y'`, type `: c`, `M-f M-f`: no suggestion, though the README
    says the newest match follows once the shared part is accepted.
- [x] **EMPTY_BUFFER: Down on the empty newest line removes the suggestion.** (p3) [bug] (added 2026-12-29) (done 2026-12-30 03:11)
    `_zsh_autosuggest_clear` hides first and refetches only when the buffer was non-empty. Nothing changed, so keep it
    (refetch also when the original buffer was empty and still is).
- [x] **enable and toggle ignore BUFFER_MIN_SIZE / BUFFER_MAX_SIZE.** (p3) [bug] (added 2026-12-29) (done 2026-12-30 03:11)
    `_zsh_autosuggest_enable` (`src/widgets.zsh:56-62`) fetches without the size checks; README says only
    `autosuggest-fetch` ignores them. Repro: `MIN_SIZE=3`, type `e`, toggle twice: `e` + `cho hello world`.
    The COMMON_PREFIX refetch in accept (`src/widgets.zsh:334`) skips them too. Move the checks into one helper.
- [x] **accept-line-and-down-history leaves the suggestion drawn on the line it ran.** (p3) [bug] (added 2026-12-29) (done 2026-12-30 03:11)
    `C-o` on `echo h` + `ello world` leaves the grey text in the scrollback (the right command runs). It is wrapped as
    a modify widget; `accept-and-hold` is clean. Add it and `accept-and-infer-next-history` to the default
    `ZSH_AUTOSUGGEST_CLEAR_WIDGETS`, or hide and redraw in `line_finish` whenever a suggestion shows.
- [x] **Ctrl-D with IGNORE_EOF lists completions instead of warning (#139).** (p2) [bug] (added 2026-12-29) (done 2026-12-29 23:45)
    zsh prints "use 'exit' to exit" only when ^D runs a builtin widget; the plugin wraps `delete-char-or-list` (emacs)
    and `list-choices` (vi). Repro: `setopt ignore_eof`, ^D on an empty line: "do you wish to see all 7790
    possibilities". `ZSH_AUTOSUGGEST_IGNORE_WIDGETS+=(delete-char-or-list)` restores it. Add both to the default
    ignore list (neither changes the buffer with the cursor at the end), or special-case the empty buffer.
- [x] **WARN_NESTED_VAR prints warnings into the line while typing.** (p3) [compat] (added 2026-12-29) (done 2026-12-30 02:57)
    13 warnings per typing sequence in async mode, 2 in sync, e.g. `scalar parameter _ZSH_AUTOSUGGEST_ASYNC_FD set in
    enclosing scope in function _zsh_autosuggest_async_cancel`. Use `typeset -g` for the globals set in
    `src/async.zsh` and for `suggestion` / `suggestion_strategy` in `_zsh_autosuggest_fetch_suggestion`.

### Pipe strategy and async (completed 2026-12-30)

- [x] **pipe: the whole-history fallback finds the same newest entry again.** (p2) [bug] (added 2026-12-29) (done 2026-12-29 23:45)
    The loop pattern `*\|*typed*` also matches entries where the typed text is inside a segment. When the 128-entry
    window holds such an entry and none gives a tail, `history[(r)...]` returns that same entry, so older real
    matches are never reached (`src/strategies/pipe.zsh:84-104`). Repro: `ls | grep foo`, 200 other lines,
    `ls | sort | xargs grep bar`; `ps | gr` suggests nothing (checked). Fall back to a walk over the remaining events,
    as the history strategy does for filtered matches.
- [x] **pipe: a `;`, `&&` or `||` inside quotes cuts the tail.** (p2) [bug] (added 2026-12-29) (done 2026-12-29 23:45)
    `(z)` finds that a real separator exists, but the cut is made at the first occurrence in the text
    (`src/strategies/pipe.zsh:33-38`). Repro: `ls | grep 'a;b' && echo done`; `ps | gr` suggests `ps | grep 'a`
    (checked). Cut at the `(z)` word boundary: join the words up to the separator token, or find its offset.
- [x] **pipe: the typed segment starts after the last `|` in the text, not the last real pipe.** (p3) [bug] (added 2026-12-29) (done 2026-12-30 03:22)
    `ls | grep "x|y` with `cat f | yes please` in history suggests `ls | grep "x|yes please`
    (`src/strategies/pipe.zsh:56-58, 76`). Find the last pipe token with `(z)`, as `_zsh_autosuggest_pipe_tail` does.
- [x] **pipe: an empty segment, or one after `||`, gets a suggestion.** (p3) [bug] (added 2026-12-29) (done 2026-12-30 03:22)
    `ls | grep foo | ` suggests `ls | grep foo | grep foo | sort -u` (the first segment of the newest entry), and
    `x | y || ` suggests `x | y || b`. Require at least one typed character, and a real `|` as the last separator.
    `&` is not a separator either: `ls | grep x & echo bg` is suggested whole. Decided 2026-12-30: a bare pipe keeps
    suggesting the newest tail (documented now); a `||`, `;`, `&&` or `&` after the last pipe gives nothing.
- [x] **pipe: a miss over a large history takes seconds in async mode.** (p3) [perf] (added 2026-12-29) (done 2026-12-30 03:26)
    On 100k entries with 4 pipes each, `history[(r)*\|*zzz*]` takes 2.0 s (the history strategy's miss: 0.2 s). The
    miss cache lives in the shell, so async mode (the strategy runs in a child) pays it on every keystroke until the
    next one cancels it. Options: carry the miss back from the child (as the response does), or skip the
    full-history pass in async mode past a size. Related: match_prev_cmd with EXISTING_COMMANDS takes 0.9 to 1.5 s
    there, from `usable` on 200 entries.
- [x] **Cancelled requests leave grandchildren running when the kill falls back to the pid.** (p3) [compat] (added 2026-12-29) (done 2026-12-30 03:31)
    With `NO_MONITOR` on 5.9 (standing in for zsh master, where the group kill fails), a strategy running
    `command sleep 7.77` left 2 orphans after two cancels; with MONITOR, none. Affects sqlite3 under histdb, and
    completion's zpty. Options: start the child with `setsid`-like grouping where available, or have the child
    record and kill its own children on TERM (a `TRAPTERM` in the subshell).
- [x] **Time limit for the completion strategy's pty read (#700).** (p3) [perf] (added 2026-12-29) (done 2026-12-30 03:39)
    `zpty -r` in `src/strategies/completion.zsh:116` waits without a limit, so a slow completer (`_make` on a big
    Makefile) freezes the line in sync mode and keeps a child busy in async mode. Read with `zpty -rt` against an
    `EPOCHREALTIME` deadline (200 ms, an option), then delete the pty. Not reproduced here.

### Features (completed 2026-12-30)

- [x] **history_words strategy.** (p3) [feature] (added 2026-12-29) (done 2026-12-30 03:41) When no line matches, complete the current word
    from `$historywords`: a long path or host typed earlier in a different command. Upstream started it
    (`features/hist-words-suggestions`, 36dae44, 2019 stub); write it fresh as `src/strategies/history_words.zsh`,
    usable per command through `ZSH_AUTOSUGGEST_COMMAND_STRATEGIES`. Discuss the matching rule (word prefix only, or
    also inside words) first.
- [x] **README: atuin puts its own strategy first (#797).** (p3) [docs] (added 2026-12-29) (done 2026-12-30 03:39) atuin's zsh init prepends
    an `atuin` strategy when it sees this plugin; it nearly always answers, so later strategies never run. A short
    note on ordering it, and on `ZSH_AUTOSUGGEST_COMMAND_STRATEGIES` as a way to mix them.

### Tests, docs and CI (completed 2026-12-30)

- [x] **Specs overwrite the real ~/.zcompdump.** (p1) [test] (added 2026-12-29) (done 2026-12-29 23:45) `compinit` without `-d` or `-D` in
    `spec/strategies/completion_spec.rb:6, :64`, `spec/integrations/auto_cd_spec.rb:7` and `spec/integrations/ifs_spec.rb:3`
    writes `~/.zcompdump` from a `zsh -f` fpath (its mtime is 2026-12-11, when the fork work began). Give test shells a
    scratch `ZDOTDIR` / `HOME` in `spec/terminal_session.rb` (then no spec can do it again) and add `-D` to the calls.
    Note it in CLAUDE.md next to the history rule. Check whether `~/.zcompdump` needs regenerating on this machine.
- [x] **No spec reaches the paths past the 128 newest entries.** (p2) [test] (added 2026-12-29) (done 2026-12-29 23:45) `with_history`
    (`spec/spec_helper.rb:44-58`) runs a bare `fc -p`, so HISTSIZE stays 30 under `zsh -f`. Never exercised: the
    full-history and 200-candidate fallbacks in `history.zsh:94-110`, `match_prev_cmd.zsh:83-118`, `pipe.zsh:97-104`
    and COMMON_PREFIX's window. Add a size argument (`fc -p /dev/null N 0`) and specs for each; the pipe fallback item
    above would have been caught.
- [x] **Test zsh 5.9.3.** (p2) [ci] (added 2026-12-29) (done 2026-12-30 00:07) `zsh-5.9.3` is tagged upstream (2026-12-18). Add it to
    `ZSH_VERSIONS`, build its image, run the suite, and update CLAUDE.md's matrix line.
- [x] **Actions on Node 20 are deprecated.** (p2) [ci] (added 2026-12-29) (done 2026-12-29 23:54) Every job warns "Node.js 20 is deprecated".
    `actions/checkout@v4` and `actions/cache@v4` in `.github/workflows/integration.yml`: move to the current majors
    after reading their changelogs. Also: give the workflow a `name:`, run every job on one Ubuntu release.
- [x] **CI image cache expires between weekly runs.** (p3) [ci] (added 2026-12-29) (done 2026-12-29 23:54) All three image caches missed on
    the 12-30 run (7-day expiry, weekly cron). `vendor/plugins` is fetched uncached each run. Consider a cron every
    6 days or caching the plugin fetch.
- [x] **Fixed sleeps let "nothing changed" specs pass when the key was never handled.** (p3) [test] (added 2026-12-29) (done 2026-12-30 00:04)
    About 60 fixed sleeps precede a plain `expect`. Weakest: `calling_autosuggest_widgets_spec.rb:16-18`,
    `cycle_spec.rb:81-82`, `history_search_end_spec.rb:20-21`, `pipe_spec.rb:42-43, 50-53`, and
    `widget_lists_spec.rb:107-108` (`not_to eq` against a capture with escapes). Add a sentinel keystroke whose
    effect proves the earlier keys ran. The setup waits in `spec_helper.rb:24-28` and `terminal_session.rb:62-66`
    time out silently: make them fail.
- [x] **Specs for untested behavior.** (p3) [test] (added 2026-12-29) (done 2026-12-30 00:06) The version check refusing zsh < 5.8; the 5.8
    `$LASTWIDGET` note; the completion strategy without compinit; EXISTING_PATHS with `cd`/CDPATH; the suffix-alias
    case of EXISTING_COMMANDS; the recorder reloading after another shell trims the file; `autosuggest-execute`
    bound directly; histdb_recent_here where count beats recency.
- [x] **README names the saved original widget wrongly.** (p2) [docs] (added 2026-12-29) (done 2026-12-29 23:53) README.md:101 says
    `autosuggest-orig-forward-char`; the code (`src/bind.zsh:41,48`) makes `autosuggest-orig-1-forward-char`.
- [x] **CHANGELOG [0.8.0] compare link is a 404.** (p2) [docs] (added 2026-12-29) (done 2026-12-29 23:53) `compare/zsh-users:v0.7.1...v0.8.0`
    fails because GitHub does not treat the repo as a fork. Compare from the v0.7.1 commit instead:
    `compare/e52ee8ca55bcc56a17c828767a3f98f22a68d4eb...v0.8.0` (checked: 7 ahead).
- [x] **Docs corrections.** (p3) [docs] (added 2026-12-29) (done 2026-12-29 23:53)
    README.md:34 says defaults live in `src/config.zsh` except USE_ASYNC; RECORDER_SIZE, MATCH_PREV_MAX_CMDS and the
    COMMON_PREFIX count live in their own files. README.md:155 omits `directory` and `pipe` from the strategies that
    fall back past rejected matches. The EXISTING_COMMANDS cost ("well under 0.1 ms") measured 0.2 to 1.4 ms per line:
    remeasure and restate. README's Development section shows `docker run` as root and never mentions `just`,
    `REQUIRE_PLUGINS` or sqlite3. CLAUDE.md's lint line omits `check-src`, `ruby -c` and shellcheck. The ticked
    "CI hardening" item claims a checksum `install_test_zsh.sh` does not verify: add one or fix the wording.
    The 0.22.0 section lists #821, fixed in 0.12.0: reword it as a note.
- [x] **Source comments out of date.** (p3) [cleanup] (added 2026-12-29) (done 2026-12-29 23:53) `src/start.zsh:23-27` still says widgets are
    re-bound on every precmd (only when the fingerprint changes, since 0.12.0). `src/fetch.zsh:102-106` puts
    `_zsh_autosuggest_usable`'s comment above `_zsh_autosuggest_commands_exist`.
- [x] **Spec housekeeping.** (p3) [cleanup] (added 2026-12-29) (done 2026-12-30 00:01) Rename `review_fixes_spec.rb`,
    `review_second_pass_spec.rb` and `spec_gaps_spec.rb` by feature, splitting where they cover several. Load `pry`
    only on demand (Gemfile group). Consider a check that `VERSION` has a CHANGELOG section and link reference.

### Widgets and options (completed 2026-12-30)

- [x] **ERR_EXIT: a builtin widget that fails exits the shell; ERR_RETURN drops the suggestion.** (p2) [bug] (added 2026-12-30) (done 2026-12-30 04:36)
    The original widget runs under the user's options in the builtin shim (`src/bind.zsh:52`) and the bound wrappers
    (81-108). Repro: `setopt err_exit; bindkey '^X' history-search-backward`, type `zzzq`, ^X: the shell exits
    (without the plugin it beeps). With `err_return`, `vi-backward-char` at column 0 makes modify return early and the
    suggestion goes. Fix: `setopt localoptions no_err_exit no_err_return` in the shim and wrappers; specs for both.
- [x] **A `zle -A` copy of a wrapped widget, or of an `autosuggest-*` widget, does nothing.** (p2) [bug] (added 2026-12-30) (done 2026-12-30 04:38)
    `zle -A backward-kill-word my-bkw` after the first prompt: `widgets[my-bkw]` is the wrapper function, whose
    `autosuggest-orig-0-my-bkw` doesn't exist, so ^X deletes nothing; `zle -A autosuggest-accept my-accept` doesn't
    accept (`src/bind.zsh:38-41, 65-68`). Leave alone a widget whose function is a `_zsh_autosuggest_bound_*` or
    `_zsh_autosuggest_widget_*`: it already behaves as wrapped.
- [x] **EMPTY_BUFFER: Enter on an empty line fetches again.** (p2) [bug] (added 2026-12-30) (done 2026-12-30 04:46) The empty-line refetch in
    `_zsh_autosuggest_clear` (`src/widgets.zsh:103-108`) also runs after `accept-line`, so in sync mode the
    suggestion stays drawn on the finished line, and in async mode each Enter starts a request line_finish cancels.
    Skip it after the accept widgets, and see the next item.
- [x] **Custom accept widgets leave the suggestion in the scrollback.** (p3) [bug] (added 2026-12-30) (done 2026-12-30 05:29)
    `my-enter() { zle .accept-line }; zle -N my-enter; bindkey '^M' my-enter`: `echo h` + Enter shows
    `echo hello world` above the output of `h`; the modify wrapper puts it back. line_finish (`src/start.zsh:51-64`)
    hides only after IGNORE widgets: hide (and reset the highlight) whenever a suggestion shows.
- [x] **`autosuggest-clear` can't clear an empty-line suggestion.** (p3) [bug] (added 2026-12-30) (done 2026-12-30 05:27) With EMPTY_BUFFER,
    the refetch brings it straight back. Skip the refetch when clear runs without an original widget.
- [x] **COMMON_PREFIX: `autosuggest-execute` runs only the shared part.** (p3) [bug] (added 2026-12-30) (done 2026-12-30 05:32) History
    `: checkout -b 'branch-x'`, `: checkout -b 'fix-y'`, type `: c`, execute: runs `: checkout -b '` and leaves a
    `quote>` prompt. Mark a shared-part suggestion; execute then runs the newest full match, or only accepts. Document.
- [x] **`vi-repeat-find` (`;`) does not extend a partial accept.** (p3) [feature] (added 2026-12-30) (done 2026-12-30 05:36) After `fo`
    accepts up to `hello` in `echo hello world`, `;` should accept on to the next `o`. Add it to the default
    `ZSH_AUTOSUGGEST_PARTIAL_ACCEPT_WIDGETS`.
- [x] **Widget code cleanups.** (p3) [cleanup] (added 2026-12-30) (done 2026-12-30 05:20) Unused `local orig_buffer` in `_zsh_autosuggest_clear`
    (`src/widgets.zsh:92`); a comment line repeated in accept (321-322); `_zsh_autosuggest_line_init`
    (`src/start.zsh:76-82`) re-implements `_zsh_autosuggest_fetchable`.
- [x] **README: a plain `zle -N zle-line-init` replaces the plugin's hooks.** (p3) [docs] (added 2026-12-30) (done 2026-12-30 05:36) Defining
    `zle-line-init`/`zle-line-finish` directly after sourcing replaces add-zle-hook-widget's dispatcher, which turns
    off EMPTY_BUFFER at the prompt, the async cancel on accept and the run-help cleanup. Not verified; check, then a
    common question (use `add-zle-hook-widget`).

### Strategies (completed 2026-12-30)

- [x] **history_words ignores ZSH_AUTOSUGGEST_HISTORY_IGNORE, so ignored secrets come back as words.** (p1) [bug]
    (added 2026-12-30) History `mysql -pHUNTER2secret db`, `HISTORY_IGNORE='*HUNTER2*'`: history suggests nothing,
    `history_words` gives `echo -pHUNTER2secret`. Wrap its line pattern as `($pattern)~($ZSH_AUTOSUGGEST_HISTORY_IGNORE)`
    (as pipe does), add the option to its miss key, add a spec, and list the strategy in the README's note.
- [x] **The recorder saves commands zsh kept out of history.** (p1) [bug] (added 2026-12-30) (done 2026-12-30 04:19) preexec
    (`src/recorder.zsh:115`) skips only a leading space: a line a `zshaddhistory` hook refused, or matching zsh's
    `$HISTORY_IGNORE`, or under HIST_NO_STORE, is recorded, and `directory` suggests it (checked: `echo mysecret-token`).
    README and the code comment say only commands history keeps are recorded. Record from a
    `zshaddhistory_functions` hook that runs last and skips refused lines, or at least apply `$HISTORY_IGNORE` and
    HIST_NO_STORE and document the rest.
- [x] **A buffer starting with `=` prints `zz* not found` on every key.** (p2) [bug] (added 2026-12-30) (done 2026-12-30 04:20)
    `emulate -L zsh` leaves EQUALS on, so a pattern starting with `=` goes through `=cmd` expansion in
    `[[ $entry == $~pattern ]]` (`src/strategies/history.zsh:73`, the 128-entry loop from the samhvw8 port;
    also `match_prev_cmd.zsh:59`, `history_words.zsh:89`, `pipe.zsh:66`). The strategy aborts. `setopt NO_EQUALS`
    beside EXTENDED_GLOB in every strategy and helper; spec: `=l` suggests `=ls -l` and prints nothing.
- [x] **history_words: 0.5 s per key for a word history holds only inside quoted strings.** (p2) [perf]
    (added 2026-12-30) The line pattern matches (`git commit -m 'fix foobar'`) but no `(z)` word does, so no miss is
    cached and every key repeats the `(r)`, the full `(R)` and 200 splits (518 ms on 100k entries). Cache the miss
    when no candidate gave a word and no filter rejected one; walk `(r)` matches down instead of building `(R)`.
- [x] **EXISTING_COMMANDS drops more valid lines.** (p3) [bug] (added 2026-12-30) (done 2026-12-30 05:39) `(( i++ )) && ls`,
    `ls; (( x = 1 ))`, `() { ls }`, `=ls -l` and `%1` each fail `_zsh_autosuggest_commands_exist`
    (`src/fetch.zsh:178-212`): `(( ... ))`, `()` and `%job` are checked as commands. Treat words starting `((`, `()`,
    `=` or `%` as uncheckable.
- [x] **Sync mode overwrites the user's REPLY, MATCH and MBEGIN.** (p3) [bug] (added 2026-12-30) (done 2026-12-30 05:40) The directory
    strategy calls `_zsh_autosuggest_recorder_encode` (`typeset -g REPLY`) without a `local REPLY`; histdb's `(#m)`
    (`src/strategies/histdb.zsh:67`) leaves MATCH/MBEGIN/MEND global. Declare them local (fetch_suggestion can make
    REPLY local for every strategy).
- [x] **README: history_words in the option notes.** (p3) [docs] (added 2026-12-30) (done 2026-12-30 05:41) The CASE_INSENSITIVE list and the
    EXISTING_PATHS fallback list omit it; within a line it takes the first matching word, not the newest (reword, or
    take the last).

### Async and loading (completed 2026-12-30)

- [x] **The plugin kills the shell under ERR_EXIT when sourced, half-loads under ERR_RETURN, and fails to parse under
    IGNORE_CLOSE_BRACES, SH_GLOB or CSH_JUNKIE_QUOTES.** (p2) [compat] (added 2026-12-30) `add-zle-hook-widget`
    returns 1 inside (`src/start.zsh:105,107`): ERR_EXIT exits; ERR_RETURN leaves no line-init/finish hooks
    (EMPTY_BUFFER, push-line and the cancel on accept stop working). `{ ... }` without `;` before `}`
    (`src/async.zsh:15`, `src/recorder.zsh:70,99`) is a parse error under IGNORE_CLOSE_BRACES. Fix (checked in
    scratch): the built file re-sources itself through `() { builtin emulate -L zsh; builtin source FILE }` and
    returns, so the body loads under zsh's options and the user's are restored; add the `;`s.
- [x] **Output from a strategy breaks async mode.** (p3) [bug] (added 2026-12-30) (done 2026-12-30 05:42) The child's stdout is the response
    pipe (`src/async.zsh:60`): a strategy that prints loses its suggestion (the line framing shifts), and one that
    starts a background job (`sleep 3 &!`) blocks the response handler, and the line, until it ends. Run
    `_zsh_autosuggest_fetch_suggestion "$1" >/dev/null` in the child (checked); specs for both.
- [x] **The USR1 cancel leaves orphans without `ps`.** (p3) [compat] (added 2026-12-30) (done 2026-12-30 05:43) On zsh master or with
    NO_MONITOR, `_zsh_autosuggest_async_stop_children` (`src/async.zsh:93`) needs `ps`; minimal containers lack it
    (8 keys left 8 sleeps). Fall back to `/proc/[0-9]*/stat`, and document the dependency. macOS `ps -A -o pid= -o
    ppid=` not checked.
- [x] **The plugin file overwrites the user's `$0` under NO_FUNCTION_ARGZERO.** (p3) [bug] (added 2026-12-30) (done 2026-12-30 05:44)
    `zsh-autosuggestions.plugin.zsh:1` assigns `0=`; without FUNCTION_ARGZERO sourcing doesn't restore it. Source
    `${${(%):-%x}:A:h}/zsh-autosuggestions.zsh` instead; extend `spec/integrations/plugin_file_spec.rb`.

### Tests, docs and CI (completed 2026-12-30)

- [x] **Some "nothing changed" checks still don't sync.** (p3) [test] (added 2026-12-30) (done 2026-12-30 06:04) `spec/widgets/cycle_spec.rb`
    (143-145, 151-155), `enable_spec.rb:23-25`, `integrations/leading_space_spec.rb:20-22`,
    `bracketed_paste_magic_spec.rb:37-39`, `vi_mode_edge_spec.rb:55-57`, `options/empty_buffer_spec.rb:63-65`. In
    async mode `sync` proves the keys ran, not that the response came: a sentinel that waits until
    `$_ZSH_AUTOSUGGEST_ASYNC_FD` is empty would.
- [x] **`clear_screen` still times out silently.** (p3) [test] (added 2026-12-30) (done 2026-12-30 05:51) `spec/terminal_session.rb:87-97`
    returns after 2 s on a screen that never cleared. Raise, except where a suggestion for the empty line is expected.
- [x] **The cancel spec half tests what it claims.** (p3) [test] (added 2026-12-30) (done 2026-12-30 05:52) `spec/async_spec.rb:184-189`:
    after `b`, the wait for one sleeper passes on the first request's before `b` is handled (sync first, or check the
    pid changed); the default MONITOR path has no spec.
- [x] **history_words and pipe spec gaps.** (p3) [test] (added 2026-12-30) (done 2026-12-30 05:53) history_words: the fallback past the 128
    newest (`with_history(..., size:)`), the sync miss cache, SKIP_FAILED. `pipe_spec.rb:35` is named for `;` too but
    tests `||` and `&`.
- [x] **Completion timeout docs.** (p3) [docs] (added 2026-12-30) (done 2026-12-30 05:44) The paragraph sits under "Completion pseudo-terminal
    name" (rename to "Completion strategy limits"); a value that isn't a number (`1s`, `500ms`) silently means no
    limit (`src/strategies/completion.zsh:115`): document, or warn once.
- [x] **Stale and misplaced comments.** (p3) [cleanup] (added 2026-12-30) (done 2026-12-30 05:45) `src/config.zsh:113`: the pty-name comment
    sits above `ZSH_AUTOSUGGEST_COMPLETION_TIMEOUT`. `src/strategies/pipe.zsh:5-6`: a tail also ends at `&`, and starts
    at the last real pipe. `justfile`: multi-line and misplaced recipe comments, so `just --list` shows `lint` without
    one and others with only their second line. CI's `determine-versions` job has no `timeout-minutes`.
- [x] **check-changelog: fail when src changed since the last tag and [Unreleased] is empty.** (p3) [ci]
    (added 2026-12-30) Optional; the release check only covers `VERSION`'s section.
