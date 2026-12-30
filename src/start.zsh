
#--------------------------------------------------------------------#
# Start                                                              #
#--------------------------------------------------------------------#

# Set REPLY to a string that changes whenever a widget is defined, removed or
# redefined, or one of the widget lists changes
_zsh_autosuggest_bind_fingerprint() {
	emulate -L zsh +o xtrace

	REPLY="${(j: :)${(@kv)widgets}}"
	REPLY+=$'\0'"$ZSH_AUTOSUGGEST_ORIGINAL_WIDGET_PREFIX"
	REPLY+=$'\0'"${(j: :)ZSH_AUTOSUGGEST_CLEAR_WIDGETS}"
	REPLY+=$'\0'"${(j: :)ZSH_AUTOSUGGEST_ACCEPT_WIDGETS}"
	REPLY+=$'\0'"${(j: :)ZSH_AUTOSUGGEST_EXECUTE_WIDGETS}"
	REPLY+=$'\0'"${(j: :)ZSH_AUTOSUGGEST_PARTIAL_ACCEPT_WIDGETS}"
	REPLY+=$'\0'"${(j: :)ZSH_AUTOSUGGEST_IGNORE_WIDGETS}"
	REPLY+=$'\0'"${(j: :)ZSH_AUTOSUGGEST_ZLE_KILL_WIDGETS}"
}

# Start the autosuggestion widgets
_zsh_autosuggest_start() {
	emulate -L zsh +o xtrace

	# By default this runs on every precmd and re-binds the widgets when they
	# or the widget lists changed since the last bind (see the fingerprint
	# above), to wrap other wrappers: highlighting breaks if our widgets are
	# wrapped by zsh-syntax-highlighting's, and changes to the widget list
	# variables take effect on the next precmd. Users who bind by hand can set
	# ZSH_AUTOSUGGEST_MANUAL_REBIND to disable it.
	if (( ${+ZSH_AUTOSUGGEST_MANUAL_REBIND} )); then
		add-zsh-hook -d precmd _zsh_autosuggest_start
	fi

	# Binding re-creates hundreds of wrappers, so skip it while no widget
	# and no widget list has changed since the last time
	local REPLY
	_zsh_autosuggest_bind_fingerprint
	[[ "$REPLY" == "$_ZSH_AUTOSUGGEST_BIND_FINGERPRINT" ]] && return

	_zsh_autosuggest_bind_widgets

	_zsh_autosuggest_bind_fingerprint
	typeset -g _ZSH_AUTOSUGGEST_BIND_FINGERPRINT="$REPLY"
}

# Remove the suggestion when a widget left unwrapped (ZSH_AUTOSUGGEST_IGNORE_WIDGETS)
# finished the line. run-help and which-command push the line and run a command
# named after the widget, so they cannot be wrapped; the suggestion would stay
# drawn after the line they run (`run-help gitatus`).
_zsh_autosuggest_line_finish() {
	emulate -L zsh +o xtrace

	# A request still running would hand its pipe to the command about to run
	# and keep running beside it; its answer would be dropped anyway
	(( ${+ZSH_AUTOSUGGEST_USE_ASYNC} )) && _zsh_autosuggest_async_cancel

	(( ${#LASTWIDGET} && ${#ZSH_AUTOSUGGEST_IGNORE_WIDGETS} )) || return 0
	_zsh_autosuggest_showing || return 0
	[[ $LASTWIDGET == (${(j:|:)~ZSH_AUTOSUGGEST_IGNORE_WIDGETS}) ]] || return 0

	_zsh_autosuggest_highlight_reset
	_zsh_autosuggest_hide
}

# With ZSH_AUTOSUGGEST_EMPTY_BUFFER, suggest at a new prompt
_zsh_autosuggest_line_init() {
	emulate -L zsh +o xtrace

	(( ${+_ZSH_AUTOSUGGEST_DISABLED} )) && return 0

	# Only at a prompt: not in vared (nor the completion strategy's vared)
	[[ $CONTEXT == start ]] || return 0

	# An empty line with ZSH_AUTOSUGGEST_EMPTY_BUFFER, or a line the prompt
	# starts with (push-line, print -z), within the size limits
	if [[ -z $BUFFER ]]; then
		(( ${+ZSH_AUTOSUGGEST_EMPTY_BUFFER} )) || return 0
	elif [[ -n "$ZSH_AUTOSUGGEST_BUFFER_MAX_SIZE" ]] && (( ${#BUFFER} > ZSH_AUTOSUGGEST_BUFFER_MAX_SIZE )); then
		return 0
	fi
	[[ -z "$ZSH_AUTOSUGGEST_BUFFER_MIN_SIZE" ]] || (( ${#BUFFER} >= ZSH_AUTOSUGGEST_BUFFER_MIN_SIZE )) || return 0

	_zsh_autosuggest_highlight_reset
	_zsh_autosuggest_fetch
	_zsh_autosuggest_highlight_apply
}

# Mark for auto-loading the functions that we use
autoload -Uz add-zsh-hook add-zle-hook-widget

# Fetch suggestions asynchronously by default
typeset -g ZSH_AUTOSUGGEST_USE_ASYNC=

# Start the autosuggestion widgets on the next precmd, and at once when
# sourced while zle is active (deferred loaders such as zsh-defer), so the
# current command line gets suggestions too
add-zsh-hook precmd _zsh_autosuggest_start
zle -N _zsh_autosuggest_line_finish

# The command recorder (directory strategy, ZSH_AUTOSUGGEST_SKIP_FAILED). Its
# precmd hook goes first, to see the command's exit status.
add-zsh-hook preexec _zsh_autosuggest_recorder_preexec
typeset -ga precmd_functions=(_zsh_autosuggest_recorder_precmd ${precmd_functions:#_zsh_autosuggest_recorder_precmd})
add-zle-hook-widget line-finish _zsh_autosuggest_line_finish
zle -N _zsh_autosuggest_line_init
add-zle-hook-widget line-init _zsh_autosuggest_line_init
if zle; then
	_zsh_autosuggest_start
fi
