
#--------------------------------------------------------------------#
# Pipe Suggestion Strategy                                           #
#--------------------------------------------------------------------#
# After a pipe, suggests what followed a pipe in the most recent
# history item where the text after the buffer's last pipe (one the
# shell sees, not one in quotes) came right after one: the rest of that
# pipeline (to a ;, &&, ||, & or line end). Suggests nothing for a buffer
# without a pipe, so list it after `history`:
# ZSH_AUTOSUGGEST_STRATEGY=(history pipe)
#

# The words that end a pipeline, as (z) gives them: ;, a newline (as ;),
# &&, ||, and & (also &! and &|, which disown)
typeset -g _ZSH_AUTOSUGGEST_PIPE_END='(;|&&|\|\||&|&!|&\|)'
# A pipe word: | or |&
typeset -g _ZSH_AUTOSUGGEST_PIPE_WORD='(\||\|&)'

# Set REPLY to the text of $1 after its first $2 words, as (z) splits it
# (blanks before the next word kept), or return 1 when the words can't be
# found in the text that way
_zsh_autosuggest_pipe_after() {
	emulate -L zsh +o xtrace
	setopt EXTENDED_GLOB NO_EQUALS

	local text=$1 word
	local -a words
	words=(${(z)1})
	local -i i
	for (( i = 1; i <= $2; i++ )); do
		word=$words[i]
		text=${text##[[:blank:]]#}
		# (z) gives a newline as ;, and &! as &|
		if [[ $word == \; && $text == $'\n'* ]]; then
			text=${text:1}
		elif [[ $word == '&|' && $text == '&!'* ]]; then
			text=${text:2}
		elif [[ ${text:0:${#word}} == "$word" ]]; then
			text=${text:${#word}}
		else
			return 1
		fi
	done
	typeset -g REPLY=$text
}

# Set REPLY to the rest of the pipeline in history entry $1 that follows a
# pipe and matches pattern $2 (the typed part with the options applied),
# or to nothing
_zsh_autosuggest_pipe_tail() {
	emulate -L zsh +o xtrace
	setopt EXTENDED_GLOB NO_EQUALS

	REPLY=
	local rest=$1 head= segment
	local -a words
	while [[ $rest == *\|* ]]; do
		head+="${rest%%\|*}|"
		rest=${rest#*\|}

		# A pipe, not a | in quotes or a ||
		words=(${(z)head})
		[[ ${words[-1]} == \| && $rest != \|* ]] || continue

		segment=${rest#\&}
		segment=${segment##[[:space:]]#}
		[[ $segment == ${~2} ]] || continue

		# Up to the end of this pipeline, if the entry goes on after it: up to
		# the first word that ends it, found by walking the words through the
		# text, so a ; or && in quotes doesn't end it
		words=(${(z)segment})
		local -i first=${words[(i)$~_ZSH_AUTOSUGGEST_PIPE_END]}
		if (( first <= $#words )); then
			if _zsh_autosuggest_pipe_after "$segment" $(( first - 1 )); then
				segment=${segment[1,$(( ${#segment} - ${#REPLY} ))]}
			else
				segment=${segment%%(;|&|\|\|)*}
			fi
			segment=${segment%%[[:space:]]#}
		fi
		REPLY=$segment
		return
	done
}

_zsh_autosuggest_strategy_pipe() {
	emulate -L zsh +o xtrace
	setopt EXTENDED_GLOB NO_EQUALS

	typeset -g suggestion=

	# Only after a pipe of the buffer itself (not one in quotes), with no
	# other separator after it (; && || &)
	# (A newline right after a pipe, && or || continues the line: (z) gives
	# it as a ; to skip)
	local -a words
	words=(${(z)1})
	local -i last
	for (( last = $#words; last > 0; last-- )); do
		[[ ${words[last]} == \; && ${words[last - 1]-} == ($~_ZSH_AUTOSUGGEST_PIPE_WORD|\&\&|\|\|) ]] && continue
		[[ ${words[last]} == ($~_ZSH_AUTOSUGGEST_PIPE_WORD|$~_ZSH_AUTOSUGGEST_PIPE_END) ]] && break
	done
	(( last )) && [[ ${words[last]} == $~_ZSH_AUTOSUGGEST_PIPE_WORD ]] || return

	# The command typed after that pipe, without the blanks before it (none
	# at all after a bare pipe: then the newest pipeline tail)
	local REPLY typed
	if _zsh_autosuggest_pipe_after "$1" $last; then
		typed=$REPLY
	else
		typed=${1##*\|}
		typed=${typed#\&}
	fi
	typed=${typed##[[:space:]]#}

	local segment_pattern="${(b)typed}*"
	(( ${+ZSH_AUTOSUGGEST_CASE_INSENSITIVE} )) && segment_pattern="(#i)$segment_pattern"
	local pattern="*\\|*${(b)typed}*"
	(( ${+ZSH_AUTOSUGGEST_CASE_INSENSITIVE} )) && pattern="(#i)$pattern"
	if [[ -n $ZSH_AUTOSUGGEST_HISTORY_IGNORE ]]; then
		pattern="($pattern)~($ZSH_AUTOSUGGEST_HISTORY_IGNORE)"
	fi

	# A segment that starts with one that found nothing in this same history
	# finds nothing either (as in the history strategy)
	local miss_key="$HISTCMD"$'\0'"${history[$(( HISTCMD - 1 ))]-}"$'\0'"$ZSH_AUTOSUGGEST_HISTORY_IGNORE"$'\0'"${+ZSH_AUTOSUGGEST_CASE_INSENSITIVE}"
	if [[ "${_ZSH_AUTOSUGGEST_PIPE_MISS_KEY-}" == "$miss_key" &&
		"$typed" == "${(b)_ZSH_AUTOSUGGEST_PIPE_MISS_PREFIX-}"* ]]; then
		return
	fi

	# The suggestion is the buffer up to the typed command (and a space after
	# a bare `|`), then the segment as history has it, whose case may differ
	# (ZSH_AUTOSUGGEST_CASE_INSENSITIVE)
	local before=${1[1,$(( ${#1} - ${#typed} ))]}
	[[ $1 == *\|(|\&) ]] && before+=' '

	# The 128 most recent entries one by one, then the newest match in the
	# whole history (see the history strategy)
	local -i histnum stop=$(( HISTCMD - 128 ))
	local entry
	for (( histnum = HISTCMD; histnum > stop && histnum > 0; histnum-- )); do
		entry="${history[$histnum]-}"
		[[ -n "$entry" && "$entry" == $~pattern ]] || continue
		_zsh_autosuggest_pipe_tail "$entry" "$segment_pattern"
		(( ${#REPLY} > ${#typed} )) || continue
		_zsh_autosuggest_usable "$before$REPLY" || continue
		suggestion="$before$REPLY"
		return
	done

	# Then the older matches. The newest in the whole history first (a lookup
	# that stops at it); it may be one the loop saw (the typed text inside a
	# segment, or a tail not usable): then walk the 200 most recent beyond the
	# 128 checked, which costs a scan of the whole history
	local -i tails=0 seen=0
	local -a older
	histnum=${(k)history[(r)$pattern]}
	if (( histnum && histnum <= stop )); then
		_zsh_autosuggest_pipe_tail "${history[$histnum]}" "$segment_pattern"
		if (( ${#REPLY} > ${#typed} )) && _zsh_autosuggest_usable "$before$REPLY"; then
			suggestion="$before$REPLY"
			return
		fi
	fi
	(( histnum )) && older=(${(@k)history[(R)$pattern]})
	for histnum in $older; do
		(( histnum > stop )) && continue
		(( seen++ < 200 )) || break
		_zsh_autosuggest_pipe_tail "${history[$histnum]}" "$segment_pattern"
		(( ${#REPLY} > ${#typed} )) || continue
		tails=1
		_zsh_autosuggest_usable "$before$REPLY" || continue
		suggestion="$before$REPLY"
		return
	done

	# Cache a miss of the history itself, not one the filters caused (as in the
	# history strategy); a longer segment finds nothing either
	if (( ! tails && seen < 200 )); then
		typeset -g _ZSH_AUTOSUGGEST_PIPE_MISS_PREFIX="$typed" _ZSH_AUTOSUGGEST_PIPE_MISS_KEY="$miss_key"
	fi
}
