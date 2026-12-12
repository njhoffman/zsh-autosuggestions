# TODO

Backlog for the njhoffman fork of zsh-autosuggestions. It holds findings from a read of `src/` and `spec/`,
a baseline test run (zsh 5.9, tmux 3.9), and a triage of the upstream open issues (170), the open and recently
closed pull requests (44 + 60) and 69 active forks. `#N` refers to zsh-users/zsh-autosuggestions.
To apply an upstream PR, take only `src/` and `spec/`:
`gh pr diff N -R zsh-users/zsh-autosuggestions | git apply -3 --exclude=zsh-autosuggestions.zsh`, then `make`.

Reviewed: 2026-12-11

Categories: bug feature refactor docs test chore perf compat

## 1. Fork setup and tooling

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

## 2. Suggestion correctness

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
- [~] **Holding Enter prints blank lines.** (p3) [bug] (added 2026-12-11) Probably the `zle -R` the clear wrapper issues after accept-line under key repeat (#821).
    Check whether skipping `zle -R` for accept-line fixes it.
    Not reproduced (2026-12-12): zsh 5.9 in tmux, 40 Enters in a burst and at 10 and 30 ms intervals print the
    same prompts with and without the plugin. Likely terminal-specific (the report is NixOS 25.05); check in a real terminal.

## 3. Async mode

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

## 4. Widget wrapping and binding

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

## 5. Strategies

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

## 6. Performance

- [x] **Re-binding every widget on every prompt.** (p2) [perf] (added 2026-12-11) (done 2026-12-11 23:43) 9.6 ms to 0.8 ms per prompt with 598 widgets. 20-200 ms per prompt; 70% of prompt time in one zprof (#544, #548, #470).
    `_zsh_autosuggest_start` re-evals about 200 wrappers each precmd, and re-sourcing .zshrc stacks
    `_zsh_autosuggest_bound_N_*` layers. Keep a fingerprint of `${(kv)widgets}` plus the action arrays and skip the
    rebind when unchanged; this keeps wrapping late-loaded plugins. Measure with zprof before and after.
- [x] **Async request forks and blocks per keystroke.** (p3) [perf] (added 2026-12-11) (done 2026-12-12 05:58) The parent waits on `read` for the child's pid before returning to zle.
    `src/async.zsh`: measure the cost of that wait. Debounce while typing fast (seletskiy fork) and a
    hard timeout for slow strategies (PythonNut fork) are ideas worth measuring.
    Measured (2026-12-12): fork plus the pid read cost 1.4 ms a keystroke under a full config (the read 0.4 ms of it);
    well under key repeat, so no debounce. Slow strategies already run in the child, off the line editor.

## 7. Features

- [x] **histdb-backed strategy.** (p2) [feature] (added 2026-12-11) (done 2026-12-12 05:05) Moved in from the shell config's histdb.zsh, names kept; ranking by directory, host, exit status, count and recency. Rank history by cwd, parent dir, decayed frequency, recency and exit status from zsh-histdb (ytret fork, `histdb_fish_like`).
    Fits this setup (histdb is in use). Caveats from the fork review: its SQL `LIKE` does not escape `%`/`_`, and it
    starts sqlite on every keystroke, so it needs async mode. Port with escaping, a fallback to `history`, and specs.
- [~] **Directory-aware history strategy.** (p2) [feature] (added 2026-12-11) Suggest commands last run in `$PWD` first (#697, #844, #812; adamatom fork).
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
- [~] **Skip failed commands.** (p3) [feature] (added 2026-12-11) Needs exit status per history entry (#855, #546).
    Comes for free with the histdb strategy or the directory recorder.
- [x] **Minimum buffer size.** (p3) [feature] (added 2026-12-11) (done 2026-12-12 05:28) `ZSH_AUTOSUGGEST_BUFFER_MIN_SIZE` (PR #741).
    Reimplement: #741 drops the empty-buffer guard, forks a subshell per key, and its negative specs pass vacuously.
- [x] **Suggest on an empty buffer.** (p3) [feature] (added 2026-12-11) (done 2026-12-12 05:45) Opt-in so a custom strategy can suggest at the prompt (#798).
    Needs a zle-line-init fetch and lifting the `$#BUFFER > 0` checks.
- [x] **Per-strategy highlight style.** (p3) [feature] (added 2026-12-11) (done 2026-12-12 05:38) An associative array keyed by strategy, not one variable per strategy. `ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE_<strategy>` (#600).
    `_zsh_autosuggest_fetch_suggestion` records the strategy that won.
- [x] **Command-specific strategies.** (p3) [feature] (added 2026-12-11) (done 2026-12-12 05:38) An associative array keyed by command name: names such as docker-compose aren't valid parameter names. `ZSH_AUTOSUGGEST_STRATEGY_<cmd>` chosen from the first word (#690).
- [x] **Only suggest paths that exist.** (p3) [feature] (added 2026-12-11) (done 2026-12-12 05:39) Opt-in `[[ -e ]]` check on the last word of a history suggestion (#426).

## 8. Tests and docs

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
