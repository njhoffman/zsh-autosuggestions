
#--------------------------------------------------------------------#
# History Suggestion Strategy                                        #
#--------------------------------------------------------------------#
# Suggests the most recent history item that matches the given
# prefix.
#

_zsh_autosuggest_strategy_history() {
	# Reset options to defaults and enable LOCAL_OPTIONS
	emulate -L zsh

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

	# Give the first history item matching the pattern as the suggestion
	# - (r) subscript flag makes the pattern match on values
	typeset -g suggestion="${history[(r)$pattern]}"

	# With ZSH_AUTOSUGGEST_EXISTING_PATHS or ZSH_AUTOSUGGEST_SKIP_FAILED, the
	# first of the 200 most recent matches that may be suggested
	if _zsh_autosuggest_filtering && ! _zsh_autosuggest_usable "$suggestion"; then
		suggestion=
		local candidate
		for candidate in "${(@)${(@v)history[(R)$pattern]}[1,200]}"; do
			if _zsh_autosuggest_usable "$candidate"; then
				suggestion=$candidate
				break
			fi
		done
	fi
}
