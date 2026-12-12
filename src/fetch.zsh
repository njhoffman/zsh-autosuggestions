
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
	emulate -L zsh +o xtrace

	typeset -gA _ZSH_AUTOSUGGEST_WARNED_STRATEGIES
	local strategy
	local -a unknown

	local -a names
	names=(${=ZSH_AUTOSUGGEST_STRATEGY})
	if [[ ${(t)ZSH_AUTOSUGGEST_COMMAND_STRATEGIES-} == association* ]]; then
		names+=(${=${(v)ZSH_AUTOSUGGEST_COMMAND_STRATEGIES}})
	fi

	for strategy in $names; do
		(( ${+functions[_zsh_autosuggest_strategy_$strategy]} )) && continue
		(( ${+_ZSH_AUTOSUGGEST_WARNED_STRATEGIES[$strategy]} )) && continue
		_ZSH_AUTOSUGGEST_WARNED_STRATEGIES[$strategy]=1
		unknown+=($strategy)
	done

	(( ${#unknown} )) && zle -M "zsh-autosuggestions: unknown strategy: ${(j:, :)unknown}"
}

# True if $1 starts with $2, ignoring case when ZSH_AUTOSUGGEST_CASE_INSENSITIVE
# is set. Runs with the caller's options: no glob flags.
_zsh_autosuggest_starts_with() {
	if (( ${+ZSH_AUTOSUGGEST_CASE_INSENSITIVE} )); then
		[[ "${(L)${1:0:${#2}}}" == "${(L)2}" ]]
	else
		[[ "${1:0:${#2}}" == "$2" ]]
	fi
}

# False if ZSH_AUTOSUGGEST_EXISTING_PATHS is set and the last word of the
# last command in line $1 is a path that does not exist (relative to $PWD,
# or through CDPATH for cd). A word is taken for a path when it starts with
# /, ~ or ., when it holds a slash and its first part exists, or when it is
# the argument of cd or pushd. Words that can't be checked count as existing:
# parameters, globs, URLs, cd's - and +N, ~user.
_zsh_autosuggest_paths_exist() {
	(( ${+ZSH_AUTOSUGGEST_EXISTING_PATHS} )) || return 0

	emulate -L zsh +o xtrace
	setopt EXTENDED_GLOB

	local -a words
	words=(${(z)1})

	# The last command of a list or pipeline
	local -i i
	for (( i = ${#words}; i > 0; i-- )); do
		[[ ${words[i]} == (\;|\&\&|\|\||\||\&|\|\&) ]] && break
	done
	words=("${(@)words[i+1,-1]}")

	# Drop trailing redirections with their targets: the argument is the
	# word before them (`ls ./x 2>/dev/null` checks ./x, `cmd > out` nothing)
	local redirection='[0-9]#(<|>|>>|>[|!]|[<>]&|&>|&>>|<>|<<|<<-|<<<)'
	while (( ${#words} > 2 )) && [[ ${words[-2]} == ${~redirection} ]]; do
		words[-2,-1]=()
	done
	(( ${#words} > 1 )) || return 0

	local cmd=${(Q)words[1]} word=${(Q)words[-1]}
	local -i cd=0
	[[ $cmd == (cd|pushd) ]] && cd=1

	if [[ $word != [/~.]* ]] && (( ! cd )); then
		# A relative word with a slash is a path only if its first part
		# exists (else a branch name or the like)
		[[ $word == */* && -e ${word%%/*} ]] || return 0
	fi

	# Words it can't check: parameters, globs, brace expansions, URLs, and
	# words starting with .. that aren't ../ (git ranges such as ..origin/main)
	[[ $word == *'$'* || $word == *[*?\[]* || $word == *://* ]] && return 0
	[[ $word == *\{*(,|..)*\}* || ( $word == ..?* && $word != ../* ) ]] && return 0
	[[ $word == (-|[-+]<->) || $word == \~[^/]* ]] && return 0

	[[ $word == \~ || $word == \~/* ]] && word=$HOME${word#\~}
	[[ -e $word ]] && return 0

	if (( cd )) && [[ $word != /* ]]; then
		local dir
		for dir in $cdpath; do
			[[ -d $dir/$word ]] && return 0
		done
	fi
	return 1
}

# True if command line $1 may be suggested: its paths exist
# (ZSH_AUTOSUGGEST_EXISTING_PATHS) and its last recorded run did not fail
# (ZSH_AUTOSUGGEST_SKIP_FAILED)
_zsh_autosuggest_usable() {
	_zsh_autosuggest_paths_exist "$1" || return 1
	(( ${+ZSH_AUTOSUGGEST_SKIP_FAILED} )) || return 0
	! _zsh_autosuggest_recorder_failed "$1"
}

# True if a strategy's suggestions must be checked with _zsh_autosuggest_usable
_zsh_autosuggest_filtering() {
	(( ${+ZSH_AUTOSUGGEST_EXISTING_PATHS} || ${+ZSH_AUTOSUGGEST_SKIP_FAILED} ))
}

# Sets suggestion, and suggestion_strategy to the strategy that gave it
_zsh_autosuggest_fetch_suggestion() {
	typeset -g suggestion suggestion_strategy=
	local -a strategies
	local strategy

	# Ensure we are working with an array. Strategies run with the user's
	# options, so index explicitly ([@]) to also work under KSH_ARRAYS.
	strategies=(${=ZSH_AUTOSUGGEST_STRATEGY[@]})

	# Once the command name is typed in full (whitespace follows it), its own
	# strategies from ZSH_AUTOSUGGEST_COMMAND_STRATEGIES replace those
	local cmd="${1%%[[:space:]]*}"
	if [[ "$cmd" != "$1" && ${(t)ZSH_AUTOSUGGEST_COMMAND_STRATEGIES-} == association* ]] &&
		(( ${+ZSH_AUTOSUGGEST_COMMAND_STRATEGIES[$cmd]} )); then
		strategies=(${=ZSH_AUTOSUGGEST_COMMAND_STRATEGIES[$cmd]})
	fi

	for strategy in "${strategies[@]}"; do
		# Skip names with no strategy function (warned about in
		# _zsh_autosuggest_warn_unknown_strategies)
		(( ${+functions[_zsh_autosuggest_strategy_$strategy]} )) || continue

		# Try to get a suggestion from this strategy
		_zsh_autosuggest_strategy_$strategy "$1"

		# Ensure the suggestion matches the prefix
		_zsh_autosuggest_starts_with "$suggestion" "$1" || suggestion=

		# Drop one naming a missing path (ZSH_AUTOSUGGEST_EXISTING_PATHS) or
		# one that failed (ZSH_AUTOSUGGEST_SKIP_FAILED); completion offers
		# only what exists
		[[ $strategy != completion ]] && ! _zsh_autosuggest_usable "$suggestion" && suggestion=

		# Break once we've found a valid suggestion
		if [[ -n "$suggestion" ]]; then
			suggestion_strategy=$strategy
			break
		fi
	done
}
