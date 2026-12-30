
#--------------------------------------------------------------------#
# History Suggestion Strategy                                        #
#--------------------------------------------------------------------#
# Suggests the most recent history item that matches the given
# prefix.
#

# Set suggestion to what matches $2... share beyond the typed text $1, or,
# when they share nothing more (or there is one), to the newest, $2
_zsh_autosuggest_history_common() {
	emulate -L zsh +o xtrace

	typeset -g suggestion=$2
	local typed=$1 shared=$2 match
	shift 2
	local -i i
	for match in "$@"; do
		for (( i = 1; i <= ${#shared} && i <= ${#match}; i++ )); do
			if (( ${+ZSH_AUTOSUGGEST_CASE_INSENSITIVE} )); then
				[[ ${(L)shared[i]} == ${(L)match[i]} ]] || break
			else
				[[ ${shared[i]} == ${match[i]} ]] || break
			fi
		done
		shared=${shared[1,i-1]}
		(( ${#shared} > ${#typed} )) || return 0
	done
	suggestion=$shared

	# Each match passed _zsh_autosuggest_usable; what they share names a
	# partial path or command, which the check would reject
	(( ${+_zsh_autosuggest_suggestion_checked} )) && _zsh_autosuggest_suggestion_checked=1
	return 0
}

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
	#
	# With ZSH_AUTOSUGGEST_COMMON_PREFIX, collect the most recent distinct
	# matches there instead, to suggest what they share
	local -i histnum stop=$(( HISTCMD - 128 )) common=0
	if (( ${+ZSH_AUTOSUGGEST_COMMON_PREFIX} )); then
		common=10
		[[ $ZSH_AUTOSUGGEST_COMMON_PREFIX == <2-> ]] && common=$ZSH_AUTOSUGGEST_COMMON_PREFIX
	fi
	local entry
	local -a matches
	for (( histnum = HISTCMD; histnum > stop && histnum > 0; histnum-- )); do
		entry="${history[$histnum]-}"
		[[ -n "$entry" && "$entry" == $~pattern ]] || continue
		(( common )) && (( ${matches[(Ie)$entry]} )) && continue
		_zsh_autosuggest_usable "$entry" || continue
		if (( ! common )); then
			suggestion=$entry
			return
		fi
		matches+=("$entry")
		(( $#matches < common )) || break
	done
	if (( $#matches )); then
		_zsh_autosuggest_history_common "$1" "${(@)matches}"
		return
	fi

	# Give the first history item matching the pattern as the suggestion
	# - (r) subscript flag makes the pattern match on values
	suggestion="${history[(r)$pattern]}"
	local -i unfiltered_miss=$(( ${#suggestion} == 0 ))

	# With a filter (ZSH_AUTOSUGGEST_EXISTING_*, _SKIP_FAILED), the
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
