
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
	return 0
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
# Succeeds unless ZSH_AUTOSUGGEST_EXISTING_COMMANDS is set and a command of
# $1 (each of a list or pipeline, past assignments and wrappers) is gone
_zsh_autosuggest_commands_exist() {
	(( ${+ZSH_AUTOSUGGEST_EXISTING_COMMANDS} )) || return 0

	emulate -L zsh +o xtrace
	setopt EXTENDED_GLOB

	local -a words
	words=(${(z)1})

	local word dir
	local -i at_start=1 wrapped=0
	for word in "${words[@]}"; do
		# A separator: a command follows
		if [[ $word == (\;|\&\&|\|\||\||\&|\|\&|$'\n'|\(|\{|\!) ]]; then
			at_start=1 wrapped=0
			continue
		fi
		(( at_start )) || continue

		[[ $word == ${~_ZSH_AUTOSUGGEST_ASSIGNMENT} ]] && continue
		if [[ $word == ${~_ZSH_AUTOSUGGEST_WRAPPER} ]]; then
			wrapped=1
			continue
		fi
		[[ $word == -* ]] && (( wrapped )) && continue
		at_start=0

		# Words it can't check: parameters, substitutions, globs
		[[ $word == *[\$\`*?\[]* ]] && continue
		word=${(Q)word}
		[[ $word == \~ || $word == \~/* ]] && word=$HOME${word#\~}

		# Shell words, a path to an executable, a directory with AUTO_CD, a
		# file with a suffix alias
		(( ${+aliases[$word]} || ${+functions[$word]} || ${+builtins[$word]} || ${reswords[(Ie)$word]} )) && continue
		if [[ $word == */* ]]; then
			[[ -x $word && ! -d $word ]] && continue
		else
			# The hash table may still hold a command that was removed: check it
			# on disk, then search $path
			[[ -n ${commands[$word]-} && -x ${commands[$word]} ]] && continue
			for dir in $path; do
				[[ -x $dir/$word && ! -d $dir/$word ]] && continue 2
			done
		fi
		[[ -o AUTO_CD && -d $word ]] && continue
		[[ $word == *.* && -f $word ]] && (( ${+saliases[${word##*.}]} )) && continue
		return 1
	done
	return 0
}

_zsh_autosuggest_usable() {
	_zsh_autosuggest_commands_exist "$1" || return 1
	_zsh_autosuggest_paths_exist "$1" || return 1
	(( ${+ZSH_AUTOSUGGEST_SKIP_FAILED} )) || return 0
	! _zsh_autosuggest_recorder_failed "$1"
}

# True if a strategy's suggestions must be checked with _zsh_autosuggest_usable
_zsh_autosuggest_filtering() {
	(( ${+ZSH_AUTOSUGGEST_EXISTING_PATHS} || ${+ZSH_AUTOSUGGEST_EXISTING_COMMANDS} || ${+ZSH_AUTOSUGGEST_SKIP_FAILED} ))
}

# Words before a command: an assignment, and the precommand modifiers and
# wrappers (whose options are skipped too)
typeset -g _ZSH_AUTOSUGGEST_ASSIGNMENT='[[:alpha:]_][[:alnum:]_]#(|\[*\])(|+)=*'
typeset -g _ZSH_AUTOSUGGEST_WRAPPER='(-|builtin|command|exec|nocorrect|noglob|sudo|doas|env|nice|nohup|time)'

# Set REPLY to the key of ZSH_AUTOSUGGEST_COMMAND_STRATEGIES that applies to
# buffer $1, or to nothing. Looks at the words typed in full: the first that
# is a key, else the command they run, past assignments (FOO=1), precommand
# modifiers and wrappers (sudo, env, ...) with their options, and aliases.
_zsh_autosuggest_command_name() {
	emulate -L zsh +o xtrace
	setopt EXTENDED_GLOB

	REPLY=
	local -a words
	words=(${(z)1})

	# The last word is still being typed unless whitespace follows it
	local -i i n=$#words depth=0 wrapped=0
	[[ $1 == *[[:space:]] ]] || (( n-- ))

	local word
	for (( i = 1; i <= n; i++ )); do
		word=$words[i]
		if (( ${+ZSH_AUTOSUGGEST_COMMAND_STRATEGIES[$word]} )); then
			REPLY=$word
			return
		fi
		[[ $word == ${~_ZSH_AUTOSUGGEST_ASSIGNMENT} ]] && continue
		if [[ $word == ${~_ZSH_AUTOSUGGEST_WRAPPER} ]]; then
			wrapped=1
			continue
		fi
		[[ $word == -* ]] && (( wrapped )) && continue

		# An alias: walk its words in its place (a few levels, so that a loop
		# of aliases ends)
		if (( ${+aliases[$word]} && depth < 5 )); then
			local -a expansion
			expansion=(${(z)aliases[$word]})
			words=("${(@)words[1,i-1]}" "${(@)expansion}" "${(@)words[i+1,-1]}")
			(( n += $#expansion - 1, i--, depth++ ))
			continue
		fi
		return
	done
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
	if [[ ${(t)ZSH_AUTOSUGGEST_COMMAND_STRATEGIES-} == association* ]]; then
		local REPLY
		_zsh_autosuggest_command_name "$1"
		[[ -n $REPLY ]] && strategies=(${=ZSH_AUTOSUGGEST_COMMAND_STRATEGIES[$REPLY]})
	fi

	for strategy in "${strategies[@]}"; do
		# Skip names with no strategy function (warned about in
		# _zsh_autosuggest_warn_unknown_strategies)
		(( ${+functions[_zsh_autosuggest_strategy_$strategy]} )) || continue

		# Try to get a suggestion from this strategy
		_zsh_autosuggest_strategy_$strategy "$1"

		# Ensure the suggestion matches the prefix
		_zsh_autosuggest_starts_with "$suggestion" "$1" || suggestion=

		# Drop one naming a missing path or command (ZSH_AUTOSUGGEST_EXISTING_*) or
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
