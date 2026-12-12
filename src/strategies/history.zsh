
#--------------------------------------------------------------------#
# History Suggestion Strategy                                        #
#--------------------------------------------------------------------#
# Suggests the most recent history item that matches the given
# prefix.
#

_zsh_autosuggest_strategy_history() {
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

	typeset -g suggestion=

	# A longer prefix matches a subset of what a shorter one matched: if a
	# shorter prefix found nothing in this same history (HISTCMD and the newest
	# entry change with every entry added, and with fc -p/-P) under the same
	# options, return at once. Kept only
	# where the strategy runs in the shell itself (sync mode); an async
	# child's cache dies with it. (From the samhvw8 fork.)
	local miss_key="$HISTCMD"$'\0'"${history[$(( HISTCMD - 1 ))]-}"$'\0'"$ZSH_AUTOSUGGEST_HISTORY_IGNORE"$'\0'"${+ZSH_AUTOSUGGEST_CASE_INSENSITIVE}"
	if [[ -n "${_ZSH_AUTOSUGGEST_HISTORY_MISS_PREFIX-}" && "${_ZSH_AUTOSUGGEST_HISTORY_MISS_KEY-}" == "$miss_key" &&
		"$1" == "${(b)_ZSH_AUTOSUGGEST_HISTORY_MISS_PREFIX}"* ]]; then
		return
	fi

	# The 128 most recent entries one by one first: any access to the whole of
	# $history costs time in proportion to its size even when the match is the
	# latest entry, while a lookup by event number is cheap
	local -i histnum stop=$(( HISTCMD - 128 ))
	local entry
	for (( histnum = HISTCMD; histnum > stop && histnum > 0; histnum-- )); do
		entry="${history[$histnum]-}"
		[[ -n "$entry" && "$entry" == $~pattern ]] || continue
		_zsh_autosuggest_usable "$entry" || continue
		suggestion=$entry
		return
	done

	# Give the first history item matching the pattern as the suggestion
	# - (r) subscript flag makes the pattern match on values
	suggestion="${history[(r)$pattern]}"
	local -i unfiltered_miss=$(( ${#suggestion} == 0 ))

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

	# Cache only a miss of the pattern itself: a miss the filters caused
	# depends on $PWD, the filesystem and exit statuses, not on the history
	if [[ -z "$suggestion" && $unfiltered_miss == 1 ]]; then
		typeset -g _ZSH_AUTOSUGGEST_HISTORY_MISS_PREFIX="$1" _ZSH_AUTOSUGGEST_HISTORY_MISS_KEY="$miss_key"
	fi
}
