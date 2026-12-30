# Changelog

All notable changes to this fork of
[zsh-users/zsh-autosuggestions](https://github.com/zsh-users/zsh-autosuggestions) are
documented here. The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and the project uses [Semantic Versioning](https://semver.org/). Versions up to 0.7.1 are
upstream releases; numbers in parentheses refer to upstream issues and pull requests.

## [Unreleased]

## [0.24.0] - 2026-12-30

### Changed
- `vi-repeat-find` (`;`) is in the default `ZSH_AUTOSUGGEST_PARTIAL_ACCEPT_WIDGETS`: after `f` accepted up to a
  character, `;` accepts on to its next occurrence. If your config sets that list in full, add it.
- With `ZSH_AUTOSUGGEST_COMMON_PREFIX`, `autosuggest-execute` on the shared part of the recent matches only accepts
  it, then suggests the rest; running it ran half a command (an open quote).
- README: a plain `zle -N zle-line-init` replaces the plugin's hooks (use `add-zle-hook-widget`); how a cancel stops
  the commands a request started; history_words in the option notes; "Completion strategy limits" (a timeout that
  isn't a plain number means no limit).

### Fixed
- A user widget that accepts the line through `.accept-line` no longer leaves the suggestion in the scrollback.
- With `ZSH_AUTOSUGGEST_EMPTY_BUFFER`, `autosuggest-clear` clears the suggestion on an empty line.
- `ZSH_AUTOSUGGEST_EXISTING_COMMANDS` keeps lines with arithmetic (`(( i++ )) && ls`), an anonymous function, a
  `=cmd` word or a job (`%1`).
- In sync mode, fetching no longer changes your `REPLY`, `MATCH`, `MBEGIN` or `MEND`.
- In async mode, a strategy that prints no longer loses its suggestion, and one that starts a background job no
  longer holds up the line until the job ends.
- Without `ps` (minimal containers), cancelling a request on later zsh or with `NO_MONITOR` stops the commands it
  started, found in `/proc`.
- `zsh-autosuggestions.plugin.zsh` no longer overwrites the shell's `$0` under `NO_FUNCTION_ARGZERO`.

## [0.23.1] - 2026-12-30

### Changed
- The command recorder (the `directory` strategy, `ZSH_AUTOSUGGEST_SKIP_FAILED`) writes a command to its file when the
  next command runs, once zsh has shown it kept the line in history. The command that just ran is still suggested
  and its status known at once; the last command of a session is not written.

### Fixed
- The command recorder no longer saves a command zsh's history leaves out: one a `zshaddhistory` hook refused, one
  matching zsh's `HISTORY_IGNORE`, or one run under `HIST_NO_STORE`. The `directory` strategy suggested them.
- `history_words` takes no word from a line `ZSH_AUTOSUGGEST_HISTORY_IGNORE` hides.
- `history_words` no longer scans the whole history on every key for a word history holds only inside a quoted one,
  such as a commit message.
- Typing a line that starts with `=` (`=ls`) no longer prints `not found` errors into the line, and gets its suggestion.
- With `ERR_EXIT` set, a wrapped widget that fails (a history search with no match) no longer closes the shell; with
  `ERR_RETURN`, it no longer drops the suggestion.
- A copy of a wrapped widget made with `zle -A` after the first prompt, or of an `autosuggest-*` widget, works again.
- With `ZSH_AUTOSUGGEST_EMPTY_BUFFER`, Enter on an empty line no longer leaves the suggestion drawn on the finished
  line, nor starts a request in async mode.
- Sourcing the plugin with `ERR_EXIT` set no longer closes the shell, with `ERR_RETURN` it loads in full, and it
  parses under `IGNORE_CLOSE_BRACES`, `SH_GLOB` and `CSH_JUNKIE_QUOTES`: the file is read under zsh's own options.

## [0.23.0] - 2026-12-30

### Added
- `history_words` strategy: completes the word being typed from the newest history word that starts with it, in
  any command (after `cp a /srv/data/reports/2026/q4.csv`, `less /srv/d` suggests `less /srv/data/reports/2026/q4.csv`). Quoted
  words stay whole. List it after the whole-line strategies, or per command with
  `ZSH_AUTOSUGGEST_COMMAND_STRATEGIES`.
- `ZSH_AUTOSUGGEST_COMPLETION_TIMEOUT` (default `0.5` seconds; `0` for no limit): the `completion` strategy gives way
  to the next strategy when the completion system takes longer, so a slow completer no longer freezes the line in
  sync mode (#700).

### Changed
- `accept-line-and-down-history` and `accept-and-infer-next-history` are in the default
  `ZSH_AUTOSUGGEST_CLEAR_WIDGETS`. If your config sets that list in full, add them.
- Async mode keeps the misses the history and pipe strategies cache, as sync mode does: a prefix that found nothing
  is not searched for again on the next keystroke.
- README: atuin puts its own strategy first (#797); how to order it.

### Fixed
- Turning suggestions back on (`autosuggest-enable`, `autosuggest-toggle`) and the `ZSH_AUTOSUGGEST_COMMON_PREFIX`
  refetch after an accept ignored `ZSH_AUTOSUGGEST_BUFFER_MIN_SIZE` and `ZSH_AUTOSUGGEST_BUFFER_MAX_SIZE`.
- `ZSH_AUTOSUGGEST_EMPTY_BUFFER`: Down on the empty newest line removed the suggestion.
- `ZSH_AUTOSUGGEST_COMMON_PREFIX`: accepting the whole shared part word by word (forward-word) left no suggestion.
- `accept-line-and-down-history` (`^O`) left the suggestion drawn on the line it ran.
- `WARN_NESTED_VAR`: no more warnings from the fetch, the async helpers and the recorder.
- `pipe`: a `|` in quotes no longer counts as the last pipe; nothing is suggested once a `;`, `&&`, `||` or `&`
  follows the last pipe; a tail ends at `&` as at `;`. After a bare `|` it still suggests the newest tail (now in the
  README).
- Async: cancelling a request also stops the commands its strategy started when the request's child leads no process
  group (zsh after 5.9, or `NO_MONITOR`).

## [0.22.2] - 2026-12-30

### Changed
- Tested on zsh 5.9.3 as well.
- CI moved to actions/checkout v7 and actions/cache v6 (Node 24), runs twice a week so its caches stay warm, and
  caches the plugins the interop specs load.
- Specs are grouped by feature, prove with a sentinel key that the keys before a "nothing changed" check were
  handled, and cover behavior that had no spec (the version check, `$LASTWIDGET` on 5.8 and 5.9, the completion
  strategy without compinit, CDPATH, suffix aliases, a recorder file replaced by another shell,
  `autosuggest-execute` on a key, histdb ranking). `just lint` checks that `VERSION` has its CHANGELOG section.

### Fixed
- README: the saved original widget is `autosuggest-orig-1-forward-char` (the prefix, a count, the name); where the
  defaults not in `src/config.zsh` are given; `directory` and `pipe` also fall back past rejected matches;
  `ZSH_AUTOSUGGEST_EXISTING_COMMANDS` costs 0.1 to 0.5 ms a line; the Development section.
- The CHANGELOG's 0.8.0 compare link.

## [0.22.1] - 2026-12-29

### Fixed
- A yank (`yank`, `yank-pop`, `vi-put-*`, bracketed paste) no longer leaves the suggestion shown before it on
  screen, where accepting it ran a different line. These widgets are wrapped now: `yank` and `yank-pop` left the
  default `ZSH_AUTOSUGGEST_IGNORE_WIDGETS` (if your config sets that list in full, drop them from it), and the
  wrappers keep zle's yank flag, so `yank-pop` still cycles the kill ring, in async mode too.
- With `ERR_RETURN`, toggling suggestions back on and Down back to an empty line fetched nothing, and with
  `ERR_EXIT` they closed the shell; with `NO_UNSET`, Down to an empty line printed an error.
- Ctrl-D on an empty line with `IGNORE_EOF` warns "use 'exit' to exit" again instead of listing completions (#139).
- `ZSH_AUTOSUGGEST_EXISTING_COMMANDS` no longer drops lines with a wrapper option that takes a value
  (`sudo -u root ls`, `nice -n 10 ls`), an array assignment (`path=(~/bin $path)`), a leading redirection
  (`2>/dev/null ls`) or a function definition.
- `ZSH_AUTOSUGGEST_COMMAND_STRATEGIES` finds the command past those too, and through a quoted name (`\git`).
- `ZSH_AUTOSUGGEST_COMMON_PREFIX` together with `ZSH_AUTOSUGGEST_EXISTING_PATHS` or
  `ZSH_AUTOSUGGEST_EXISTING_COMMANDS` suggests the shared part again, not nothing.
- The `pipe` strategy keeps a `;`, `&&` or `||` inside quotes in its suggestion, and finds a match older than the
  128 newest entries when a newer one gives no suggestion.
- The specs no longer write `~/.zcompdump`: test shells keep it in a directory of their own.

## [0.22.0] - 2026-12-12

### Added
- `ZSH_AUTOSUGGEST_COMPLETION_UNAMBIGUOUS` (#512): with several completions, the `completion` strategy suggests only
  what they share, not the first of them.

### Fixed
- Holding Enter printing blank lines between prompts (#821) was already fixed in 0.12.0, which re-binds widgets only
  when they change: the re-bind at every prompt caused it, as a test in xterm confirmed. Noted here for searches.

## [0.21.0] - 2026-12-12

### Added
- `ZSH_AUTOSUGGEST_COMMON_PREFIX` (#705): the `history` strategy suggests only what the recent matches share beyond the
  typed text (`git checkout -b '`), then the newest match in full once that part is typed or accepted.

## [0.20.0] - 2026-12-12

### Added
- The `pipe` strategy (#784): after a `|`, suggests the rest of a pipeline that followed the typed command in history
  (`ZSH_AUTOSUGGEST_STRATEGY=(history pipe)`).

## [0.19.0] - 2026-12-12

### Added
- `ZSH_AUTOSUGGEST_EXISTING_COMMANDS`: skip suggestions that run a command that no longer exists (each command of a
  list or pipeline, past assignments and wrappers), falling back to an older match.

## [0.18.0] - 2026-12-12

### Changed
- `ZSH_AUTOSUGGEST_COMMAND_STRATEGIES` finds the command past assignments, precommand modifiers, `sudo`/`doas`/`env`/
  `nice`/`nohup`/`time` with their options, and aliases, not only as the first word.

## [0.17.9] - 2026-12-12

### Fixed
- On zsh after 5.9 (master), where a process substitution stays in the shell's process group, a request cancelled
  by a newer one or by accepting the line is stopped; the group kill used to miss it.

### Changed
- CI also runs the specs against zsh master, built fresh, without failing the run; and weekly.
- README: on zsh 5.8 an asynchronous suggestion becomes `$LASTWIDGET`, so widgets that compare it (zsh-manydots-magic's
  Backspace) work there only in synchronous mode.

## [0.17.8] - 2026-12-12

### Fixed
- A line restored by `push-line`, or given with `print -z`, gets a suggestion at the next prompt.
- With `ZSH_AUTOSUGGEST_EMPTY_BUFFER`, `Down` back to the empty line suggests again.

### Changed
- Specs for behavior the README documents that none covered: cycling with `HISTORY_IGNORE`, `CASE_INSENSITIVE` and
  `EXISTING_PATHS`, while disabled and on a leading-space line; `EXISTING_PATHS` with a custom strategy and `~`
  paths; `EMPTY_BUFFER` with `BUFFER_MIN_SIZE` and `(completion history)`; `autosuggest-fetch` past the size limit;
  command strategies with two names and an unknown one; `ZSH_AUTOSUGGEST_COMPLETIONS_PTY_NAME`.

## [0.17.7] - 2026-12-12

### Added
- README FAQ: a widget that accepts a suggestion without moving the cursor (#728).

### Changed
- README: `ZSH_AUTOSUGGEST_HISTORY_IGNORE` and `ZSH_AUTOSUGGEST_CASE_INSENSITIVE` name every strategy they affect, and
  the Oh My Zsh link points to its current wiki. CHANGELOG.md has link references. The built file's header has no
  trailing spaces, and `just lint` fails when a file in `src/` is missing from the Makefile; its built-file check
  compares a fresh build with the working tree, so it no longer fails on a built file not yet committed.

### Fixed
- The `histdb_*` strategies skip commands matching `ZSH_AUTOSUGGEST_HISTORY_IGNORE`, and with
  `ZSH_AUTOSUGGEST_EXISTING_PATHS` or `ZSH_AUTOSUGGEST_SKIP_FAILED` fall back to the next of their 20 best rows instead
  of giving way to the next strategy.
- The `histdb_*` strategies read commands as hex, so control characters survive sqlite3 3.50 and later, which print
  them as `^X`.

## [0.17.6] - 2026-12-12

### Changed
- `match_prev_cmd` checks the newest 128 history events one by one before scanning the whole history: a recent
  match that followed the previous command takes 0.1 ms instead of 11 ms at 50k entries.
- `ZSH_AUTOSUGGEST_MATCH_PREV_MAX_CMDS=0` suggests the latest match (the latest usable one with
  `ZSH_AUTOSUGGEST_EXISTING_PATHS` or `ZSH_AUTOSUGGEST_SKIP_FAILED`, which used to suggest nothing).
- Specs: the harness sends text to tmux as an argv (single quotes arrive as typed), fails an example whose plugin load
  prints anything, always destroys its tmux server, and with `REQUIRE_PLUGINS` fails only the examples whose plugin
  or sqlite3 is missing. New specs for a custom kill widget, the recorder's trim and the directory strategy with
  `CASE_INSENSITIVE` and `HISTORY_IGNORE`.
- CI: one zsh failing no longer cancels the others, jobs time out after 10 and 30 minutes, the token is read-only,
  and the zsh source comes from codeload with `curl -f` (a rate limit no longer reaches tar). `just lint` also
  parses the Ruby specs and shellchecks `install_test_zsh.sh`; `just test-zsh` runs as your uid.

### Fixed
- `ZSH_AUTOSUGGEST_EXISTING_PATHS` checks the word before trailing redirections (`ls ./x 2>/dev/null`, and nothing for
  `cmd > out`), and keeps brace expansions (`mkdir -p a/{b,c}`) and git ranges (`git log ..origin/main`).

## [0.17.5] - 2026-12-12

### Changed
- `ZSH_AUTOSUGGEST_SKIP_FAILED` looks a command up in a map from command to last status instead of scanning every
  record: 0.03 ms instead of 3 to 12 ms per check at 10k to 20k records.
- The command recorder reads only the lines added since the last prompt, by this shell or another, instead of the
  whole file after another shell wrote to it (0.15 ms instead of 28 to 36 ms at 20k lines); a line another shell
  appends at the same moment is no longer missed. The trim writes a new file and moves it into place.

### Fixed
- A suggestion that arrived during isearch, `quoted-insert` or another widget reading keys could be accepted onto a
  different line (`ls /tmpit status`); it is now dropped when the widget returns.

## [0.17.4] - 2026-12-12

### Fixed
- With `ZSH_AUTOSUGGEST_EXISTING_PATHS` or `ZSH_AUTOSUGGEST_SKIP_FAILED` in sync mode, a command the filters
  rejected was not suggested again once its path existed or it succeeded, until the next history entry (0.17.2).
- `$REPLY` is no longer overwritten by an async suggestion (0.17.2) or by the command recorder's hooks.
- A suggestion request still running when a line is accepted is cancelled instead of running beside the command.
- With `set -x`, typing no longer prints dozens of trace lines per key (#817): the plugin's functions trace only
  their first line.
- `make deps` no longer deletes the interop plugins when git can't read them (no git in a container, another
  uid); a new fetch replaces a copy only when it succeeds.

## [0.17.3] - 2026-12-12

### Added
- README: the original-widget prefix, where `ZSH_AUTOSUGGEST_USE_ASYNC` is set, `histdb_top_recent`'s
  100-character limit, and a FAQ entry for zsh-vi-mode's `A`.

### Changed
- CI fails when an interop plugin couldn't be fetched, instead of skipping its specs (`REQUIRE_PLUGINS`).

### Fixed
- Sourcing the plugin inside a function (as some plugin managers do) no longer prints `WARN_CREATE_GLOBAL` or
  `WARN_NESTED_VAR` warnings.

## [0.17.2] - 2026-12-12

### Changed
- CI tests zsh 5.9.2 too.
- Faster `history` strategy: the 128 newest entries are checked before the whole history (a recent match: 11 ms to
  0.05 ms at 50k entries), and in sync mode a prefix that extends one with no match returns at once (9 ms to 0.1 ms).
- Async mode reads the pipe with `sysread`, which unlike `read` never waits for the terminal to drain.

## [0.17.1] - 2026-12-12

### Fixed
- `ZSH_AUTOSUGGEST_HIGHLIGHT_STYLES`: the style stays while typing into a suggestion and after a partial accept.
- `autosuggest-next` starts at the newest match (and `autosuggest-previous` at the oldest) when nothing is shown, and
  keeps the style of the strategy that gave the first suggestion.
- `ZSH_AUTOSUGGEST_EXISTING_PATHS` keeps suggestions it can't check (`cd -`, `~user`, `$VAR` paths, globs, URLs,
  branch names like `origin/main`), checks the last command of a list, and finds `cd` targets through `CDPATH`.
- With `NO_UNSET`: `ZSH_AUTOSUGGEST_EMPTY_BUFFER` no longer prints an error at each prompt, and `completion` no longer
  stops later strategies.
- A request still running is dropped below `ZSH_AUTOSUGGEST_BUFFER_MIN_SIZE`, above the max, after a kill and on
  `autosuggest-disable`, so its answer can't show.
- vi command mode accepts a suggestion on an empty line (`ZSH_AUTOSUGGEST_EMPTY_BUFFER`).
- The histdb strategies never offer zsh-histdb's `error in ...` text.
- The completion strategy's capture widget is no longer wrapped by the plugin.
- Unknown names in `ZSH_AUTOSUGGEST_COMMAND_STRATEGIES` are warned about.
- `just check-built` rebuilds unconditionally, so CI catches a stale built file on a fresh checkout.

## [0.17.0] - 2026-12-12

### Added
- The `directory` strategy: the most recent match run in the current directory, else below it (#697, #844, #812).
- A low-overhead command recorder (directory and exit status per command), used by the `directory` strategy and
  `ZSH_AUTOSUGGEST_SKIP_FAILED`; `ZSH_AUTOSUGGEST_RECORDER_FILE` and `ZSH_AUTOSUGGEST_RECORDER_SIZE`.
- `ZSH_AUTOSUGGEST_SKIP_FAILED`: skip suggestions whose last recorded run failed (#855, #546).

## [0.16.2] - 2026-12-12

### Fixed
- The `completion` strategy works under zsh-autocomplete: it completes with a widget of its own instead of
  the one compinit made, which zsh-autocomplete replaces (#751, #726).

## [0.16.1] - 2026-12-12

### Added
- Specs for zsh-syntax-highlighting and fast-syntax-highlighting, either load order, sync and async (#483, #158);
  `make deps` fetches both at pinned commits.

## [0.16.0] - 2026-12-12

### Added
- `ZSH_AUTOSUGGEST_HIGHLIGHT_STYLES`: a highlight style per strategy (#600).
- `ZSH_AUTOSUGGEST_COMMAND_STRATEGIES`: strategies for a command, used once its name is typed (#690).
- `ZSH_AUTOSUGGEST_EXISTING_PATHS`: skip suggestions whose last word is a missing path (#426).
- `ZSH_AUTOSUGGEST_EMPTY_BUFFER`: suggest at a new prompt and on an emptied line (#798).
- `autosuggest-next` and `autosuggest-previous` widgets: step through the history matches for the typed text (#781, #675, #652).

## [0.15.0] - 2026-12-12

### Added
- `ZSH_AUTOSUGGEST_BUFFER_MIN_SIZE`: no suggestion until the buffer is that long (PR #741).
- `ZSH_AUTOSUGGEST_MATCH_PREV_MAX_CMDS`: how many of the most recent matches `match_prev_cmd` looks at
  (default 200, `-1` for all) (PR #621).
- `ZSH_AUTOSUGGEST_CASE_INSENSITIVE`: history, match_prev_cmd and histdb strategies ignore case;
  accepting the whole suggestion gives the line as history has it.

## [0.14.0] - 2026-12-12

### Added
- Strategies `histdb_top_recent`, `histdb_recent_here` and `histdb_frequent_any` suggest from the
  zsh-histdb database by directory, host, exit status, frequency and recency. Typed `%` and `_` are
  literal and case matters. They need zsh-histdb loaded.

### Changed
- A command line that starts with whitespace gets no suggestion: a leading space keeps a command
  out of history (`HIST_IGNORE_SPACE`), and suggesting there matched odd history entries (#558, #480,
  #553).

### Fixed
- Text another plugin puts in `POSTDISPLAY` is no longer treated as a suggestion: it is not accepted,
  cleared, replaced or styled. The plugin tracks the suggestion it shows and acts only while
  `POSTDISPLAY` still holds it (#661).

## [0.13.2] - 2026-12-12

### Fixed
- `run-help` and `which-command` no longer show the suggestion after the line they run
  (`run-help gitatus`): the suggestion is removed when a widget in `ZSH_AUTOSUGGEST_IGNORE_WIDGETS`
  finishes the line (#854).

## [0.13.1] - 2026-12-12

### Fixed
- Changing `ZSH_AUTOSUGGEST_ORIGINAL_WIDGET_PREFIX` after the widgets were bound (a config a plugin
  manager sources after the plugin) no longer breaks every wrapped widget, typing and Enter
  included. Each widget keeps the original it saved, and originals saved under an earlier prefix
  are never wrapped themselves.

## [0.13.0] - 2026-12-12

### Added
- Sourcing the plugin while zle is active (deferred loaders such as zsh-defer or zinit turbo mode)
  binds the widgets at once, so the current command line gets suggestions; before, they started at
  the next prompt (#481).
- Specs for the default and a custom highlight style, `ZSH_AUTOSUGGEST_BUFFER_MAX_SIZE` over the limit,
  `ZSH_AUTOSUGGEST_ORIGINAL_WIDGET_PREFIX` and one fetch for input pushed with `zle -U`; the suite has
  no pending examples left.
- A spec that keeps `history-beginning-search-*-end` in the default clear widgets (#619).
- README: `ZSH_AUTOSUGGEST_COMPLETION_IGNORE` is one pattern (join cases with `(a|b)`),
  `ZSH_AUTOSUGGEST_COMPLETIONS_PTY_NAME`, and a Common questions section (suggestion color, other
  accept keys, accepting one character, widgets that call `autosuggest-*` widgets, slow paste,
  manual rebind, the installed version), with specs for its two recipes.
- Specs for vi-mode accepting right after Escape removed a completion's suffix (#830, #528), fixed
  by the queued-input change in 0.10.0, and for `vi-forward-word` on a path (#709).

### Fixed
- A wrapped widget that fails reports its failure while suggestions are disabled (`autosuggest-disable`);
  before, it always reported success.
- A widget whose name contains `$` (`x$y`) was counted under another name when wrapped.
  Non-ASCII names, spaces and brackets are covered by a spec on zsh 5.8.1 and 5.9 (#585, #653).
- A name in `ZSH_AUTOSUGGEST_STRATEGY` with no strategy function is skipped, with one warning below
  the command line; before, it printed "command not found" on every keystroke.

## [0.12.1] - 2026-12-12

### Added
- A `justfile`: `just build`, `just test`, `just test-zsh VERSION` (the specs on one zsh built in
  Docker), `just check-built` and `just lint`.
- CI runs `just lint`, which fails when the committed `zsh-autosuggestions.zsh` does not match
  `src/` (#444).

### Changed
- CI uses `actions/checkout@v4` and `actions/cache@v4`.

### Fixed
- The Docker test images build again: GCC 14 broke zsh's configure checks (5.8.1 and 5.9), so zsh
  is compiled with `-fpermissive`.

## [0.12.0] - 2026-12-11

### Changed
- Widgets are re-bound at a prompt only when a widget or one of the widget lists changed since the
  last time, instead of at every prompt: 9.6 ms down to 0.8 ms per prompt with 598 widgets defined
  (#544, #548, #470). Plugins that wrap widgets later are still wrapped at the next prompt.

### Fixed
- The completion strategy suggests for a command line that spans several lines (a prefix ending in
  `\` and a newline). The capture shell's pty turned the newline into CR LF, so the suggestion no
  longer matched the prefix; the buffer is now sent quoted, and `stty` is no longer run per capture.
- The plugin works with `KSH_ARRAYS`, `NOUNSET`, `FORCE_FLOAT` and `POSIX_IDENTIFIERS` set before or
  after loading it. With `KSH_ARRAYS` set at load time no `autosuggest-*` widget was defined, and set
  later it broke partial accept and strategy fallback (#838, #679, #650, #565, #756). The user's
  options still apply to wrapped widgets and custom strategies.
- Widgets whose names start with `_` (for example `_history-complete-older`) are wrapped when they
  are listed in one of the clear, accept, execute or partial-accept arrays; before, every `_`
  widget was skipped (#737, #531).

## [0.11.0] - 2026-12-11

### Fixed
- Consecutive kills append to one cut buffer entry in async mode too. zle ends a kill sequence when
  an async suggestion is delivered, so in async mode widgets in `ZSH_AUTOSUGGEST_ZLE_KILL_WIDGETS`
  no longer fetch one; the suggestion comes back with the next widget that is not a kill.
- The `match_prev_cmd` strategy matches a previous command that contains glob characters or
  quotes (`ls *.txt`, `print "a b"`); it was escaped and then compared literally, so it never
  matched. It no longer forks a subshell per fetch or leaves a global `key` behind.
- The completion strategy sends only a tab to its capture shell, without a newline that could run
  a widget bound to `^J` there (#814).
- With `ZSH_AUTOSUGGEST_STRATEGY=(completion history)`, the history strategy is tried when
  completion finds nothing; before, the unchanged buffer counted as a suggestion (upstream PR #841).
- Completion keeps working when `IFS` is not the default (for example `IFS=$'\n'`): the wrapped
  completion widgets were created by an `eval` that joined its words with `IFS` (#825, #732, #509).
- Regression spec for `replace-string` keeping the command line (#848), fixed in 0.10.0 by
  forwarding widget arguments (spec from upstream PR #867).
- `zsh-autosuggestions.plugin.zsh` loads with `NO_FUNCTION_ARGZERO` set, as some plugin managers
  do (upstream PR #759).
- Async suggestions are written with `builtin print -r`, so an `echo` alias or function defined
  after loading the plugin no longer corrupts or hides them (#843, #779, #803; upstream PR #853).
- The async code closes the request's file descriptor on every response path, including errors,
  and forgets the request once answered, so long sessions no longer run out of descriptors and a
  stale process id is never signalled (#815, #800; upstream PR #753 and its unmerged
  `fixes/romkatv-async-fixes` branch).

### Removed
- The internal `_zsh_autosuggest_escape_command` function (and `src/util.zsh`).

## [0.10.0] - 2026-12-11

### Added
- `ZSH_AUTOSUGGEST_ZLE_KILL_WIDGETS`: widgets whose wrappers keep zle's kill flag (see README,
  Widget Mapping).

### Fixed
- Keys typed in a burst no longer bring back a stale suggestion after an edit: typing `x`, Right and
  Enter together after `echo h` ran `echo hxello world` instead of `echo hx`. The suggestion is kept
  only while the buffer is still a prefix of it (#862; from upstream PRs #869 and #865).
- The suggestion color no longer stays on accepted text on zsh 5.9 with a numbered style such as
  `fg=1`: zsh 5.9 rewrites stored highlight entries, so the old one was never found again. On zsh
  5.9 the plugin now tags its entry with `memo=zsh-autosuggestions` and removes it by that tag
  (#698, #688, #820, #559, #789; idea from upstream PR #850).
- A custom partial-accept widget that calls a wrapped widget (for example `zle forward-word`) no
  longer inserts the accepted word twice (#483, #158; from upstream PR #507).
- Arguments given to a wrapped built-in widget reach it, so `zle insert-last-word -- -1 1` and
  select-word-style kills (`zle copy-region-as-kill -- WORD`) work again; empty arguments are kept
  too (#857, #748; from upstream PR #866).
- Consecutive kills (`^W ^W`, `M-d M-d`) append to one cut buffer entry again in sync mode, so a
  yank brings back everything killed. Wrappers of widgets in the new
  `ZSH_AUTOSUGGEST_ZLE_KILL_WIDGETS` keep zle's kill flag (#363, #526; from upstream PR #858).
  Async mode is not fixed yet.
- On zsh 5.9 an async suggestion no longer replaces `$LASTWIDGET`, so widgets that compare it with
  their own name still see the user's last widget (#696; from upstream PR #858).
- Suggestions work with `setopt POSIX_IDENTIFIERS` (#838, #679; upstream PR #870).

## [0.9.0] - 2026-12-11

### Changed
- **Breaking:** zsh 5.8 or later is required. On an older zsh, sourcing the plugin prints an error
  and returns 1 without loading anything. Async mode is now always on by default.
- The plugin URL, README and install instructions point at this fork
  (https://github.com/njhoffman/zsh-autosuggestions). Distribution packages and Homebrew still
  install upstream.
- The test toolchain runs on Ruby 3.3 with current rspec. `make test` installs the gems it needs
  into `vendor/bundle` first, so it works without a manual `bundle install`.

### Removed
- Workarounds for zsh older than 5.8: the forced fork after each async request, the zpty
  `zshexit` hack, the version checks around `stty` in the completion strategy, and the manual
  escaping of the history prefix (the `(b)` flag replaces it).
- The CI matrix tests zsh 5.8.1 and 5.9 only.
- The `pry-byebug` test dependency.

## [0.8.0] - 2026-12-11

First release of the fork. The plugin behaves exactly as upstream master (v0.7.1 plus
documentation changes).

### Added
- `TODO.md`: backlog of bugs, fixes and features, triaged from the upstream issues, open
  pull requests and other forks.
- `CLAUDE.md`: notes on the layout, build, tests and conventions.

### Changed
- The changelog follows Keep a Changelog; upstream entries are sorted into its sections.
- Test shells start with `HISTFILE=`, `SHELL_HISTORY=off`, `EDITOR=` and `VISUAL=`, so they
  never write to a real history file and always use the emacs keymap. Before this, an
  `EDITOR` containing `vi` put them in vi mode and failed four specs.
- INSTALL.md: FreeBSD instructions, Homebrew and NixOS links (from upstream master).

## [0.7.1] - 2024-11-15

### Added
- Add `history-beginning-search-*-end` widgets to clear widget list (#619)

### Changed
- Switch CI from Circle CI to GitHub Actions

### Fixed
- Clear POSTDISPLAY instead of unsetting (#634)
- Always reset async file descriptor after consuming it (#630)
- Always use builtin `exec` (#628)


## [0.7.0] - 2021-06-04

### Added
- Enable asynchronous mode by default (#498)

### Fixed
- No longer wrap user widgets starting with `autosuggest-` prefix (#496)
- Fix a bug wrapping widgets that modify the buffer (#541)


## [0.6.4] - 2020-01-06

### Added
- New configuration option to skip completion suggestions when buffer matches a pattern (#487)
- New configuration option to ignore history entries matching a pattern (#456)

### Fixed
- Fix `vi-forward-char` triggering a bell when using it to accept a suggestion (#488)


## [0.6.3] - 2019-06-24

### Fixed
- Fixed bug moving cursor to end of buffer after accepting suggestion (#453)


## [0.6.2] - 2019-06-22

### Fixed
- Fixed bug deleting the last character in the buffer in vi mode (#450)
- Degrade gracefully when user doesn't have `zsh/system` module installed (#447)


## [0.6.1] - 2019-06-18

### Fixed
- Fixed bug occurring when `_complete` had been aliased (#443)


## [0.6.0] - 2019-06-15

### Added
- Added `completion` suggestion strategy powered by completion system (#111)
- Allow setting `ZSH_AUTOSUGGEST_BUFFER_MAX_SIZE` to an empty string (#422)
- Allow users to unignore zle-\* widgets (e.g. zle-line-init) (#432)

### Fixed
- Don't fetch suggestions after copy-earlier-word (#439)


## [0.5.2] - 2019-04-11

### Added
- Allow disabling automatic widget re-binding for better performance (#418)

### Changed
- Refactor async mode to use process substitution instead of zpty (#417)

### Fixed
- Fix async suggestions when `SH_WORD_SPLIT` is set


## [0.5.1] - 2019-04-03

### Changed
- Speed up widget rebinding (#413)
- Clean up global variable creations (#403)
- Respect user's set options when running original widget (#402)


## [0.5.0] - 2018-11-24

### Added
- Support fallback strategies by supplying array to suggestion config var
- Support widgets starting with dashes (ex: `-a-widget`) (#337)

### Changed
- Rename "default" suggestion strategy to "history" to name it based on what it actually does
- Reset opts in some functions affected by `GLOB_SUBST` (#334)
- Skip async tests in zsh versions less than 5.0.8 because of reliability issues

### Fixed
- Don't overwrite config with default values (#335)
- Fix handling of newline + carriage return in async pty (#333)


## [0.4.3] - 2018-05-21

### Changed
- Avoid bell when accepting suggestions with `autosuggest-accept` (#228)
- We are now running CI against new 5.5.1 version

### Fixed
- Don't fetch suggestions after [up,down]-line-or-beginning-search (#227, #241)
- Fix partial-accept in vi mode (#188)
- Fix suggestion disappearing on fast movement after switching to `vicmd` mode (#290)
- Fix issue rotating through kill ring with `yank-pop` (#301)
- Fix issue creating new pty for async mode when previous pty is not properly cleaned up (#249)


## [0.4.2] - 2017-12-06

### Changed
- Officially support back to zsh v4.3.11

### Fixed
- Fix bug in zsh versions older than 5.0.8 (#296)


## [0.4.1] - 2017-11-28

### Added
- Add `emacs-forward-word` to default list of partial accept widgets (#246)

### Changed
- Switch to [[ and (( conditionals instead of [ (#257)
- Avoid warnnestedvar warnings with `typeset -g` (#275)
- Replace tabs with spaces in yaml (#268)
- Clean up and fix escaping of special characters (#267)


## [0.4.0] - 2017-05-10

### Added
- Add continuous integration with Circle CI
- Add enable/disable/toggle widgets to disable/enable suggestions (#219)

### Changed
- High-level integration tests using RSpec and tmux
- Experimental support for asynchronous suggestions (#170)
- Optimize case where manually typing in suggestion
- Avoid wrapping any zle-\* widgets (#206)
- Handle history entries that begin with dashes
- Gracefully handle being sourced multiple times (#126)

### Fixed
- Fix problems with multi-line suggestions (#225)

### Removed
- Remove support for deprecated options from v0.0.x


## [0.3.3] - 2016-10-17

### Added
- Add config option for maximum buffer length to fetch suggestions for (#178)
- Add config option for list of widgets to ignore (#184)

### Changed
- Switch from $history array to fc builtin for better performance with large HISTFILEs (#164)

### Fixed
- Fix tilde handling when extended_glob is set (#168)
- Don't fetch a new suggestion unless a modification widget actually modifies the buffer (#183)


## [0.3.2] - 2016-05-28

### Added
- Add `vi-add-eol` to list of accept widgets (#143)

### Changed
- Test runner now supports running specific tests and choosing zsh binary
- Return code from original widget is now correctly passed through (#135)
- Escapes widget names within evals to fix problems with irregular widget names (#152)
- Plugin now clears suggestion while within a completion menu (#149)
- .plugin file no longer relies on symbolic link support, fixing issues on Windows (#156)


## [0.3.1] - 2016-03-14

### Changed
- Split out a separate test file for each widget.

### Fixed
- Fixes issue with `vi-next-char` not accepting suggestion (#137).
- Fixes global variable warning when WARN_CREATE_GLOBAL option enabled (#133).


## [0.3.0] - 2016-03-14

### Added
- Adds `autosuggest-execute` widget (PR #124).
- Adds concept of suggestion "strategies" for different ways of fetching suggestions.
- Adds "match_prev_cmd" strategy (PR #131).

### Changed
- Uses git submodules for testing dependencies.
- Lots of test cleanup.
- Various bug fixes for zsh 5.0.x and `sh_word_split` option.


## [0.2.17] - 2016-03-01

### Changed
- Start of changelog.

[Unreleased]: https://github.com/njhoffman/zsh-autosuggestions/compare/v0.24.0...HEAD
[0.24.0]: https://github.com/njhoffman/zsh-autosuggestions/compare/v0.23.1...v0.24.0
[0.23.1]: https://github.com/njhoffman/zsh-autosuggestions/compare/v0.23.0...v0.23.1
[0.23.0]: https://github.com/njhoffman/zsh-autosuggestions/compare/v0.22.2...v0.23.0
[0.22.2]: https://github.com/njhoffman/zsh-autosuggestions/compare/v0.22.1...v0.22.2
[0.22.1]: https://github.com/njhoffman/zsh-autosuggestions/compare/v0.22.0...v0.22.1
[0.22.0]: https://github.com/njhoffman/zsh-autosuggestions/compare/v0.21.0...v0.22.0
[0.21.0]: https://github.com/njhoffman/zsh-autosuggestions/compare/v0.20.0...v0.21.0
[0.20.0]: https://github.com/njhoffman/zsh-autosuggestions/compare/v0.19.0...v0.20.0
[0.19.0]: https://github.com/njhoffman/zsh-autosuggestions/compare/v0.18.0...v0.19.0
[0.18.0]: https://github.com/njhoffman/zsh-autosuggestions/compare/v0.17.9...v0.18.0
[0.17.9]: https://github.com/njhoffman/zsh-autosuggestions/compare/v0.17.8...v0.17.9
[0.17.8]: https://github.com/njhoffman/zsh-autosuggestions/compare/v0.17.7...v0.17.8
[0.17.7]: https://github.com/njhoffman/zsh-autosuggestions/compare/v0.17.6...v0.17.7
[0.17.6]: https://github.com/njhoffman/zsh-autosuggestions/compare/v0.17.5...v0.17.6
[0.17.5]: https://github.com/njhoffman/zsh-autosuggestions/compare/v0.17.4...v0.17.5
[0.17.4]: https://github.com/njhoffman/zsh-autosuggestions/compare/v0.17.3...v0.17.4
[0.17.3]: https://github.com/njhoffman/zsh-autosuggestions/compare/v0.17.2...v0.17.3
[0.17.2]: https://github.com/njhoffman/zsh-autosuggestions/compare/v0.17.1...v0.17.2
[0.17.1]: https://github.com/njhoffman/zsh-autosuggestions/compare/v0.17.0...v0.17.1
[0.17.0]: https://github.com/njhoffman/zsh-autosuggestions/compare/v0.16.2...v0.17.0
[0.16.2]: https://github.com/njhoffman/zsh-autosuggestions/compare/v0.16.1...v0.16.2
[0.16.1]: https://github.com/njhoffman/zsh-autosuggestions/compare/v0.16.0...v0.16.1
[0.16.0]: https://github.com/njhoffman/zsh-autosuggestions/compare/v0.15.0...v0.16.0
[0.15.0]: https://github.com/njhoffman/zsh-autosuggestions/compare/v0.14.0...v0.15.0
[0.14.0]: https://github.com/njhoffman/zsh-autosuggestions/compare/v0.13.2...v0.14.0
[0.13.2]: https://github.com/njhoffman/zsh-autosuggestions/compare/v0.13.1...v0.13.2
[0.13.1]: https://github.com/njhoffman/zsh-autosuggestions/compare/v0.13.0...v0.13.1
[0.13.0]: https://github.com/njhoffman/zsh-autosuggestions/compare/v0.12.1...v0.13.0
[0.12.1]: https://github.com/njhoffman/zsh-autosuggestions/compare/v0.12.0...v0.12.1
[0.12.0]: https://github.com/njhoffman/zsh-autosuggestions/compare/v0.11.0...v0.12.0
[0.11.0]: https://github.com/njhoffman/zsh-autosuggestions/compare/v0.10.0...v0.11.0
[0.10.0]: https://github.com/njhoffman/zsh-autosuggestions/compare/v0.9.0...v0.10.0
[0.9.0]: https://github.com/njhoffman/zsh-autosuggestions/compare/v0.8.0...v0.9.0
[0.8.0]: https://github.com/njhoffman/zsh-autosuggestions/compare/e52ee8ca55bcc56a17c828767a3f98f22a68d4eb...v0.8.0
[0.7.1]: https://github.com/zsh-users/zsh-autosuggestions/compare/v0.7.0...v0.7.1
[0.7.0]: https://github.com/zsh-users/zsh-autosuggestions/compare/v0.6.4...v0.7.0
[0.6.4]: https://github.com/zsh-users/zsh-autosuggestions/compare/v0.6.3...v0.6.4
[0.6.3]: https://github.com/zsh-users/zsh-autosuggestions/compare/v0.6.2...v0.6.3
[0.6.2]: https://github.com/zsh-users/zsh-autosuggestions/compare/v0.6.1...v0.6.2
[0.6.1]: https://github.com/zsh-users/zsh-autosuggestions/compare/v0.6.0...v0.6.1
[0.6.0]: https://github.com/zsh-users/zsh-autosuggestions/compare/v0.5.2...v0.6.0
[0.5.2]: https://github.com/zsh-users/zsh-autosuggestions/compare/v0.5.1...v0.5.2
[0.5.1]: https://github.com/zsh-users/zsh-autosuggestions/compare/v0.5.0...v0.5.1
[0.5.0]: https://github.com/zsh-users/zsh-autosuggestions/compare/v0.4.3...v0.5.0
[0.4.3]: https://github.com/zsh-users/zsh-autosuggestions/compare/v0.4.2...v0.4.3
[0.4.2]: https://github.com/zsh-users/zsh-autosuggestions/compare/v0.4.1...v0.4.2
[0.4.1]: https://github.com/zsh-users/zsh-autosuggestions/compare/v0.4.0...v0.4.1
[0.4.0]: https://github.com/zsh-users/zsh-autosuggestions/compare/v0.3.3...v0.4.0
[0.3.3]: https://github.com/zsh-users/zsh-autosuggestions/compare/v0.3.2...v0.3.3
[0.3.2]: https://github.com/zsh-users/zsh-autosuggestions/compare/v0.3.1...v0.3.2
[0.3.1]: https://github.com/zsh-users/zsh-autosuggestions/compare/v0.3.0...v0.3.1
[0.3.0]: https://github.com/zsh-users/zsh-autosuggestions/compare/v0.2.17...v0.3.0
[0.2.17]: https://github.com/zsh-users/zsh-autosuggestions/releases/tag/v0.2.17
