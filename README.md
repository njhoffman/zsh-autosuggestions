# zsh-autosuggestions

_[Fish](http://fishshell.com/)-like fast/unobtrusive autosuggestions for zsh._

It suggests commands as you type based on history and completions.

Requirements: Zsh v5.8 or later

This is [njhoffman's fork](https://github.com/njhoffman/zsh-autosuggestions) of
[zsh-users/zsh-autosuggestions](https://github.com/zsh-users/zsh-autosuggestions). It carries fixes and
features that are not in an upstream release; see [CHANGELOG.md](CHANGELOG.md) and [TODO.md](TODO.md).

<a href="https://asciinema.org/a/37390" target="_blank"><img src="https://asciinema.org/a/37390.png" width="400" /></a>


## Installation

See [INSTALL.md](INSTALL.md).


## Usage

As you type commands, you will see a completion offered after the cursor in a muted gray color. This color can be changed by setting the `ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE` variable. See [configuration](#configuration).

If you press the <kbd>→</kbd> key (`forward-char` widget) or <kbd>End</kbd> (`end-of-line` widget) with the cursor at the end of the buffer, it will accept the suggestion, replacing the contents of the command line buffer with the suggestion.

If you invoke the `forward-word` widget, it will partially accept the suggestion up to the point that the cursor moves to.

A command line that starts with a space gets no suggestion: the space marks a command to keep out of history (`setopt HIST_IGNORE_SPACE`), so suggesting from history there would defeat it.


## Configuration

You may want to override the default global config variables. Default values of these variables can be found [here](src/config.zsh), except `ZSH_AUTOSUGGEST_USE_ASYNC`, which [src/start.zsh](src/start.zsh) sets when the plugin is sourced (see [Asynchronous Mode](#asynchronous-mode)), and those of `ZSH_AUTOSUGGEST_RECORDER_SIZE`, `ZSH_AUTOSUGGEST_MATCH_PREV_MAX_CMDS` and `ZSH_AUTOSUGGEST_COMMON_PREFIX`'s count, which their own sections give.

**Note:** If you are using Oh My Zsh, you can put this configuration in a file in the `$ZSH_CUSTOM` directory. See their comments on [overriding internals](https://github.com/ohmyzsh/ohmyzsh/wiki/Customization#overriding-internals).


### Suggestion Highlight Style

Set `ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE` to configure the style that the suggestion is shown with. The default is `fg=8`, which will set the foreground color to color 8 from the [256-color palette](https://upload.wikimedia.org/wikipedia/commons/1/15/Xterm_256color_chart.svg). If your terminal only supports 8 colors, you will need to use a number between 0 and 7.

Background color can also be set, and the suggestion can be styled bold, underlined, or standout. For example, this would show suggestions with bold, underlined, pink text on a cyan background:

```sh
ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE="fg=#ff00ff,bg=cyan,bold,underline"
```

To show the suggestions of some strategies in their own style, set them in the associative array `ZSH_AUTOSUGGEST_HIGHLIGHT_STYLES`, keyed by strategy name; the others keep `ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE`:

```sh
typeset -gA ZSH_AUTOSUGGEST_HIGHLIGHT_STYLES=(completion 'fg=blue')
```

For more info, read the Character Highlighting section of the zsh manual: `man zshzle` or [online](http://zsh.sourceforge.net/Doc/Release/Zsh-Line-Editor.html#Character-Highlighting).

**Note:** Some iTerm2 users have reported [not being able to see the suggestions](https://github.com/zsh-users/zsh-autosuggestions/issues/416#issuecomment-486516333). If this affects you, the problem is likely caused by incorrect color settings. In order to correct this, go into iTerm2's setting, navigate to profile > colors and make sure that the colors for Basic Colors > Background and ANSI Colors > Bright Black are **different**.


### Suggestion Strategy

`ZSH_AUTOSUGGEST_STRATEGY` is an array that specifies how suggestions should be generated. The strategies in the array are tried successively until a suggestion is found. These built-in strategies are available:

- `history`: Chooses the most recent match from history.
- `completion`: Chooses a suggestion based on what tab-completion would suggest. (uses the `zsh/zpty` module, which comes with zsh)
- `match_prev_cmd`: Like `history`, but chooses the most recent match whose preceding history item matches the most recently executed command ([more info](src/strategies/match_prev_cmd.zsh)). Note that this strategy won't work as expected with ZSH options that don't preserve the history order such as `HIST_IGNORE_ALL_DUPS` or `HIST_EXPIRE_DUPS_FIRST`. It looks at the 200 most recent matches; set `ZSH_AUTOSUGGEST_MATCH_PREV_MAX_CMDS` to another number, to `-1` for all of them, or to `0` to always suggest the latest match.
- `directory`: Chooses the most recent match run in the current directory, else in a directory below it. It reads the command recorder (see [Recording directories and exit status](#recording-directories-and-exit-status)), so it knows only commands run since you started using it.
- `pipe`: After a `|`, matches what you typed after the last pipe against what followed a pipe in history, and suggests the rest of that pipeline (`cat log | gr` suggests `cat log | grep -v DEBUG | sort` from `journalctl | grep -v DEBUG | sort`), up to a `;`, `&&`, `||` or `&`. After a bare `|`, it suggests the newest pipeline tail in history. Pipes in quotes don't count, and nothing is suggested once a `;`, `&&`, `||` or `&` follows the last pipe. It gives nothing for a line without a pipe, so list it after `history`: `ZSH_AUTOSUGGEST_STRATEGY=(history pipe)`.
- `history_words`: Completes the word you are typing from the words of history, in any command: a word that starts with it, from the newest line that holds one (the first such word in that line) (a long path or host typed earlier in another command: after `scp f prod-db-01.example.com:/tmp`, `ssh prod` suggests the whole word, `ssh prod-db-01.example.com:/tmp`; after `cp a /srv/data/reports/2026/q4.csv`, `less /srv/d` suggests `less /srv/data/reports/2026/q4.csv`). Quoted words stay whole. Nothing is suggested after a blank. List it after the strategies that suggest whole lines, `ZSH_AUTOSUGGEST_STRATEGY=(history history_words)`, or for some commands only with `ZSH_AUTOSUGGEST_COMMAND_STRATEGIES`. A word no line holds as a word of its own (or only inside a quoted one, as in a commit message) costs a scan of the whole history once (about 0.1 to 0.3 s for 100,000 entries), then nothing while you type that word on.
- `histdb_top_recent`, `histdb_recent_here`, `histdb_frequent_any`: Suggest from the database of [zsh-histdb](https://github.com/larkery/zsh-histdb), which records each command's directory, host and exit status. They need zsh-histdb loaded and give no suggestion without it ([more info](src/strategies/histdb.zsh)):
  - `histdb_top_recent`: the latest successful command shorter than 100 characters, preferring one run in the current directory or below it, then one run on this host.
  - `histdb_recent_here`: the command run most often in the current directory or below it.
  - `histdb_frequent_any`: the command run most often in exactly the current directory, else most often in any one directory.

  Each keystroke starts `sqlite3`, so use them in asynchronous mode (the default).

For example, setting `ZSH_AUTOSUGGEST_STRATEGY=(history completion)` will first try to find a suggestion from your history, but, if it can't find a match, will find a suggestion from the completion engine.

To use other strategies for some commands, set them in the associative array `ZSH_AUTOSUGGEST_COMMAND_STRATEGIES`, keyed by command name, each value a space-separated list of strategies. They apply once the command name is typed in full, followed by a space:

```sh
typeset -gA ZSH_AUTOSUGGEST_COMMAND_STRATEGIES=(git 'history completion' cd completion)
```

The command is found past assignments (`FOO=1 git`), zsh's precommand modifiers (`command`, `noglob`, ...), redirections (`2>/dev/null git`), the wrappers `sudo`, `doas`, `env`, `nice`, `nohup` and `time` with their options (and the values of those that take one, as in `sudo -u root git`), and aliases (`alias g=git` makes `g ` use git's strategies). A quoted name (`\git`, `"git"`) counts as the name. A word that is a key itself wins, so keying `sudo` keeps its own strategies.


### Widget Mapping

This plugin works by triggering custom behavior when certain [zle widgets](http://zsh.sourceforge.net/Doc/Release/Zsh-Line-Editor.html#Zle-Widgets) are invoked. You can add and remove widgets from these arrays to change the behavior of this plugin:

- `ZSH_AUTOSUGGEST_CLEAR_WIDGETS`: Widgets in this array will clear the suggestion when invoked.
- `ZSH_AUTOSUGGEST_ACCEPT_WIDGETS`: Widgets in this array will accept the suggestion when invoked.
- `ZSH_AUTOSUGGEST_EXECUTE_WIDGETS`: Widgets in this array will execute the suggestion when invoked.
- `ZSH_AUTOSUGGEST_PARTIAL_ACCEPT_WIDGETS`: Widgets in this array will partially accept the suggestion when invoked.
- `ZSH_AUTOSUGGEST_IGNORE_WIDGETS`: Widgets in this array will not trigger any custom behavior.

Widgets that modify the buffer and are not found in any of these arrays will fetch a new suggestion after they are invoked. Widgets whose names start with `_` are left alone unless they are listed in one of the first four arrays.

**Note:** A widget shouldn't belong to more than one of the above arrays.

The original widget a wrapper calls is kept under the name `$ZSH_AUTOSUGGEST_ORIGINAL_WIDGET_PREFIX` followed by a number that counts the times it was wrapped, a dash and the widget's name (default prefix `autosuggest-orig-`, so `autosuggest-orig-1-forward-char`). Set the prefix before sourcing the plugin if those names clash with another plugin's.

`ZSH_AUTOSUGGEST_ZLE_KILL_WIDGETS` lists widgets that kill text (by default `kill-*`, `backward-kill-*`, `vi-kill-*` and `copy-region-as-kill`). Their wrappers keep zle's kill flag, so consecutive kills append to the same cut buffer entry. Add any custom kill widgets you bind. In async mode no suggestion is fetched after these widgets (a suggestion arriving between two kills would end the kill sequence); it comes back with the next widget that is not a kill.


### Ignoring case

Set `ZSH_AUTOSUGGEST_CASE_INSENSITIVE` (to any value, even empty) to match the typed text against history regardless of case, in the `history`, `match_prev_cmd`, `directory`, `pipe`, `history_words` and `histdb_*` strategies. The suggestion is shown after the text as you typed it; accepting the whole suggestion gives the line as it is in history, while a partial accept keeps your typing.

### Suggesting only what recent commands share

Set `ZSH_AUTOSUGGEST_COMMON_PREFIX` (to any value) to have the `history` strategy suggest only what the most recent matches have in common, when that goes beyond what you typed (#705). After `git checkout -b 'branch-x'`, `git checkout -b 'fix-y'` and `git checkout -b 'docs-z'`, typing `git c` suggests `git checkout -b '`; once you type or accept that part, the newest match is suggested in full. It compares the 10 most recent distinct matches among the last 128 commands, or as many as the option says when set to a number of at least 2. The shared part can end inside a word: after `git checkout` and `git cherry-pick`, `git c` suggests `git che`. `autosuggest-next`/`autosuggest-previous` still step through whole matches. `autosuggest-execute` on a shared part only accepts it (running it would run half a command), then suggests the rest.

### Disabling suggestion for small or large buffers

Set `ZSH_AUTOSUGGEST_BUFFER_MAX_SIZE` to an integer value to disable autosuggestion for large buffers. The default is unset, which means that autosuggestion will be tried for any buffer size. Recommended value is 20.
This can be useful when pasting large amount of text in the terminal, to avoid triggering autosuggestion for strings that are too long.

Set `ZSH_AUTOSUGGEST_BUFFER_MIN_SIZE` to an integer value to start suggesting only once the buffer is that long, for example `3` to skip the often unhelpful suggestions for one or two typed characters. The default is unset. The `autosuggest-fetch` widget ignores both limits.

### Asynchronous Mode

Suggestions are fetched asynchronously by default. To disable asynchronous suggestions and fetch them synchronously instead, `unset ZSH_AUTOSUGGEST_USE_ASYNC` after sourcing the plugin.

On zsh 5.8 a suggestion that arrives asynchronously becomes `$LASTWIDGET` (`autosuggest-suggest`); zsh 5.9 added the `nolast` flag that avoids it. Widgets that compare `$LASTWIDGET` with the widget before them, such as [zsh-manydots-magic](https://github.com/knu/zsh-manydots-magic)'s Backspace after `...`, work on 5.8 only in synchronous mode.

Typing on while a request runs cancels it, with the commands its strategy started (an `atuin search`, a slow completer). Up to zsh 5.9 with job control on, the request runs in a process group of its own, which is signalled as a whole. Otherwise (later zsh, or `NO_MONITOR`) the request finds the processes it started with `ps`, or in `/proc` where there is no `ps`; on a system with neither, they finish on their own.

### Disabling automatic widget re-binding

Widgets are re-bound at a prompt only when a widget or one of the widget lists has changed since the last time. Set `ZSH_AUTOSUGGEST_MANUAL_REBIND` (it can be set to anything) to disable automatic widget re-binding entirely. This saves the check at each prompt, but you'll need to handle re-binding yourself if any of the widget lists change or if you or another plugin wrap any of the autosuggest widgets. To re-bind widgets, run `_zsh_autosuggest_bind_widgets`.

### Suggesting on an empty buffer

Set `ZSH_AUTOSUGGEST_EMPTY_BUFFER` (to any value) to fetch a suggestion at a new prompt and when the line is emptied (also by `Down` past the newest entry), with an empty prefix: `history` then suggests the last command, and a custom strategy can suggest whatever fits the context. `completion` suggests nothing there, and `ZSH_AUTOSUGGEST_BUFFER_MIN_SIZE` still applies. In asynchronous mode a kill (`kill-whole-line` and the like) does not fetch until the next widget, as for any buffer.

With or without this option, a line the prompt starts with (from `push-line` or `print -z`) gets a suggestion within the size limits, as if typed.

### Suggesting only paths that exist

Set `ZSH_AUTOSUGGEST_EXISTING_PATHS` (to any value) to skip suggestions whose last word is a path that no longer exists, relative to the current directory (and through `CDPATH` for `cd`). Only the last command of a list or pipeline is checked (`cd /tmp && ls` checks `ls`). A word counts as a path when it starts with `/`, `~` or `.`, when it holds a `/` and its first part exists (so a branch name like `origin/main` doesn't), or when it is the argument of `cd` or `pushd`. Trailing redirections are skipped (`ls ./x 2>/dev/null` checks `./x`). Words that can't be checked are kept: parameters (`$HOME/x`), globs, brace expansions, URLs, git ranges such as `..origin/main`, `cd -` and `cd +1`, `~user`. A path the command itself creates (`cp a ./new`) counts as missing once it's gone. `history` and `match_prev_cmd` then fall back to an older match (among the 200 most recent, or `ZSH_AUTOSUGGEST_MATCH_PREV_MAX_CMDS` for `match_prev_cmd`), `directory` to an older match among its 200 most recent, `pipe` to an older entry (the 128 newest one by one, then 200 more), `history_words` to another word of the line or an older line's (the 128 newest, then 200 more), and the `histdb_*` strategies to the next of their 20 best rows; other strategies give way to the next one. `completion` is not checked.

### Suggesting only commands that exist

Set `ZSH_AUTOSUGGEST_EXISTING_COMMANDS` (to any value) to skip suggestions that run a command that no longer exists: each command of a list or pipeline is checked (`ls | zasgone` is skipped), past assignments, precommand modifiers and the wrappers `sudo`, `doas`, `env`, `nice`, `nohup` and `time`. A command exists when it is an alias, function, builtin or reserved word, an executable in `$PATH` (checked on disk, so a removed command zsh still has hashed counts as gone), a path to an executable, a directory with `AUTO_CD`, or a file with a suffix alias. Words with parameters, substitutions or globs are kept. Suggestions fall back as with `ZSH_AUTOSUGGEST_EXISTING_PATHS`, and `completion` is not checked. A line costs 0.1 to 0.5 ms (more commands and a longer `$PATH` cost more).

### Recording directories and exit status

zsh's history keeps neither the directory a command ran in nor its exit status. When the `directory` strategy is in `ZSH_AUTOSUGGEST_STRATEGY` (or `ZSH_AUTOSUGGEST_COMMAND_STRATEGIES`) or `ZSH_AUTOSUGGEST_SKIP_FAILED` is set, the plugin records them: one line per command (status, directory, command) appended to `ZSH_AUTOSUGGEST_RECORDER_FILE` (default `${XDG_STATE_HOME:-~/.local/state}/zsh-autosuggestions/commands`). Nothing is recorded while `HISTFILE` is empty, nor for a command history doesn't keep: one that starts with a space, matches zsh's `HISTORY_IGNORE`, or was refused by a `zshaddhistory` hook or `HIST_NO_STORE`. As zsh decides that after a command starts, each command is written to the file when the next one runs (until then the shell keeps it in memory, so it is suggested and its status known at once); the last command of a session that ends with Ctrl-D is not written. The file is read once per shell and again only when another shell has written to it; it is trimmed to the last `ZSH_AUTOSUGGEST_RECORDER_SIZE` commands (default 10000) once it grows past twice that. Recording costs about 1 ms per command; a lookup well under 1 ms (a few ms for a miss in a full file).

Set `ZSH_AUTOSUGGEST_SKIP_FAILED` (to any value) to skip suggestions whose last recorded run failed (non-zero exit status), in the `history`, `match_prev_cmd` and `directory` strategies, in `autosuggest-next`/`autosuggest-previous`, and for other strategies' suggestions. Commands never recorded are kept. The `histdb_top_recent` strategy skips failed commands on its own.

### Ignoring history suggestions that match a pattern

Set `ZSH_AUTOSUGGEST_HISTORY_IGNORE` to a [glob pattern](http://zsh.sourceforge.net/Doc/Release/Expansion.html#Glob-Operators) to prevent offering suggestions for history entries that match the pattern. For example, set it to `"cd *"` to never suggest any `cd` commands from history. Or set to `"?(#c50,)"` to never suggest anything 50 characters or longer.

**Note:** This affects the `history`, `match_prev_cmd`, `directory`, `pipe`, `history_words` (no word from an ignored line) and `histdb_*` strategies, and `autosuggest-next`/`autosuggest-previous`.

### Skipping completion suggestions for certain cases

Set `ZSH_AUTOSUGGEST_COMPLETION_IGNORE` to a [glob pattern](http://zsh.sourceforge.net/Doc/Release/Expansion.html#Glob-Operators) to prevent offering completion suggestions when the buffer matches that pattern. For example, set it to `"git *"` to disable completion suggestions for git subcommands.

It is a single pattern, not an array: to skip several cases, join them with `|` inside parentheses, for example `"(git *|pacman -S*)"`. The pattern is matched with your own shell options, so the extended glob operators (`#`, `^`, `~` and flags such as `(#i)`) only work if you have `setopt EXTENDED_GLOB`.

**Note:** This only affects the `completion` suggestion strategy.

### Suggesting only unambiguous completions

The `completion` strategy suggests the first completion. Set `ZSH_AUTOSUGGEST_COMPLETION_UNAMBIGUOUS` (to any value) to have it suggest, when there are several, only what they all share (#512): with `Desktop` and `Downloads`, `cd D` gets no suggestion and `cd De` gets `cd Desktop/`.

### Completion strategy limits

The `completion` strategy waits at most `ZSH_AUTOSUGGEST_COMPLETION_TIMEOUT` seconds (default `0.5`) for the completion system; past that it suggests nothing and the next strategy runs, so a slow completer (`_make` on a large Makefile, #700) can't freeze the line in sync mode. Most completions take well under 0.1 s; some (`docker`, `kill -`) take 0.2 to 0.3. Set it to `0` to wait without limit. The value is a plain number of seconds (`0.5`, `2`); anything else, such as `1s` or `500ms`, also means no limit.

The `completion` strategy runs the completion system in a `zpty` pseudo-terminal named `zsh_autosuggest_completion_pty`. Set `ZSH_AUTOSUGGEST_COMPLETIONS_PTY_NAME` to another name only if that name clashes with a `zpty` of your own.


### Key Bindings

This plugin provides a few widgets that you can use with `bindkey`:

1. `autosuggest-accept`: Accepts the current suggestion.
2. `autosuggest-execute`: Accepts and executes the current suggestion.
3. `autosuggest-clear`: Clears the current suggestion.
4. `autosuggest-fetch`: Fetches a suggestion (works even when suggestions are disabled).
5. `autosuggest-disable`: Disables suggestions.
6. `autosuggest-enable`: Re-enables suggestions.
7. `autosuggest-toggle`: Toggles between enabled/disabled suggestions.
8. `autosuggest-next`: Shows the next older history match for the typed text, each command once, wrapping around (respects `ZSH_AUTOSUGGEST_HISTORY_IGNORE`, `ZSH_AUTOSUGGEST_CASE_INSENSITIVE`, `ZSH_AUTOSUGGEST_EXISTING_PATHS`, `ZSH_AUTOSUGGEST_EXISTING_COMMANDS` and `ZSH_AUTOSUGGEST_SKIP_FAILED`). Typing starts over.
9. `autosuggest-previous`: Steps back through the same matches.

For example, this would bind <kbd>ctrl</kbd> + <kbd>space</kbd> to accept the current suggestion.

```sh
bindkey '^ ' autosuggest-accept
```


## Troubleshooting

If you have a problem, please search through the issues of [this fork](https://github.com/njhoffman/zsh-autosuggestions/issues?q=) and of [upstream](https://github.com/zsh-users/zsh-autosuggestions/issues?q=) to see if someone else has already reported it.

### Common questions

**I can't see the suggestions, or they are the wrong color.** The default style, `fg=8`, is color 8 of your terminal's palette ("bright black"). Many color schemes make it the same as, or close to, the background. Pick a color that shows on your background, for example `ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE="fg=244"` or `"fg=#808080"` (see [Suggestion Highlight Style](#suggestion-highlight-style)).

**How do I accept a suggestion with another key?** Bind one of the `autosuggest-*` widgets, for example `bindkey '^ ' autosuggest-accept` (see [Key Bindings](#key-bindings)), or add the widget your key runs to `ZSH_AUTOSUGGEST_ACCEPT_WIDGETS`.

**Does it work with zsh-syntax-highlighting or fast-syntax-highlighting?** Yes, sourced before or after this plugin, in either mode; the specs check both (pinned versions, fetched by `make deps`). Older reports of a duplicated word after partial accepts (#483) or stale colors after accepting (#158) are fixed.

**Does the `completion` strategy work with zsh-autocomplete?** Yes: it completes with a widget of its own, so zsh-autocomplete replacing `complete-word` doesn't stop it (#751, #726). The suggestion also hides while a `menu select` menu is open and comes back after the selection.

**With atuin, suggestions only come from atuin.** `eval "$(atuin init zsh)"` defines an `atuin` strategy and puts it first in `ZSH_AUTOSUGGEST_STRATEGY` (or makes it the only one, when the list isn't set yet). It nearly always has a match, so the strategies after it rarely run (#797). Set the list after atuin's init to order them yourself, for example `ZSH_AUTOSUGGEST_STRATEGY=(history atuin)`, or keep atuin for some commands only with `ZSH_AUTOSUGGEST_COMMAND_STRATEGIES`. The `atuin` strategy starts an `atuin search` process for every fetch; async mode (the default) keeps that off the line.

**With zsh-vi-mode, `A` puts typed text before the suggestion's last character.** That happens when this plugin binds its widgets before zsh-vi-mode starts and doesn't re-bind them (`ZSH_AUTOSUGGEST_MANUAL_REBIND`, or some plugin manager load orders). zsh-vi-mode 0.13.0 fixes it on its side (jeffreytse/zsh-vi-mode#434); with an older one, load this plugin after it or re-bind with `_zsh_autosuggest_bind_widgets` in `zvm_after_init`.

**How do I accept one character at a time?** Move `forward-char` from the accept widgets to the partial-accept widgets:

```sh
ZSH_AUTOSUGGEST_ACCEPT_WIDGETS=(${ZSH_AUTOSUGGEST_ACCEPT_WIDGETS:#forward-char})
ZSH_AUTOSUGGEST_PARTIAL_ACCEPT_WIDGETS+=(forward-char)
```

**How do I accept a suggestion without moving the cursor?** (#728) A widget of your own can save the cursor, accept from the end of the line, and put the cursor back. List it in `ZSH_AUTOSUGGEST_IGNORE_WIDGETS` before creating it, so it isn't wrapped:

```sh
ZSH_AUTOSUGGEST_IGNORE_WIDGETS+=(accept-keep-cursor)
accept-keep-cursor() {
	local -i cursor=$CURSOR
	CURSOR=$#BUFFER
	zle autosuggest-accept
	CURSOR=$cursor
}
zle -N accept-keep-cursor
bindkey '^T' accept-keep-cursor
```

**My own widget calls `autosuggest-clear` (or another `autosuggest-*` widget), and nothing happens.** Your widget is wrapped too; when it leaves the buffer unchanged, its wrapper puts back the suggestion it had before. Add your widget to `ZSH_AUTOSUGGEST_IGNORE_WIDGETS` before you create it with `zle -N`, so it is never wrapped and the `autosuggest-*` widget it calls takes effect (a widget that is already wrapped stays wrapped until you create it again).

**My `zle-line-init` (or `zle-line-finish`) turns off parts of the plugin.** The plugin hooks into both with `add-zle-hook-widget`. Defining one directly, `zle -N zle-line-init my-init` (or `zle-line-init() { ... }; zle -N zle-line-init`), after the plugin is loaded replaces that dispatcher: the suggestion on an empty line at a new prompt (`ZSH_AUTOSUGGEST_EMPTY_BUFFER`), the suggestion for a line `push-line` brings back, and the cleanup when a line is accepted stop working. Add your function as a hook instead:

```sh
autoload -Uz add-zle-hook-widget
add-zle-hook-widget line-init my-init
```

**Pasting long text is slow.** Each pasted character can fetch a suggestion, notably with `bracketed-paste-magic` and `url-quote-magic`. Set `ZSH_AUTOSUGGEST_BUFFER_MAX_SIZE` (for example to `20`) so long buffers fetch nothing.

**Do I need `ZSH_AUTOSUGGEST_MANUAL_REBIND` for speed?** Rarely. Widgets are re-bound only when a widget or a widget list changed, so the check at each prompt takes about a millisecond.

**Which version do I have?** The third line of the plugin file holds it: `sed -n 3p /path/to/zsh-autosuggestions.zsh`. A git clone also has `git -C /path/to/zsh-autosuggestions describe --tags`.

### Reporting an Issue

Before reporting an issue, please try temporarily disabling sections of your configuration and other plugins that may be conflicting with this plugin to isolate the problem.

When reporting an issue, please include:

- The smallest, simplest `.zshrc` configuration that will reproduce the problem. See [this comment](https://github.com/zsh-users/zsh-autosuggestions/issues/102#issuecomment-180944764) for a good example of what this means.
- The version of zsh you're using (`zsh --version`)
- Which operating system you're running


## Uninstallation

1. Remove the code referencing this plugin from `~/.zshrc`.

2. Remove the git repository from your hard drive

    ```sh
    rm -rf ~/.zsh/zsh-autosuggestions # Or wherever you installed
    ```


## Development

### Build Process

Edit the source files in `src/`. Run `make` to build `zsh-autosuggestions.zsh` from those source files.


### Pull Requests

Pull requests are welcome! If you send a pull request, please:

- Request to merge into the `main` branch.
- Match the existing coding conventions.
- Include helpful comments to keep the barrier-to-entry low for people new to the project.
- Write tests that cover your code as much as possible.


### Testing

Tests are written in ruby using the [`rspec`](http://rspec.info/) framework. They use [`tmux`](https://tmux.github.io/) to drive a pseudoterminal, sending simulated keystrokes and making assertions on the terminal content.

Test files live in `spec/`. To run the tests, run `make test` (Ruby 3.3, tmux and sqlite3 are required; the first run installs the gems into `vendor/bundle` and fetches the plugins the interop specs load into `vendor/plugins`, so it needs the network). With [just](https://github.com/casey/just) installed, `just` lists the tasks: `just test`, `just lint`, `just test-zsh VERSION`. Interop specs whose plugin is missing are skipped; set `REQUIRE_PLUGINS=1` (as CI does) to fail them instead. To run a specific test, run `TESTS=spec/some_spec.rb make test`. You can also specify a `zsh` binary to use by setting the `TEST_ZSH_BIN` environment variable (ex: `TEST_ZSH_BIN=/bin/zsh make test`).

It's possible to run the tests for any supported version of zsh in a Docker image by building an image from the provided Dockerfile. To build the docker image for a specific version of zsh (where `<version>` below is substituted with the contents of a line from the [`ZSH_VERSIONS`](ZSH_VERSIONS) file), run:

```sh
docker build --build-arg TEST_ZSH_VERSION=<version> -t zsh-autosuggestions-test .
```

After building the image, run the tests via:

```sh
docker run -it --user "$(id -u):$(id -g)" -e HOME=/tmp -v $PWD:/zsh-autosuggestions zsh-autosuggestions-test make test
```

Running as your own user keeps the files it writes in `vendor/` yours. `just test-zsh VERSION` builds the image and runs the tests this way.


## License

This project is licensed under [MIT license](http://opensource.org/licenses/MIT).
For the full text of the license, see the [LICENSE](LICENSE) file.
