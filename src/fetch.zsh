
#--------------------------------------------------------------------#
# Fetch Suggestion                                                   #
#--------------------------------------------------------------------#
# Loops through all specified strategies and returns a suggestion
# from the first strategy to provide one.
#

# Show once, below the command line, each name in ZSH_AUTOSUGGEST_STRATEGY
# that has no strategy function. Runs in the shell itself: in async mode
# the strategies run in a subshell, which cannot remember the warning.
_zsh_autosuggest_warn_unknown_strategies() {
	emulate -L zsh

	typeset -gA _ZSH_AUTOSUGGEST_WARNED_STRATEGIES
	local strategy
	local -a unknown

	for strategy in ${=ZSH_AUTOSUGGEST_STRATEGY}; do
		(( ${+functions[_zsh_autosuggest_strategy_$strategy]} )) && continue
		(( ${+_ZSH_AUTOSUGGEST_WARNED_STRATEGIES[$strategy]} )) && continue
		_ZSH_AUTOSUGGEST_WARNED_STRATEGIES[$strategy]=1
		unknown+=($strategy)
	done

	(( ${#unknown} )) && zle -M "zsh-autosuggestions: unknown strategy: ${(j:, :)unknown}"
}

_zsh_autosuggest_fetch_suggestion() {
	typeset -g suggestion
	local -a strategies
	local strategy

	# Ensure we are working with an array. Strategies run with the user's
	# options, so index explicitly ([@]) to also work under KSH_ARRAYS.
	strategies=(${=ZSH_AUTOSUGGEST_STRATEGY[@]})

	for strategy in "${strategies[@]}"; do
		# Skip names with no strategy function (warned about in
		# _zsh_autosuggest_warn_unknown_strategies)
		(( ${+functions[_zsh_autosuggest_strategy_$strategy]} )) || continue

		# Try to get a suggestion from this strategy
		_zsh_autosuggest_strategy_$strategy "$1"

		# Ensure the suggestion matches the prefix
		[[ "$suggestion" != "$1"* ]] && suggestion=

		# Break once we've found a valid suggestion
		[[ -n "$suggestion" ]] && break
	done
}
