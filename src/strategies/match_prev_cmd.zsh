
#--------------------------------------------------------------------#
# Match Previous Command Suggestion Strategy                         #
#--------------------------------------------------------------------#
# Suggests the most recent history item that matches the given
# prefix and whose preceding history item also matches the most
# recently executed command.
#
# For example, suppose your history has the following entries:
#   - pwd
#   - ls foo
#   - ls bar
#   - pwd
#
# Given the history list above, when you type 'ls', the suggestion
# will be 'ls foo' rather than 'ls bar' because your most recently
# executed command (pwd) was previously followed by 'ls foo'.
#
# Note that this strategy won't work as expected with ZSH options that don't
# preserve the history order such as `HIST_IGNORE_ALL_DUPS` or
# `HIST_EXPIRE_DUPS_FIRST`.

_zsh_autosuggest_strategy_match_prev_cmd() {
	# Reset options to defaults and enable LOCAL_OPTIONS
	emulate -L zsh +o xtrace

	# Enable the (x~y) glob operator for the ignore pattern
	setopt EXTENDED_GLOB

	# Quote the pattern characters in the prefix so it matches literally
	local prefix="${(b)1}"

	# Get the history items that match the prefix, excluding those that match
	# the ignore pattern
	local pattern="$prefix*"
	(( ${+ZSH_AUTOSUGGEST_CASE_INSENSITIVE} )) && pattern="(#i)$pattern"
	if [[ -n $ZSH_AUTOSUGGEST_HISTORY_IGNORE ]]; then
		pattern="($pattern)~($ZSH_AUTOSUGGEST_HISTORY_IGNORE)"
	fi

	# Get all history event numbers that correspond to history
	# entries that match the pattern
	local history_match_keys
	history_match_keys=(${(k)history[(R)$~pattern]})

	# By default we use the first history number (most recent history entry)
	local histkey="${history_match_keys[1]}"

	# Get the previously executed command
	local prev_cmd="${history[$((HISTCMD-1))]}"

	# How many of the most recent matches to look at (default 200; a negative
	# number means all of them)
	local -i max=200
	[[ $ZSH_AUTOSUGGEST_MATCH_PREV_MAX_CMDS == (-|)<-> ]] && max=$ZSH_AUTOSUGGEST_MATCH_PREV_MAX_CMDS
	(( max < 0 )) && max=${#history_match_keys}

	# With ZSH_AUTOSUGGEST_EXISTING_PATHS or ZSH_AUTOSUGGEST_SKIP_FAILED, keep
	# only entries that may be suggested
	if _zsh_autosuggest_filtering; then
		local -a existing
		local k
		for k in "${(@)history_match_keys[1,max]}"; do
			_zsh_autosuggest_usable "${history[$k]}" && existing+=($k)
		done
		history_match_keys=($existing)
		histkey=${history_match_keys[1]}
	fi

	# Iterate over those history event numbers that match $prefix
	local key
	for key in "${(@)history_match_keys[1,max]}"; do
		# Stop if we ran out of history
		[[ $key -gt 1 ]] || break

		# See if the history entry preceding the suggestion is the previous
		# command (quoted: compared literally, not as a pattern), and use it
		# if it is
		if [[ "${history[$((key - 1))]}" == "$prev_cmd" ]]; then
			histkey="$key"
			break
		fi
	done

	# Give back the matched history entry
	typeset -g suggestion="$history[$histkey]"
}
