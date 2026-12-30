
#--------------------------------------------------------------------#
# Directory Suggestion Strategy                                      #
#--------------------------------------------------------------------#
# Suggests the most recent command matching the prefix that was run in
# the current directory, else in a directory below it, from the
# command recorder (src/recorder.zsh). Gives nothing for commands run
# before the recorder was in use.

_zsh_autosuggest_strategy_directory() {
	# Reset options to defaults and enable LOCAL_OPTIONS
	emulate -L zsh +o xtrace

	# Enable the (x~y) and # glob operators
	setopt EXTENDED_GLOB NO_EQUALS

	typeset -g suggestion=

	local held=${_ZSH_AUTOSUGGEST_RECORDER_HELD-}
	(( ${#_ZSH_AUTOSUGGEST_RECORDS} )) || [[ -n $held ]] || return

	local tab=$'\t' dir prefix
	_zsh_autosuggest_recorder_encode "$PWD" dir; dir=${(b)REPLY}
	_zsh_autosuggest_recorder_encode "$1"; prefix="${(b)REPLY}*"
	(( ${+ZSH_AUTOSUGGEST_CASE_INSENSITIVE} )) && prefix="(#i)$prefix"

	# This directory, then those below it
	local -a places
	places=("$dir" "${dir%/}/[^$tab]##")

	local place pattern cmd
	local -i i tries n=${#_ZSH_AUTOSUGGEST_RECORDS}
	for place in $places; do
		pattern="<->$tab$place$tab$prefix"

		# The command that just ran, not written to the file yet (see the
		# recorder), is the newest
		if [[ -n $held && $held == $~pattern ]]; then
			cmd=${held#*$tab*$tab}
			cmd=${cmd//$_ZSH_AUTOSUGGEST_RS/$'\n'}
			if ! [[ -n $ZSH_AUTOSUGGEST_HISTORY_IGNORE && $cmd == $~ZSH_AUTOSUGGEST_HISTORY_IGNORE ]] &&
				_zsh_autosuggest_usable "$cmd"; then
				suggestion=$cmd
				return
			fi
		fi

		i=$(( n + 1 ))
		# The 200 most recent matches here, newest first: each search goes
		# back from just before the last match (b:N:), without copying
		for (( tries = 0; tries < 200 && i > 1; tries++ )); do
			i=${_ZSH_AUTOSUGGEST_RECORDS[(Ib:i-1:)$pattern]}
			(( i )) || break
			cmd=${_ZSH_AUTOSUGGEST_RECORDS[i]#*$tab*$tab}
			cmd=${cmd//$_ZSH_AUTOSUGGEST_RS/$'\n'}
			[[ -n $ZSH_AUTOSUGGEST_HISTORY_IGNORE && $cmd == $~ZSH_AUTOSUGGEST_HISTORY_IGNORE ]] && continue
			_zsh_autosuggest_usable "$cmd" || continue
			suggestion=$cmd
			return
		done
	done
}
