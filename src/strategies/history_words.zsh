
#--------------------------------------------------------------------#
# History Words Suggestion Strategy                                  #
#--------------------------------------------------------------------#
# Completes the word being typed (the last word of the buffer) from
# the words of history: the newest word that starts with it, from any
# command, as (z) splits the line (a quoted word stays whole). A long
# path or host typed earlier in a different command comes back this
# way. Suggests nothing after a blank. List it after the strategies
# that suggest whole lines: ZSH_AUTOSUGGEST_STRATEGY=(history history_words)
#

_zsh_autosuggest_strategy_history_words() {
	# Reset options to defaults and enable LOCAL_OPTIONS
	emulate -L zsh +o xtrace

	# Enable the (#i) glob flag
	setopt EXTENDED_GLOB NO_EQUALS

	typeset -g suggestion=

	# The word being typed: the last (z) word, when it ends the buffer
	[[ -n $1 && $1 != *[[:space:]] ]] || return
	local -a words
	words=(${(z)1})
	local word=${words[-1]-}
	[[ -n $word && $1 == *"$word" ]] || word=${1##*[[:space:]]}

	# A line holding a word that starts with it (at the line's start or after
	# a blank), and such a word, longer than the one typed
	local word_pattern="${(b)word}?*"
	(( ${+ZSH_AUTOSUGGEST_CASE_INSENSITIVE} )) && word_pattern="(#i)$word_pattern"
	local pattern="(|*[[:space:]])$word_pattern"
	# Never a word from a line ZSH_AUTOSUGGEST_HISTORY_IGNORE hides
	if [[ -n $ZSH_AUTOSUGGEST_HISTORY_IGNORE ]]; then
		pattern="($pattern)~($ZSH_AUTOSUGGEST_HISTORY_IGNORE)"
	fi

	local before=${1[1,$(( ${#1} - ${#word} ))]}

	# A word that starts with one no line held finds nothing either, in this
	# same history (as in the history strategy)
	local miss_key="$HISTCMD"$'\0'"${history[$(( HISTCMD - 1 ))]-}"$'\0'"$ZSH_AUTOSUGGEST_HISTORY_IGNORE"$'\0'"${+ZSH_AUTOSUGGEST_CASE_INSENSITIVE}"
	if [[ -n "${_ZSH_AUTOSUGGEST_HISTORY_WORDS_MISS_PREFIX-}" && "${_ZSH_AUTOSUGGEST_HISTORY_WORDS_MISS_KEY-}" == "$miss_key" &&
		"$word" == "${(b)_ZSH_AUTOSUGGEST_HISTORY_WORDS_MISS_PREFIX}"* ]]; then
		return
	fi

	# The 128 most recent entries one by one, then the newest match in the
	# whole history, then the 200 most recent matches beyond those (as the
	# pipe strategy does)
	local -i histnum stop=$(( HISTCMD - 128 )) seen=0 rejected=0
	local candidate
	for (( histnum = HISTCMD; histnum > stop && histnum > 0; histnum-- )); do
		_zsh_autosuggest_history_word "${history[$histnum]-}" || continue
		suggestion=$before$candidate
		return
	done

	local -a older
	histnum=${(k)history[(r)$~pattern]}
	if (( histnum && histnum <= stop )) && _zsh_autosuggest_history_word "${history[$histnum]}"; then
		suggestion=$before$candidate
		return
	fi
	if (( histnum )); then
		older=(${(@k)history[(R)$~pattern]})
		for histnum in $older; do
			(( histnum > stop )) && continue
			(( seen++ < 200 )) || break
			_zsh_autosuggest_history_word "${history[$histnum]}" || continue
			suggestion=$before$candidate
			return
		done
	fi

	# Cache the miss when the lines looked at held no such word (the text only
	# inside a quoted word, as in a commit message), not when the filters
	# rejected one: a longer word's lines are among these
	(( rejected )) ||
		typeset -g _ZSH_AUTOSUGGEST_HISTORY_WORDS_MISS_PREFIX="$word" _ZSH_AUTOSUGGEST_HISTORY_WORDS_MISS_KEY="$miss_key"
}

# Set the caller's candidate to the first word of history line $1 that
# matches the caller's word_pattern, if the line matches its pattern, and
# the line with it is usable (ZSH_AUTOSUGGEST_EXISTING_*); count a word the
# filters rejected in the caller's rejected
_zsh_autosuggest_history_word() {
	[[ -n $1 && $1 == $~pattern ]] || return
	local -a line_words
	line_words=(${(z)1})
	local match
	for match in ${(M)line_words:#$~word_pattern}; do
		if ! _zsh_autosuggest_usable "$before$match"; then
			rejected=1
			continue
		fi
		candidate=$match
		return 0
	done
	return 1
}
