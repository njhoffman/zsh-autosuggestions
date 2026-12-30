
#--------------------------------------------------------------------#
# Pipe Suggestion Strategy                                           #
#--------------------------------------------------------------------#
# After a pipe, suggests what followed a pipe in the most recent
# history item where the text after the last pipe of the buffer came
# right after one: the rest of that pipeline (to a ;, &&, || or line
# end). Suggests nothing for a buffer without a pipe, so list it after
# `history`: ZSH_AUTOSUGGEST_STRATEGY=(history pipe)
#

# Set REPLY to the rest of the pipeline in history entry $1 that follows a
# pipe and matches pattern $2 (the typed part with the options applied),
# or to nothing
_zsh_autosuggest_pipe_tail() {
	emulate -L zsh +o xtrace
	setopt EXTENDED_GLOB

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
		# the first separator word ((z) gives a newline as ;), found by walking
		# the words through the text, so a ; or && in quotes doesn't end it
		local separator='(;|&&|\|\|)'
		words=(${(z)segment})
		local -i first=${words[(i)$~separator]}
		if (( first <= $#words )); then
			local word text=$segment
			local -i i
			for (( i = 1; i < first; i++ )); do
				word=$words[i]
				text=${text##[[:space:]]#}
				[[ ${text:0:${#word}} == "$word" ]] || break
				text=${text:${#word}}
			done
			if (( i == first )); then
				segment=${segment[1,$(( ${#segment} - ${#text} ))]}
			else
				segment=${segment%%${~separator}*}
			fi
			segment=${segment%%[[:space:]]#}
		fi
		REPLY=$segment
		return
	done
}

_zsh_autosuggest_strategy_pipe() {
	emulate -L zsh +o xtrace
	setopt EXTENDED_GLOB

	typeset -g suggestion=

	# Only after a pipe of the buffer itself, not one in quotes
	local -a words
	words=(${(z)1})
	(( ${words[(I)(\||\|&)]} )) || return

	# The command typed after the last pipe, without the blanks before it
	local typed=${1##*\|}
	typed=${typed#\&}
	typed=${typed##[[:space:]]#}

	local segment_pattern="${(b)typed}*"
	(( ${+ZSH_AUTOSUGGEST_CASE_INSENSITIVE} )) && segment_pattern="(#i)$segment_pattern"
	local pattern="*\\|*${(b)typed}*"
	(( ${+ZSH_AUTOSUGGEST_CASE_INSENSITIVE} )) && pattern="(#i)$pattern"
	if [[ -n $ZSH_AUTOSUGGEST_HISTORY_IGNORE ]]; then
		pattern="($pattern)~($ZSH_AUTOSUGGEST_HISTORY_IGNORE)"
	fi

	# A segment that starts with one that found nothing in this same history
	# finds nothing either (as in the history strategy; sync mode only)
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
	local entry REPLY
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
