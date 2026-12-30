
#--------------------------------------------------------------------#
# Loading Under zsh's Own Options                                    #
#--------------------------------------------------------------------#

# The user's options apply while this file is read: ERR_EXIT exits the
# shell when a command here returns nonzero, ERR_RETURN stops loading
# halfway, and IGNORE_CLOSE_BRACES, SH_GLOB or CSH_JUNKIE_QUOTES break its
# parsing. So read it again from a function that sets zsh's options, which
# are the user's again when it returns. This part has to parse and run
# under any options.
if [[ ${_ZSH_AUTOSUGGEST_LOADING-} != ${${(%):-%x}:A} ]]; then
	() {
		builtin emulate -L zsh
		typeset -g _ZSH_AUTOSUGGEST_LOADING=$1
		builtin source -- $1
		local -i loaded=$?
		builtin unset _ZSH_AUTOSUGGEST_LOADING
		return loaded
	} ${${(%):-%x}:A} || builtin return 1
	builtin return 0
fi

#--------------------------------------------------------------------#
# Version Check                                                      #
#--------------------------------------------------------------------#

autoload -Uz is-at-least

if ! is-at-least 5.8; then
	print -ru2 -- "zsh-autosuggestions: zsh 5.8 or later is required (found $ZSH_VERSION)"
	return 1
fi

#--------------------------------------------------------------------#
# Global Configuration Variables                                     #
#--------------------------------------------------------------------#

# Color to use when highlighting suggestion
# Uses format of `region_highlight`
# More info: http://zsh.sourceforge.net/Doc/Release/Zsh-Line-Editor.html#Zle-Widgets
(( ! ${+ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE} )) &&
typeset -g ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=8'

# Prefix to use when saving original versions of bound widgets
(( ! ${+ZSH_AUTOSUGGEST_ORIGINAL_WIDGET_PREFIX} )) &&
typeset -g ZSH_AUTOSUGGEST_ORIGINAL_WIDGET_PREFIX=autosuggest-orig-

# Where the command recorder keeps each command's directory and exit status
# (the directory strategy and ZSH_AUTOSUGGEST_SKIP_FAILED)
(( ! ${+ZSH_AUTOSUGGEST_RECORDER_FILE} )) &&
typeset -g ZSH_AUTOSUGGEST_RECORDER_FILE="${XDG_STATE_HOME:-$HOME/.local/state}/zsh-autosuggestions/commands"

# Strategies to use to fetch a suggestion
# Will try each strategy in order until a suggestion is returned
(( ! ${+ZSH_AUTOSUGGEST_STRATEGY} )) && {
	typeset -ga ZSH_AUTOSUGGEST_STRATEGY=(history)
}

# Widgets that clear the suggestion
(( ! ${+ZSH_AUTOSUGGEST_CLEAR_WIDGETS} )) && {
	typeset -ga ZSH_AUTOSUGGEST_CLEAR_WIDGETS=(
		history-search-forward
		history-search-backward
		history-beginning-search-forward
		history-beginning-search-backward
		history-beginning-search-forward-end
		history-beginning-search-backward-end
		history-substring-search-up
		history-substring-search-down
		up-line-or-beginning-search
		down-line-or-beginning-search
		up-line-or-history
		down-line-or-history
		accept-line
		accept-line-and-down-history
		accept-and-infer-next-history
		copy-earlier-word
	)
}

# Widgets that accept the entire suggestion
(( ! ${+ZSH_AUTOSUGGEST_ACCEPT_WIDGETS} )) && {
	typeset -ga ZSH_AUTOSUGGEST_ACCEPT_WIDGETS=(
		forward-char
		end-of-line
		vi-forward-char
		vi-end-of-line
		vi-add-eol
	)
}

# Widgets that accept the entire suggestion and execute it
(( ! ${+ZSH_AUTOSUGGEST_EXECUTE_WIDGETS} )) && {
	typeset -ga ZSH_AUTOSUGGEST_EXECUTE_WIDGETS=(
	)
}

# Widgets that accept the suggestion as far as the cursor moves
(( ! ${+ZSH_AUTOSUGGEST_PARTIAL_ACCEPT_WIDGETS} )) && {
	typeset -ga ZSH_AUTOSUGGEST_PARTIAL_ACCEPT_WIDGETS=(
		forward-word
		emacs-forward-word
		vi-forward-word
		vi-forward-word-end
		vi-forward-blank-word
		vi-forward-blank-word-end
		vi-find-next-char
		vi-find-next-char-skip
		vi-repeat-find
	)
}

# Widgets that kill text: their wrappers keep zle's kill flag, so that
# consecutive kills append to the cut buffer (globbing supported but must be
# escaped)
(( ! ${+ZSH_AUTOSUGGEST_ZLE_KILL_WIDGETS} )) && {
	typeset -ga ZSH_AUTOSUGGEST_ZLE_KILL_WIDGETS=(
		kill-\*
		backward-kill-\*
		vi-kill-\*
		copy-region-as-kill
	)
}

# Widgets that should be ignored (globbing supported but must be escaped)
(( ! ${+ZSH_AUTOSUGGEST_IGNORE_WIDGETS} )) && {
	typeset -ga ZSH_AUTOSUGGEST_IGNORE_WIDGETS=(
		orig-\*
		beep
		run-help
		set-local-history
		which-command
		zle-\*
	)
}

# Seconds the completion strategy waits for the completion system before it
# gives way to the next strategy (0, or anything not a number: no limit)
(( ! ${+ZSH_AUTOSUGGEST_COMPLETION_TIMEOUT} )) &&
typeset -g ZSH_AUTOSUGGEST_COMPLETION_TIMEOUT=0.5

# Pty name for capturing completions for completion suggestion strategy
(( ! ${+ZSH_AUTOSUGGEST_COMPLETIONS_PTY_NAME} )) &&
typeset -g ZSH_AUTOSUGGEST_COMPLETIONS_PTY_NAME=zsh_autosuggest_completion_pty
