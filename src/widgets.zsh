
#--------------------------------------------------------------------#
# Autosuggest Widget Implementations                                 #
#--------------------------------------------------------------------#

# POSTDISPLAY may also hold another plugin's text (#661). The plugin keeps the
# suggestion it shows in _ZSH_AUTOSUGGEST_SHOWN and treats POSTDISPLAY as a
# suggestion only while it still holds that text.

# True while POSTDISPLAY holds the plugin's suggestion
_zsh_autosuggest_showing() {
	emulate -L zsh +o xtrace

	(( ${#POSTDISPLAY} )) && [[ "$POSTDISPLAY" == "${_ZSH_AUTOSUGGEST_SHOWN-}" ]]
}

# True while POSTDISPLAY holds text the plugin did not put there
_zsh_autosuggest_foreign() {
	emulate -L zsh +o xtrace

	(( ${#POSTDISPLAY} )) && ! _zsh_autosuggest_showing
}

# Show $1 as the suggestion, unless another plugin's text is in POSTDISPLAY;
# an empty $1 removes the suggestion
_zsh_autosuggest_show() {
	emulate -L zsh +o xtrace

	if [[ -z "$1" ]]; then
		_zsh_autosuggest_hide
		return
	fi

	_zsh_autosuggest_foreign && return

	typeset -g _ZSH_AUTOSUGGEST_SHOWN="$1"
	POSTDISPLAY="$1"
}

# Remove the suggestion, leaving another plugin's text in POSTDISPLAY alone
_zsh_autosuggest_hide() {
	emulate -L zsh +o xtrace

	_zsh_autosuggest_showing && POSTDISPLAY=
	typeset -g _ZSH_AUTOSUGGEST_SHOWN=
}

# True when the buffer may get a suggestion: not empty (unless
# ZSH_AUTOSUGGEST_EMPTY_BUFFER), and within ZSH_AUTOSUGGEST_BUFFER_MIN_SIZE and
# ZSH_AUTOSUGGEST_BUFFER_MAX_SIZE. Only autosuggest-fetch ignores the sizes.
_zsh_autosuggest_fetchable() {
	emulate -L zsh +o xtrace

	(( ${#BUFFER} || ${+ZSH_AUTOSUGGEST_EMPTY_BUFFER} )) || return
	[[ -n "$ZSH_AUTOSUGGEST_BUFFER_MAX_SIZE" ]] && (( ${#BUFFER} > ZSH_AUTOSUGGEST_BUFFER_MAX_SIZE )) && return 1
	[[ -n "$ZSH_AUTOSUGGEST_BUFFER_MIN_SIZE" ]] && (( ${#BUFFER} < ZSH_AUTOSUGGEST_BUFFER_MIN_SIZE )) && return 1
	return 0
}

# Disable suggestions
_zsh_autosuggest_disable() {
	emulate -L zsh +o xtrace

	typeset -g _ZSH_AUTOSUGGEST_DISABLED
	(( ${+ZSH_AUTOSUGGEST_USE_ASYNC} )) && _zsh_autosuggest_async_cancel
	_zsh_autosuggest_clear
}

# Enable suggestions
_zsh_autosuggest_enable() {
	emulate -L zsh +o xtrace

	unset _ZSH_AUTOSUGGEST_DISABLED

	_zsh_autosuggest_fetchable && _zsh_autosuggest_fetch
	return 0
}

# Toggle suggestions (enable/disable)
_zsh_autosuggest_toggle() {
	emulate -L zsh +o xtrace

	if (( ${+_ZSH_AUTOSUGGEST_DISABLED} )); then
		_zsh_autosuggest_enable
	else
		_zsh_autosuggest_disable
	fi
}

# Clear the suggestion
_zsh_autosuggest_clear() {
	local -i retval

	# Remove the suggestion
	_zsh_autosuggest_hide

	_zsh_autosuggest_invoke_original_widget "$@"
	retval=$?

	# The original widget ran with the user's options; ours run with zsh's
	emulate -L zsh +o xtrace

	# On an empty line (Down past the newest entry, or Down already there):
	# suggest for it as a new prompt does with ZSH_AUTOSUGGEST_EMPTY_BUFFER;
	# not on one the widget accepted, which the next prompt suggests for, nor
	# after autosuggest-clear (no original widget), which asked for none
	if [[ -z $BUFFER ]] && (( $# && ${+ZSH_AUTOSUGGEST_EMPTY_BUFFER} && ! ${+_ZSH_AUTOSUGGEST_DISABLED} )) &&
		[[ ${(k)_ZSH_AUTOSUGGEST_ORIGINAL_WIDGETS[(r)${(b)1}]} != accept-(line|line-and-down-history|and-infer-next-history) ]]; then
		_zsh_autosuggest_fetchable && _zsh_autosuggest_fetch
	fi

	return $retval
}

# Modify the buffer and get a new suggestion
_zsh_autosuggest_modify() {
	local -i retval

	# Save the buffer and the suggestion shown
	local orig_buffer="$BUFFER"
	local orig_postdisplay=
	_zsh_autosuggest_showing && orig_postdisplay="$POSTDISPLAY"

	# Clear suggestion while waiting for next one
	_zsh_autosuggest_hide

	# Original widget may modify the buffer
	_zsh_autosuggest_invoke_original_widget "$@"
	retval=$?

	emulate -L zsh +o xtrace

	# A suggestion showing now arrived while the widget read keys (zle runs
	# zle -F handlers during isearch, quoted-insert and the like): it was
	# fetched for an earlier buffer, so drop it before anything can accept it
	_zsh_autosuggest_showing && _zsh_autosuggest_hide

	# Don't fetch a new suggestion if there's more input to be read immediately
	if (( $PENDING > 0 || $KEYS_QUEUED_COUNT > 0 )); then
		# Keep the old suggestion only while the buffer is still a prefix of
		# it; restoring it after any other edit would let a queued accept
		# append stale text and run a different command
		local orig_suggestion="$orig_buffer$orig_postdisplay"
		if [[ -n "$orig_postdisplay" && "$orig_suggestion" = "$BUFFER"* ]]; then
			_zsh_autosuggest_show "${orig_suggestion:${#BUFFER}}"
		fi
		return $retval
	fi

	# Optimize if manually typing in the suggestion or if buffer hasn't changed
	# (but fetch once it is typed to its end with ZSH_AUTOSUGGEST_COMMON_PREFIX:
	# it may have been the shared part of longer matches)
	if [[ "$BUFFER" = "$orig_buffer"* && "$orig_postdisplay" = "${BUFFER:${#orig_buffer}}"* ]] &&
		! (( ${+ZSH_AUTOSUGGEST_COMMON_PREFIX} && ${#orig_postdisplay} && ${#BUFFER} - ${#orig_buffer} == ${#orig_postdisplay} )); then
		_zsh_autosuggest_show "${orig_postdisplay:$((${#BUFFER} - ${#orig_buffer}))}"
		return $retval
	fi

	# Bail out if suggestions are disabled
	if (( ${+_ZSH_AUTOSUGGEST_DISABLED} )); then
		return $retval
	fi

	# zle resets its kill state when an async suggestion is delivered, so a
	# kill that fetched one would make the next kill start a new cut buffer
	# entry. After a kill, wait for the next widget that is not a kill.
	# (Drop a request a widget before the kill made, for the same reason.)
	if (( ${+_zsh_autosuggest_kill_widget} && ${+ZSH_AUTOSUGGEST_USE_ASYNC} )); then
		_zsh_autosuggest_async_cancel
		return $retval
	fi

	# Get a new suggestion if the buffer is not empty after modification
	# (or ZSH_AUTOSUGGEST_EMPTY_BUFFER is set), and within the size limits
	if (( ${#BUFFER} > 0 || ${+ZSH_AUTOSUGGEST_EMPTY_BUFFER} )); then
		if _zsh_autosuggest_fetchable; then
			_zsh_autosuggest_fetch
		else
			# Outside them, also drop a request made for an earlier buffer
			(( ${+ZSH_AUTOSUGGEST_USE_ASYNC} )) && _zsh_autosuggest_async_cancel
		fi
	fi

	return $retval
}

# Fetch a new suggestion based on what's currently in the buffer
_zsh_autosuggest_fetch() {
	emulate -L zsh +o xtrace

	# A leading space keeps a command out of history (HIST_IGNORE_SPACE):
	# suggest nothing for such a line
	# (and drop a request still running for the line before)
	if [[ "$BUFFER" == [[:space:]]* ]]; then
		(( ${+ZSH_AUTOSUGGEST_USE_ASYNC} )) && _zsh_autosuggest_async_cancel
		_zsh_autosuggest_suggest ""
		return
	fi

	_zsh_autosuggest_warn_unknown_strategies

	if (( ${+ZSH_AUTOSUGGEST_USE_ASYNC} )); then
		_zsh_autosuggest_async_request "$BUFFER"
	else
		local suggestion suggestion_strategy
		_zsh_autosuggest_fetch_suggestion "$BUFFER"
		_zsh_autosuggest_suggest "$suggestion" "$suggestion_strategy"
	fi
}

# Offer a suggestion
_zsh_autosuggest_suggest() {
	emulate -L zsh +o xtrace

	local suggestion="$1"

	# The suggestion may be for an older buffer (an async response) or differ
	# from the buffer in case (ZSH_AUTOSUGGEST_CASE_INSENSITIVE); accepting the
	# whole of it gives the line as the suggestion has it
	if [[ -n "$suggestion" ]] && (( ${#BUFFER} || ${+ZSH_AUTOSUGGEST_EMPTY_BUFFER} )) && _zsh_autosuggest_starts_with "$suggestion" "$BUFFER"; then
		_zsh_autosuggest_show "${suggestion:${#BUFFER}}"
		typeset -g _ZSH_AUTOSUGGEST_FULL="$suggestion"
		# The strategy that gave it, for ZSH_AUTOSUGGEST_HIGHLIGHT_STYLES. Set
		# only here: the widgets that hide and show the same suggestion again
		# (typing into it, partial accept) keep it.
		typeset -g _ZSH_AUTOSUGGEST_SHOWN_STRATEGY="${2-}"
	else
		_zsh_autosuggest_hide
		typeset -g _ZSH_AUTOSUGGEST_SHOWN_STRATEGY=
	fi

	# An async response is delivered by a widget of its own, which ends the
	# yank that yank-pop must follow: after a yank, carry its flag over
	if (( ${+_zsh_autosuggest_async_delivery} )) && [[ -n ${LASTWIDGET-} ]] &&
		(( ${+_ZSH_AUTOSUGGEST_YANK_FLAGS[$LASTWIDGET]} )); then
		zle -f ${_ZSH_AUTOSUGGEST_YANK_FLAG:-yankbefore}
	fi
}

# After the whole suggestion was added to the buffer: take the line as the
# suggestion had it, which differs only in case
_zsh_autosuggest_full_line() {
	emulate -L zsh +o xtrace

	if [[ -n "${_ZSH_AUTOSUGGEST_FULL-}" && "$BUFFER" != "$_ZSH_AUTOSUGGEST_FULL" && \
		"${(L)BUFFER}" == "${(L)_ZSH_AUTOSUGGEST_FULL}" ]]; then
		BUFFER="$_ZSH_AUTOSUGGEST_FULL"
	fi
}

# Step through the history matches for the typed text (autosuggest-next,
# autosuggest-previous): most recent first, each once, starting from the
# suggestion shown. A changed buffer or a newly fetched suggestion starts over.
_zsh_autosuggest_cycle() {
	emulate -L zsh +o xtrace
	setopt EXTENDED_GLOB NO_EQUALS

	typeset -g _ZSH_AUTOSUGGEST_CYCLE_BUFFER
	typeset -ga _ZSH_AUTOSUGGEST_CYCLE_LIST _ZSH_AUTOSUGGEST_CYCLE_STRATEGIES
	typeset -gi _ZSH_AUTOSUGGEST_CYCLE_INDEX

	(( ${+_ZSH_AUTOSUGGEST_DISABLED} )) && return
	(( ${#BUFFER} || ${+ZSH_AUTOSUGGEST_EMPTY_BUFFER} )) || return
	[[ "$BUFFER" == [[:space:]]* ]] && return

	if [[ "$BUFFER" != "$_ZSH_AUTOSUGGEST_CYCLE_BUFFER" ]] || ! _zsh_autosuggest_showing ||
		[[ "$_ZSH_AUTOSUGGEST_FULL" != "${_ZSH_AUTOSUGGEST_CYCLE_LIST[_ZSH_AUTOSUGGEST_CYCLE_INDEX + 1]}" ]]; then
		local pattern="${(b)BUFFER}*"
		(( ${+ZSH_AUTOSUGGEST_CASE_INSENSITIVE} )) && pattern="(#i)$pattern"
		[[ -n $ZSH_AUTOSUGGEST_HISTORY_IGNORE ]] && pattern="($pattern)~($ZSH_AUTOSUGGEST_HISTORY_IGNORE)"

		# The suggestion shown first (with the strategy that gave it), then the
		# 500 most recent matches
		local -a list strategies
		local candidate
		if _zsh_autosuggest_showing; then
			list=("$_ZSH_AUTOSUGGEST_FULL")
			strategies=("${_ZSH_AUTOSUGGEST_SHOWN_STRATEGY-}")
		fi
		for candidate in "${(@)${(@v)history[(R)$~pattern]}[1,500]}"; do
			(( ${list[(Ie)$candidate]} )) && continue
			_zsh_autosuggest_usable "$candidate" || continue
			list+=("$candidate")
			strategies+=(history)
		done
		_ZSH_AUTOSUGGEST_CYCLE_LIST=("${(@)list}")
		_ZSH_AUTOSUGGEST_CYCLE_STRATEGIES=("${(@)strategies}")
		_ZSH_AUTOSUGGEST_CYCLE_BUFFER=$BUFFER

		# With nothing shown, the first step lands on the newest match (next)
		# or the oldest (previous)
		if _zsh_autosuggest_showing; then
			_ZSH_AUTOSUGGEST_CYCLE_INDEX=0
		else
			_ZSH_AUTOSUGGEST_CYCLE_INDEX=$(( $1 > 0 ? -1 : 0 ))
		fi
	fi

	local -i n=${#_ZSH_AUTOSUGGEST_CYCLE_LIST}
	(( n )) || return

	# Drop a request still running, so its response can't replace the choice
	(( ${+ZSH_AUTOSUGGEST_USE_ASYNC} )) && _zsh_autosuggest_async_cancel

	_ZSH_AUTOSUGGEST_CYCLE_INDEX=$(( (_ZSH_AUTOSUGGEST_CYCLE_INDEX + $1 + n) % n ))
	_zsh_autosuggest_suggest "${_ZSH_AUTOSUGGEST_CYCLE_LIST[_ZSH_AUTOSUGGEST_CYCLE_INDEX + 1]}" \
		"${_ZSH_AUTOSUGGEST_CYCLE_STRATEGIES[_ZSH_AUTOSUGGEST_CYCLE_INDEX + 1]}"
}

_zsh_autosuggest_next() {
	_zsh_autosuggest_cycle 1
}

_zsh_autosuggest_previous() {
	_zsh_autosuggest_cycle -1
}

# Accept the entire suggestion
_zsh_autosuggest_accept() {
	local -i retval max_cursor_pos=${#BUFFER}

	# When vicmd keymap is active, the cursor can't move all the way
	# to the end of the buffer (on an empty one it stays at 0)
	if [[ "$KEYMAP" = "vicmd" ]] && (( max_cursor_pos > 0 )); then
		max_cursor_pos=$((max_cursor_pos - 1))
	fi

	# If we're not in a valid state to accept a suggestion, just run the
	# original widget and bail out
	if (( $CURSOR != $max_cursor_pos )) || ! _zsh_autosuggest_showing; then
		_zsh_autosuggest_invoke_original_widget "$@"
		return
	fi

	# Only accept if the cursor is at the end of the buffer
	# Add the suggestion to the buffer
	BUFFER="$BUFFER$POSTDISPLAY"
	_zsh_autosuggest_full_line

	# Remove the suggestion
	_zsh_autosuggest_hide

	# Run the original widget before manually moving the cursor so that the
	# cursor movement doesn't make the widget do something unexpected
	_zsh_autosuggest_invoke_original_widget "$@"
	retval=$?

	# The original widget ran with the user's options; ours run with zsh's
	emulate -L zsh +o xtrace

	# Move the cursor to the end of the buffer
	if [[ "$KEYMAP" = "vicmd" ]] && (( ${#BUFFER} )); then
		CURSOR=$((${#BUFFER} - 1))
	else
		CURSOR=${#BUFFER}
	fi

	# What was accepted may be the shared part of longer matches
	# (ZSH_AUTOSUGGEST_COMMON_PREFIX): suggest the rest
	(( ${+ZSH_AUTOSUGGEST_COMMON_PREFIX} && ! ${+_ZSH_AUTOSUGGEST_DISABLED} )) && _zsh_autosuggest_fetchable &&
		_zsh_autosuggest_fetch

	return $retval
}

# Accept the entire suggestion and execute it
_zsh_autosuggest_execute() {
	# Only accept the shared part of longer matches (ZSH_AUTOSUGGEST_COMMON_PREFIX):
	# run as it is, it would be half a command (an open quote)
	if _zsh_autosuggest_showing && _zsh_autosuggest_shared_part; then
		_zsh_autosuggest_accept
		return
	fi

	# Add the suggestion to the buffer, and remove it
	if _zsh_autosuggest_showing; then
		BUFFER="$BUFFER$POSTDISPLAY"
		_zsh_autosuggest_full_line
		_zsh_autosuggest_hide
	fi

	# Call the original `accept-line` to handle syntax highlighting or
	# other potential custom behavior
	_zsh_autosuggest_invoke_original_widget "accept-line"
}

# True if the suggestion shown is what the history strategy's most recent
# matches share (ZSH_AUTOSUGGEST_COMMON_PREFIX), not a line of its own: told
# apart when execute asks, as an async response carries only the strategy
_zsh_autosuggest_shared_part() {
	emulate -L zsh +o xtrace

	(( ${+ZSH_AUTOSUGGEST_COMMON_PREFIX} )) || return
	[[ ${_ZSH_AUTOSUGGEST_SHOWN_STRATEGY-} == history && -n ${_ZSH_AUTOSUGGEST_FULL-} ]] || return
	[[ -z ${history[(r)${(b)_ZSH_AUTOSUGGEST_FULL}]-} ]]
}

# Partially accept the suggestion
_zsh_autosuggest_partial_accept() {
	local -i retval cursor_loc

	# Without a suggestion of ours there is nothing to accept
	if ! _zsh_autosuggest_showing; then
		_zsh_autosuggest_invoke_original_widget "$@"
		return
	fi

	# Save the buffer and suggestion so we can restore them later if needed
	local original_buffer="$BUFFER"
	local original_postdisplay="$POSTDISPLAY"

	# Temporarily accept the suggestion. Clear it while the original widget
	# runs, so a wrapped widget it calls doesn't append it a second time.
	BUFFER="$BUFFER$POSTDISPLAY"
	_zsh_autosuggest_hide

	# Original widget moves the cursor
	_zsh_autosuggest_invoke_original_widget "$@"
	retval=$?

	# The original widget ran with the user's options; ours run with zsh's
	emulate -L zsh +o xtrace

	# Normalize cursor location across vi/emacs modes
	cursor_loc=$CURSOR
	if [[ "$KEYMAP" = "vicmd" ]]; then
		cursor_loc=$((cursor_loc + 1))
	fi

	# If we've moved past the end of the original buffer
	if (( $cursor_loc > ${#original_buffer} )); then
		# Show the text right of the cursor as the suggestion
		_zsh_autosuggest_show "${BUFFER[$(($cursor_loc + 1)),${#BUFFER}]}"

		# Clip the buffer at the cursor
		BUFFER="${BUFFER[1,$cursor_loc]}"

		# The whole suggestion was accepted: it may have been the shared part
		# of longer matches (ZSH_AUTOSUGGEST_COMMON_PREFIX), so suggest the rest
		if (( ${+ZSH_AUTOSUGGEST_COMMON_PREFIX} && ! ${+_ZSH_AUTOSUGGEST_DISABLED} )) &&
			! _zsh_autosuggest_showing && _zsh_autosuggest_fetchable; then
			_zsh_autosuggest_fetch
		fi
	else
		# Restore the original buffer and suggestion
		BUFFER="$original_buffer"
		_zsh_autosuggest_show "$original_postdisplay"
	fi

	return $retval
}

() {
	# The plugin may be loaded with any options set (e.g. KSH_ARRAYS)
	emulate -L zsh +o xtrace

	typeset -ga _ZSH_AUTOSUGGEST_BUILTIN_ACTIONS

	_ZSH_AUTOSUGGEST_BUILTIN_ACTIONS=(
		clear
		fetch
		suggest
		accept
		execute
		enable
		disable
		toggle
		next
		previous
	)

	local action
	for action in $_ZSH_AUTOSUGGEST_BUILTIN_ACTIONS modify partial_accept; do
		eval "_zsh_autosuggest_widget_$action() {
			local -i retval

			_zsh_autosuggest_highlight_reset

			_zsh_autosuggest_$action \"\$@\"
			retval=\$?

			_zsh_autosuggest_highlight_apply

			zle -R

			return \$retval
		}"
	done

	for action in $_ZSH_AUTOSUGGEST_BUILTIN_ACTIONS; do
		zle -N autosuggest-$action _zsh_autosuggest_widget_$action
	done
}
