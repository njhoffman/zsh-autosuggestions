
#--------------------------------------------------------------------#
# Completion Suggestion Strategy                                     #
#--------------------------------------------------------------------#
# Fetches a suggestion from the completion engine
#

_zsh_autosuggest_capture_postcompletion() {
	# Insert the first completion into the buffer; with
	# ZSH_AUTOSUGGEST_COMPLETION_UNAMBIGUOUS and several, only what they share
	if (( ${+ZSH_AUTOSUGGEST_COMPLETION_UNAMBIGUOUS} && compstate[nmatches] > 1 )); then
		compstate[insert]=unambiguous
	else
		compstate[insert]=1
	fi

	# Don't list completions
	unset 'compstate[list]'
}

_zsh_autosuggest_capture_completion_widget() {
	# Add a post-completion hook to be called after all completions have been
	# gathered. The hook can modify compstate to affect what is done with the
	# gathered completions.
	local -a +h comppostfuncs
	comppostfuncs=(_zsh_autosuggest_capture_postcompletion)

	# Only capture completions at the end of the buffer
	CURSOR=${#BUFFER}

	# Complete with a widget of our own (see _zsh_autosuggest_capture_setup):
	# not wrapped by this plugin, so it doesn't recursively fetch suggestions
	zle _zsh_autosuggest_complete_word

	# The completion has been added, print the buffer as the suggestion.
	# Quoted with (q+), it holds no raw newline or other control character
	# the pty could translate on output (onlcr turns \n into \r\n).
	builtin print -rn -- $'\0'"${(q+)BUFFER}"$'\0'
}

# Named with a leading underscore so binding never wraps it (a wrapped one
# could start a fetch inside the completion pty)
zle -N _zsh_autosuggest_capture_completion _zsh_autosuggest_capture_completion_widget

_zsh_autosuggest_capture_setup() {
	# Try to avoid any suggestions that wouldn't match the prefix
	zstyle ':completion:*' matcher-list ''
	zstyle ':completion:*' path-completion false
	zstyle ':completion:*' max-errors 0 not-numeric

	# Our own completion widget. The one compinit makes
	# (completion:.complete-word:_main_complete) is gone when a plugin such as
	# zsh-autocomplete redefines complete-word, and that one may list or menu.
	zle -C _zsh_autosuggest_complete_word .complete-word _main_complete

	bindkey '^I' _zsh_autosuggest_capture_completion
}

_zsh_autosuggest_capture_completion_sync() {
	_zsh_autosuggest_capture_setup

	zle _zsh_autosuggest_capture_completion
}

_zsh_autosuggest_capture_completion_async() {
	_zsh_autosuggest_capture_setup

	# Make vared completion work as if for a normal command line
	# https://stackoverflow.com/a/7057118/154703
	autoload +X _complete
	functions[_original_complete]=$functions[_complete]
	function _complete() {
		unset 'compstate[vared]'
		_original_complete "$@"
	}

	# Open zle with buffer set so we can capture completions for it
	vared 1
}

_zsh_autosuggest_strategy_completion() {
	# Reset options to defaults and enable LOCAL_OPTIONS
	emulate -L zsh +o xtrace

	# Enable extended glob for completion ignore pattern
	setopt EXTENDED_GLOB NO_EQUALS

	typeset -g suggestion
	local line REPLY

	# Nothing to complete on an empty line (ZSH_AUTOSUGGEST_EMPTY_BUFFER)
	[[ -n "$1" ]] || return

	# Exit if we don't have completions
	whence compdef >/dev/null || return

	# Exit if we don't have zpty
	zmodload zsh/zpty 2>/dev/null || return

	# Exit if our search string matches the ignore pattern
	[[ -n "$ZSH_AUTOSUGGEST_COMPLETION_IGNORE" ]] && [[ "$1" == $~ZSH_AUTOSUGGEST_COMPLETION_IGNORE ]] && return

	# Zle will be inactive if we are in async mode
	if zle; then
		zpty $ZSH_AUTOSUGGEST_COMPLETIONS_PTY_NAME _zsh_autosuggest_capture_completion_sync
	else
		zpty $ZSH_AUTOSUGGEST_COMPLETIONS_PTY_NAME _zsh_autosuggest_capture_completion_async "\$1"
		# -n: send only the tab; a trailing newline would run whatever the
		# user bound to ^J in the pty's shell (#814)
		zpty -wn $ZSH_AUTOSUGGEST_COMPLETIONS_PTY_NAME $'\t'
	fi

	{
		# The completion result is surrounded by null bytes, so read the
		# content between the first two null bytes: within
		# ZSH_AUTOSUGGEST_COMPLETION_TIMEOUT seconds, polling (zpty -r alone
		# has no time limit), or for as long as it takes
		local timeout=$ZSH_AUTOSUGGEST_COMPLETION_TIMEOUT
		if [[ $timeout == ([0-9]##(.[0-9]#|)|.[0-9]##) ]] && (( timeout > 0 )) &&
			zmodload zsh/datetime zsh/zselect 2>/dev/null; then
			local chunk
			local -i read_status
			local -F deadline=$(( EPOCHREALTIME + timeout ))
			line=
			while [[ $line != *$'\0'*$'\0'* ]] && (( EPOCHREALTIME < deadline )); do
				chunk=
				zpty -rt $ZSH_AUTOSUGGEST_COMPLETIONS_PTY_NAME chunk '*'$'\0''*'$'\0'
				read_status=$?
				line+=$chunk
				(( read_status == 2 )) && break
				(( read_status )) && zselect -t 1
			done
		else
			zpty -r $ZSH_AUTOSUGGEST_COMPLETIONS_PTY_NAME line '*'$'\0''*'$'\0'
		fi

		# Extract the suggestion from between the null bytes and unquote it
		# (none when the time ran out first)
		if [[ $line == *$'\0'*$'\0'* ]]; then
			suggestion="${(Q)${(@0)line}[2]}"
		else
			suggestion=
		fi

		# A completion that adds nothing is no suggestion, so the next
		# strategy gets a chance
		[[ "$suggestion" == "$1" ]] && suggestion=
	} always {
		# Destroy the pty
		zpty -d $ZSH_AUTOSUGGEST_COMPLETIONS_PTY_NAME
	}
}
