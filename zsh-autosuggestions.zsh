# Fish-like fast/unobtrusive autosuggestions for zsh.
# https://github.com/njhoffman/zsh-autosuggestions
# v0.23.1
# Copyright (c) 2013 Thiago de Arruda
# Copyright (c) 2016-2021 Eric Freese
#
# Permission is hereby granted, free of charge, to any person
# obtaining a copy of this software and associated documentation
# files (the "Software"), to deal in the Software without
# restriction, including without limitation the rights to use,
# copy, modify, merge, publish, distribute, sublicense, and/or sell
# copies of the Software, and to permit persons to whom the
# Software is furnished to do so, subject to the following
# conditions:
#
# The above copyright notice and this permission notice shall be
# included in all copies or substantial portions of the Software.
#
# THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,
# EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES
# OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
# NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT
# HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY,
# WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING
# FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR
# OTHER DEALINGS IN THE SOFTWARE.

#--------------------------------------------------------------------#
# Loading Under zsh's Own Options                                    #
#--------------------------------------------------------------------#

# The user's options apply while this file is read: ERR_EXIT exits the
# shell when a command here returns nonzero, ERR_RETURN stops loading
# halfway, and IGNORE_CLOSE_BRACES, SH_GLOB or CSH_JUNKIE_QUOTES break its
# parsing. So read it again from a function that sets zsh's options, which
# are the user's again when it returns. This part has to parse and run
# under any options.
if [[ ${_ZSH_AUTOSUGGEST_LOADING-} != ${${(%):-%x}:A} ]]; then
	() {
		builtin emulate -L zsh
		typeset -g _ZSH_AUTOSUGGEST_LOADING=$1
		builtin source -- $1
		local -i loaded=$?
		builtin unset _ZSH_AUTOSUGGEST_LOADING
		return loaded
	} ${${(%):-%x}:A} || builtin return 1
	builtin return 0
fi

#--------------------------------------------------------------------#
# Version Check                                                      #
#--------------------------------------------------------------------#

autoload -Uz is-at-least

if ! is-at-least 5.8; then
	print -ru2 -- "zsh-autosuggestions: zsh 5.8 or later is required (found $ZSH_VERSION)"
	return 1
fi

#--------------------------------------------------------------------#
# Global Configuration Variables                                     #
#--------------------------------------------------------------------#

# Color to use when highlighting suggestion
# Uses format of `region_highlight`
# More info: http://zsh.sourceforge.net/Doc/Release/Zsh-Line-Editor.html#Zle-Widgets
(( ! ${+ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE} )) &&
typeset -g ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=8'

# Prefix to use when saving original versions of bound widgets
(( ! ${+ZSH_AUTOSUGGEST_ORIGINAL_WIDGET_PREFIX} )) &&
typeset -g ZSH_AUTOSUGGEST_ORIGINAL_WIDGET_PREFIX=autosuggest-orig-

# Where the command recorder keeps each command's directory and exit status
# (the directory strategy and ZSH_AUTOSUGGEST_SKIP_FAILED)
(( ! ${+ZSH_AUTOSUGGEST_RECORDER_FILE} )) &&
typeset -g ZSH_AUTOSUGGEST_RECORDER_FILE="${XDG_STATE_HOME:-$HOME/.local/state}/zsh-autosuggestions/commands"

# Strategies to use to fetch a suggestion
# Will try each strategy in order until a suggestion is returned
(( ! ${+ZSH_AUTOSUGGEST_STRATEGY} )) && {
	typeset -ga ZSH_AUTOSUGGEST_STRATEGY=(history)
}

# Widgets that clear the suggestion
(( ! ${+ZSH_AUTOSUGGEST_CLEAR_WIDGETS} )) && {
	typeset -ga ZSH_AUTOSUGGEST_CLEAR_WIDGETS=(
		history-search-forward
		history-search-backward
		history-beginning-search-forward
		history-beginning-search-backward
		history-beginning-search-forward-end
		history-beginning-search-backward-end
		history-substring-search-up
		history-substring-search-down
		up-line-or-beginning-search
		down-line-or-beginning-search
		up-line-or-history
		down-line-or-history
		accept-line
		accept-line-and-down-history
		accept-and-infer-next-history
		copy-earlier-word
	)
}

# Widgets that accept the entire suggestion
(( ! ${+ZSH_AUTOSUGGEST_ACCEPT_WIDGETS} )) && {
	typeset -ga ZSH_AUTOSUGGEST_ACCEPT_WIDGETS=(
		forward-char
		end-of-line
		vi-forward-char
		vi-end-of-line
		vi-add-eol
	)
}

# Widgets that accept the entire suggestion and execute it
(( ! ${+ZSH_AUTOSUGGEST_EXECUTE_WIDGETS} )) && {
	typeset -ga ZSH_AUTOSUGGEST_EXECUTE_WIDGETS=(
	)
}

# Widgets that accept the suggestion as far as the cursor moves
(( ! ${+ZSH_AUTOSUGGEST_PARTIAL_ACCEPT_WIDGETS} )) && {
	typeset -ga ZSH_AUTOSUGGEST_PARTIAL_ACCEPT_WIDGETS=(
		forward-word
		emacs-forward-word
		vi-forward-word
		vi-forward-word-end
		vi-forward-blank-word
		vi-forward-blank-word-end
		vi-find-next-char
		vi-find-next-char-skip
		vi-repeat-find
	)
}

# Widgets that kill text: their wrappers keep zle's kill flag, so that
# consecutive kills append to the cut buffer (globbing supported but must be
# escaped)
(( ! ${+ZSH_AUTOSUGGEST_ZLE_KILL_WIDGETS} )) && {
	typeset -ga ZSH_AUTOSUGGEST_ZLE_KILL_WIDGETS=(
		kill-\*
		backward-kill-\*
		vi-kill-\*
		copy-region-as-kill
	)
}

# Widgets that should be ignored (globbing supported but must be escaped)
(( ! ${+ZSH_AUTOSUGGEST_IGNORE_WIDGETS} )) && {
	typeset -ga ZSH_AUTOSUGGEST_IGNORE_WIDGETS=(
		orig-\*
		beep
		run-help
		set-local-history
		which-command
		zle-\*
	)
}

# Seconds the completion strategy waits for the completion system before it
# gives way to the next strategy (0, or anything not a number: no limit)
(( ! ${+ZSH_AUTOSUGGEST_COMPLETION_TIMEOUT} )) &&
typeset -g ZSH_AUTOSUGGEST_COMPLETION_TIMEOUT=0.5

# Pty name for capturing completions for completion suggestion strategy
(( ! ${+ZSH_AUTOSUGGEST_COMPLETIONS_PTY_NAME} )) &&
typeset -g ZSH_AUTOSUGGEST_COMPLETIONS_PTY_NAME=zsh_autosuggest_completion_pty

#--------------------------------------------------------------------#
# Widget Helpers                                                     #
#--------------------------------------------------------------------#

# Read the count outside arithmetic, which would expand the widget name
# in the subscript a second time (a widget named x$y would count as x)
_zsh_autosuggest_incr_bind_count() {
	typeset -gi bind_count=$(( ${_ZSH_AUTOSUGGEST_BIND_COUNTS[$1]:-0} + 1 ))
	_ZSH_AUTOSUGGEST_BIND_COUNTS[$1]=$bind_count
}

# Widgets that yank, with the zle flag each carries (yank: after the cursor,
# yankbefore: before it); yank-pop keeps the flag of the yank it follows
typeset -gA _ZSH_AUTOSUGGEST_YANK_FLAGS=(
	yank yankbefore
	yank-pop -
	vi-put-before yankbefore
	vi-put-after yank
	bracketed-paste yankbefore
)

# Bind a single widget to an autosuggest widget, saving a reference to the original widget
_zsh_autosuggest_bind_widget() {
	typeset -gA _ZSH_AUTOSUGGEST_BIND_COUNTS _ZSH_AUTOSUGGEST_ORIGINAL_WIDGETS

	local widget=$1
	local autosuggest_action=$2
	local prefix=$ZSH_AUTOSUGGEST_ORIGINAL_WIDGET_PREFIX
	local original

	local -i bind_count
	local kind=$widgets[$widget]

	# A copy (zle -A) of a wrapper, or of an autosuggest-* widget, made after
	# the first bind already behaves as one: wrapped again, it would call an
	# original saved under its own name, which there is none of. A copy of
	# a builtin's shim is wrapped as the user widget it is.
	if [[ $kind == user:_zsh_autosuggest_(bound|orig|widget)_* ]] && (( ! ${+_ZSH_AUTOSUGGEST_ORIGINAL_WIDGETS[$widget]} )); then
		[[ $kind == user:_zsh_autosuggest_orig_* ]] || return 0
		kind=user:copy
	fi

	# Save a reference to the original widget
	case $kind in
		# Already bound: keep the original saved then, under the prefix of
		# that time (a config may change the prefix after the first bind)
		user:_zsh_autosuggest_(bound|orig)_*)
			bind_count=${_ZSH_AUTOSUGGEST_BIND_COUNTS[$widget]:-0}
			original=${_ZSH_AUTOSUGGEST_ORIGINAL_WIDGETS[$widget]}
			;;

		# User-defined widget
		user:*)
			_zsh_autosuggest_incr_bind_count $widget
			zle -N $prefix$bind_count-$widget ${widgets[$widget]#*:}
			;;

		# Built-in widget
		builtin)
			_zsh_autosuggest_incr_bind_count $widget
			eval "_zsh_autosuggest_orig_${(q)widget}() { zle .${(q)widget} -- \"\$@\" }"
			zle -N $prefix$bind_count-$widget _zsh_autosuggest_orig_$widget
			;;

		# Completion widget
		completion:*)
			_zsh_autosuggest_incr_bind_count $widget
			# completion:BUILTIN:FUNCTION; split without eval, which joined
			# the two words with $IFS (#825)
			local -a completion_widget=("${(@s.:.)widgets[$widget]}")
			zle -C $prefix$bind_count-$widget $completion_widget[2] $completion_widget[3]
			;;
	esac

	if [[ -z $original ]]; then
		original=$prefix$bind_count-$widget
		_ZSH_AUTOSUGGEST_ORIGINAL_WIDGETS[$widget]=$original
	fi

	# Pass the original widget's name explicitly into the autosuggest
	# function. Use this passed in widget name to call the original
	# widget instead of relying on the $WIDGET variable being set
	# correctly. $WIDGET cannot be trusted because other plugins call
	# zle without the `-w` flag (e.g. `zle self-insert` instead of
	# `zle self-insert -w`).
	#
	# zle appends consecutive kills to the cut buffer only when the previous
	# widget carried the kill flag, and the wrapper is a user widget that
	# doesn't, so set it again on the wrappers of kill widgets.
	#
	# A builtin widget that fails (a search with no match) only beeps, but
	# zsh exits under ERR_EXIT when a user widget, as the wrappers are,
	# returns nonzero, and a failing zle call in them skips the rest under
	# ERR_RETURN. Both are off while the wrapper runs, and an EXIT trap of the
	# function sets them again after zsh has checked its status (not
	# LOCAL_OPTIONS, which would also undo the options a user's widget sets).
	local errs_off='local _zsh_autosuggest_errs=
			[[ -o ERR_EXIT ]] && _zsh_autosuggest_errs+=" ERR_EXIT"
			[[ -o ERR_RETURN ]] && _zsh_autosuggest_errs+=" ERR_RETURN"
			if [[ -n $_zsh_autosuggest_errs ]]; then
				builtin setopt NO_ERR_EXIT NO_ERR_RETURN
				builtin trap "builtin setopt$_zsh_autosuggest_errs" EXIT
			fi'
	if [[ -n $ZSH_AUTOSUGGEST_ZLE_KILL_WIDGETS && $widget == (${(j:|:)~ZSH_AUTOSUGGEST_ZLE_KILL_WIDGETS}) ]]; then
		eval "_zsh_autosuggest_bound_${bind_count}_${(q)widget}() {
			$errs_off
			local _zsh_autosuggest_kill_widget
			_zsh_autosuggest_widget_$autosuggest_action ${(q)original} \"\$@\"
			local -i retval=\$?
			zle -f kill
			return retval
		}"
	elif (( ${+_ZSH_AUTOSUGGEST_YANK_FLAGS[$widget]} )); then
		# The same for yank-pop, which works only right after a yank: set the
		# yank flag again on the wrappers of yanks (only when they yanked), and
		# on yank-pop's the flag of the yank it follows
		eval "_zsh_autosuggest_bound_${bind_count}_${(q)widget}() {
			$errs_off
			local _zsh_autosuggest_yank_widget
			_zsh_autosuggest_widget_$autosuggest_action ${(q)original} \"\$@\"
			local -i retval=\$?
			if (( ! retval )); then
				${${_ZSH_AUTOSUGGEST_YANK_FLAGS[$widget]:#-}:+typeset -g _ZSH_AUTOSUGGEST_YANK_FLAG=${_ZSH_AUTOSUGGEST_YANK_FLAGS[$widget]}}
				zle -f \${_ZSH_AUTOSUGGEST_YANK_FLAG:-yankbefore}
			fi
			return retval
		}"
	else
		eval "_zsh_autosuggest_bound_${bind_count}_${(q)widget}() {
			$errs_off
			_zsh_autosuggest_widget_$autosuggest_action ${(q)original} \"\$@\"
		}"
	fi

	# Create the bound widget
	zle -N -- $widget _zsh_autosuggest_bound_${bind_count}_$widget
}

# Map all configured widgets to the right autosuggest widgets
_zsh_autosuggest_bind_widgets() {
	emulate -L zsh +o xtrace

	local widget
	local -a ignore_widgets all_widgets listed_widgets bind_widgets

	ignore_widgets=(
		.\*
		_\*
		${_ZSH_AUTOSUGGEST_BUILTIN_ACTIONS/#/autosuggest-}
		$ZSH_AUTOSUGGEST_ORIGINAL_WIDGET_PREFIX\*
		$ZSH_AUTOSUGGEST_IGNORE_WIDGETS
	)

	all_widgets=(${(f)"$(builtin zle -la)"})
	bind_widgets=(${all_widgets:#${(j:|:)~ignore_widgets}})

	# Widgets whose names start with `_` (completion helpers, other plugins'
	# internals) are ignored as a group, except those listed in one of the
	# action arrays that exist and are not in the user's ignore list
	listed_widgets=(
		$ZSH_AUTOSUGGEST_CLEAR_WIDGETS
		$ZSH_AUTOSUGGEST_ACCEPT_WIDGETS
		$ZSH_AUTOSUGGEST_EXECUTE_WIDGETS
		$ZSH_AUTOSUGGEST_PARTIAL_ACCEPT_WIDGETS
	)
	listed_widgets=(${(M)${listed_widgets:*all_widgets}:#_*})
	if (( ${#ZSH_AUTOSUGGEST_IGNORE_WIDGETS} )); then
		listed_widgets=(${listed_widgets:#${(j:|:)~ZSH_AUTOSUGGEST_IGNORE_WIDGETS}})
	fi
	bind_widgets+=(${(u)listed_widgets})

	# Never wrap a saved original, also one saved under an earlier prefix
	typeset -gA _ZSH_AUTOSUGGEST_ORIGINAL_WIDGETS
	local -a originals=(${(v)_ZSH_AUTOSUGGEST_ORIGINAL_WIDGETS})
	bind_widgets=(${bind_widgets:|originals})

	# Bind every widget we might want to bind appropriately
	for widget in $bind_widgets; do
		if [[ -n ${ZSH_AUTOSUGGEST_CLEAR_WIDGETS[(r)$widget]} ]]; then
			_zsh_autosuggest_bind_widget $widget clear
		elif [[ -n ${ZSH_AUTOSUGGEST_ACCEPT_WIDGETS[(r)$widget]} ]]; then
			_zsh_autosuggest_bind_widget $widget accept
		elif [[ -n ${ZSH_AUTOSUGGEST_EXECUTE_WIDGETS[(r)$widget]} ]]; then
			_zsh_autosuggest_bind_widget $widget execute
		elif [[ -n ${ZSH_AUTOSUGGEST_PARTIAL_ACCEPT_WIDGETS[(r)$widget]} ]]; then
			_zsh_autosuggest_bind_widget $widget partial_accept
		else
			# Assume any unspecified widget might modify the buffer
			_zsh_autosuggest_bind_widget $widget modify
		fi
	done
}

# Given the name of an original widget and args, invoke it, if it exists
_zsh_autosuggest_invoke_original_widget() {
	# Do nothing unless called with at least one arg
	(( $# )) || return 0

	local original_widget_name="$1"

	shift

	# ^D on an empty line with IGNORE_EOF: zsh warns instead of running the
	# widget only when a builtin or completion widget is bound to the key, not
	# a user widget like our wrappers (#139). Answer as zsh would for one.
	if [[ $KEYS == $'\C-d' && -z $BUFFER && $CONTEXT == start && -o IGNORE_EOF ]] &&
		[[ ${widgets[$original_widget_name]-} == (user:_zsh_autosuggest_orig_*|completion:*) ]]; then
		if [[ -o LOGIN ]]; then
			zle -M "zsh: use 'logout' to logout."
		else
			zle -M "zsh: use 'exit' to exit."
		fi
		return 1
	fi

	if (( ${+widgets[$original_widget_name]} )); then
		zle $original_widget_name -- "$@"
	fi
}

#--------------------------------------------------------------------#
# Highlighting                                                       #
#--------------------------------------------------------------------#

# zsh 5.9 rewrites region_highlight entries as they are stored (`fg=1`
# reads back as `fg=red`), so an entry can't be found again by its text.
# Tag ours with a memo there and remove by the tag; zsh 5.8 has no memo
# and stores entries as given, so the text still matches.
is-at-least 5.9 && typeset -g _ZSH_AUTOSUGGEST_HIGHLIGHT_MEMO=zsh-autosuggestions

# zle's -f nolast (zsh 5.9 and later), checked once here rather than on each
# async response
if is-at-least 5.9; then
	typeset -ga _ZSH_AUTOSUGGEST_ZLE_NOLAST=(-f nolast)
else
	typeset -ga _ZSH_AUTOSUGGEST_ZLE_NOLAST=()
fi

# If there was a highlight, remove it
_zsh_autosuggest_highlight_reset() {
	emulate -L zsh +o xtrace

	typeset -g _ZSH_AUTOSUGGEST_LAST_HIGHLIGHT

	if [[ -n "$_ZSH_AUTOSUGGEST_LAST_HIGHLIGHT" ]]; then
		if [[ -n "$_ZSH_AUTOSUGGEST_HIGHLIGHT_MEMO" ]]; then
			region_highlight=("${(@)region_highlight:#* memo=$_ZSH_AUTOSUGGEST_HIGHLIGHT_MEMO}")
		else
			region_highlight=("${(@)region_highlight:#$_ZSH_AUTOSUGGEST_LAST_HIGHLIGHT}")
		fi
		unset _ZSH_AUTOSUGGEST_LAST_HIGHLIGHT
	fi
}

# If there's a suggestion, highlight it
_zsh_autosuggest_highlight_apply() {
	emulate -L zsh +o xtrace

	typeset -g _ZSH_AUTOSUGGEST_LAST_HIGHLIGHT

	if _zsh_autosuggest_showing; then
		# The style for the strategy that gave the suggestion, if one is set
		local style=$ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE
		if [[ -n "${_ZSH_AUTOSUGGEST_SHOWN_STRATEGY-}" && ${(t)ZSH_AUTOSUGGEST_HIGHLIGHT_STYLES} == association* ]] &&
			(( ${+ZSH_AUTOSUGGEST_HIGHLIGHT_STYLES[$_ZSH_AUTOSUGGEST_SHOWN_STRATEGY]} )); then
			style=${ZSH_AUTOSUGGEST_HIGHLIGHT_STYLES[$_ZSH_AUTOSUGGEST_SHOWN_STRATEGY]}
		fi
		typeset -g _ZSH_AUTOSUGGEST_LAST_HIGHLIGHT="${#BUFFER} $((${#BUFFER} + ${#POSTDISPLAY})) $style"
		if [[ -n "$_ZSH_AUTOSUGGEST_HIGHLIGHT_MEMO" ]]; then
			_ZSH_AUTOSUGGEST_LAST_HIGHLIGHT+=" memo=$_ZSH_AUTOSUGGEST_HIGHLIGHT_MEMO"
		fi
		region_highlight+=("$_ZSH_AUTOSUGGEST_LAST_HIGHLIGHT")
	else
		unset _ZSH_AUTOSUGGEST_LAST_HIGHLIGHT
	fi
}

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

#--------------------------------------------------------------------#
# Command Recorder                                                   #
#--------------------------------------------------------------------#
# Records each command with its directory and exit status, for the
# `directory` strategy and ZSH_AUTOSUGGEST_SKIP_FAILED. One line per
# command in ZSH_AUTOSUGGEST_RECORDER_FILE: STATUS<TAB>DIR<TAB>COMMAND,
# newlines (and tabs in DIR) stored as \x1e. The lines are kept in
# memory, oldest first, with a map from each command to the status of its
# newest run; each prompt reads only the lines added since the last one.

# The separator newlines are stored as
typeset -g _ZSH_AUTOSUGGEST_RS=$'\x1e'

# True if something uses the records: the `directory` strategy (in
# ZSH_AUTOSUGGEST_STRATEGY or ZSH_AUTOSUGGEST_COMMAND_STRATEGIES) or
# ZSH_AUTOSUGGEST_SKIP_FAILED
_zsh_autosuggest_recorder_wanted() {
	(( ${+ZSH_AUTOSUGGEST_SKIP_FAILED} )) && return 0
	local -a used
	used=(${=ZSH_AUTOSUGGEST_STRATEGY})
	if [[ ${(t)ZSH_AUTOSUGGEST_COMMAND_STRATEGIES-} == association* ]]; then
		used+=(${=${(v)ZSH_AUTOSUGGEST_COMMAND_STRATEGIES}})
	fi
	(( ${used[(I)directory]} ))
}

# REPLY: $1 as it is stored (newlines and tabs as \x1e for a directory,
# newlines only for a command, $2 = dir)
_zsh_autosuggest_recorder_encode() {
	typeset -g REPLY=${1//$'\n'/$_ZSH_AUTOSUGGEST_RS}
	[[ -n $2 ]] && typeset -g REPLY=${REPLY//$'\t'/$_ZSH_AUTOSUGGEST_RS}
	return 0
}

# Bring the records in memory up to date with the file: read only what was
# appended since the last read (by this shell or another), or all of it when
# the file was replaced or shrank. Trims the file to the newest
# ZSH_AUTOSUGGEST_RECORDER_SIZE lines when it has grown past twice that.
# Needs zsh/system (sysread, sysseek); without it there are no records.
_zsh_autosuggest_recorder_sync() {
	emulate -L zsh +o xtrace
	# Count bytes, not characters, for the file offset
	setopt NO_MULTIBYTE

	typeset -ga _ZSH_AUTOSUGGEST_RECORDS
	typeset -gA _ZSH_AUTOSUGGEST_RECORDER_STATUS
	typeset -gi _ZSH_AUTOSUGGEST_RECORDER_INDEXED
	typeset -g _ZSH_AUTOSUGGEST_RECORDER_INODE
	typeset -gi _ZSH_AUTOSUGGEST_RECORDER_OFFSET
	local file=$ZSH_AUTOSUGGEST_RECORDER_FILE

	local -A st
	if ! zmodload zsh/system 2>/dev/null || ! zmodload -F zsh/stat b:zstat 2>/dev/null ||
		! zstat -H st -- "$file" 2>/dev/null; then
		_ZSH_AUTOSUGGEST_RECORDS=() _ZSH_AUTOSUGGEST_RECORDER_STATUS=() _ZSH_AUTOSUGGEST_RECORDER_INDEXED=0
		_ZSH_AUTOSUGGEST_RECORDER_INODE= _ZSH_AUTOSUGGEST_RECORDER_OFFSET=0
		return 0
	fi

	if [[ ${st[inode]} != "$_ZSH_AUTOSUGGEST_RECORDER_INODE" ]] ||
		(( st[size] < _ZSH_AUTOSUGGEST_RECORDER_OFFSET )); then
		_ZSH_AUTOSUGGEST_RECORDS=() _ZSH_AUTOSUGGEST_RECORDER_STATUS=() _ZSH_AUTOSUGGEST_RECORDER_INDEXED=0
		_ZSH_AUTOSUGGEST_RECORDER_INODE=${st[inode]} _ZSH_AUTOSUGGEST_RECORDER_OFFSET=0
	fi
	(( st[size] > _ZSH_AUTOSUGGEST_RECORDER_OFFSET )) || return 0

	local -i fd
	local data= chunk
	{ builtin exec {fd}<$file; } 2>/dev/null || return 0
	sysseek -u $fd $_ZSH_AUTOSUGGEST_RECORDER_OFFSET &&
		while sysread -i $fd chunk; do
			data+=$chunk
		done
	builtin exec {fd}<&-

	# Only whole lines: another shell may be writing the last one, which
	# then stays for the next read (it is empty when the data ends in a
	# newline). Patterns over the whole string would be quadratic.
	local -a lines
	lines=("${(@f)data}")
	(( _ZSH_AUTOSUGGEST_RECORDER_OFFSET += ${#data} - ${#lines[-1]} ))
	lines[-1]=()

	local tab=$'\t'
	_ZSH_AUTOSUGGEST_RECORDS+=("${(@M)lines:#<->${tab}*${tab}*}")

	local -i size=10000
	[[ $ZSH_AUTOSUGGEST_RECORDER_SIZE == <1-> ]] && size=$ZSH_AUTOSUGGEST_RECORDER_SIZE
	(( ${#_ZSH_AUTOSUGGEST_RECORDS} > 2 * size )) || return 0

	# Write the trimmed file beside it and move it into place, so other
	# shells see either file whole (and a new inode tells them to reload)
	_ZSH_AUTOSUGGEST_RECORDS=("${(@)_ZSH_AUTOSUGGEST_RECORDS[-size,-1]}")
	_ZSH_AUTOSUGGEST_RECORDER_STATUS=() _ZSH_AUTOSUGGEST_RECORDER_INDEXED=0
	local tmp=$file.$$.tmp
	builtin print -rl -- "${(@)_ZSH_AUTOSUGGEST_RECORDS}" >| $tmp 2>/dev/null &&
		{ zmodload -F zsh/files b:zf_mv 2>/dev/null && zf_mv -f -- $tmp $file 2>/dev/null ||
			command mv -f -- $tmp $file 2>/dev/null; } &&
		zstat -H st -- "$file" 2>/dev/null &&
		_ZSH_AUTOSUGGEST_RECORDER_INODE=${st[inode]} _ZSH_AUTOSUGGEST_RECORDER_OFFSET=${st[size]}
	return 0
}

# A command is written to the file only once the next one shows that
# history kept it: zsh decides after preexec (a zshaddhistory hook,
# HIST_NO_STORE), and a line it refused keeps its event in $history until
# the next command takes that event over. Until then the command is held in
# memory, where the directory strategy and ZSH_AUTOSUGGEST_SKIP_FAILED see it.

# Write the held command, if history kept it: a later command got a new
# event and the held one's event still holds the line (that also tells a
# refused line from one that other shells' lines moved past, with
# SHARE_HISTORY). The same line again (HIST_IGNORE_DUPS keeps one event for
# both) replaces it. A command still held when the shell exits is dropped.
_zsh_autosuggest_recorder_release() {
	[[ -n ${_ZSH_AUTOSUGGEST_RECORDER_HELD-} ]] || return 0

	if (( HISTCMD > _ZSH_AUTOSUGGEST_RECORDER_HELD_EVENT )) &&
		[[ ${history[$_ZSH_AUTOSUGGEST_RECORDER_HELD_EVENT]-} == "$_ZSH_AUTOSUGGEST_RECORDER_HELD_LINE" ]]; then
		local file=$ZSH_AUTOSUGGEST_RECORDER_FILE
		if [[ ! -d ${file:h} ]]; then
			zmodload -F zsh/files b:zf_mkdir 2>/dev/null && zf_mkdir -p -- ${file:h} 2>/dev/null ||
				command mkdir -p -- ${file:h} 2>/dev/null
		fi
		builtin print -r -- "$_ZSH_AUTOSUGGEST_RECORDER_HELD" >> $file 2>/dev/null
	fi
	typeset -g _ZSH_AUTOSUGGEST_RECORDER_HELD=
	return 0
}

# Remember the command about to run and where (preexec)
_zsh_autosuggest_recorder_preexec() {
	emulate -L zsh +o xtrace
	setopt EXTENDED_GLOB NO_EQUALS
	local REPLY

	typeset -g _ZSH_AUTOSUGGEST_RECORDER_PENDING=

	_zsh_autosuggest_recorder_release

	# Only while the shell keeps a history file (so not in shells that keep
	# none, such as test shells), and only commands history would keep: not
	# one with a leading space, nor one zsh's HISTORY_IGNORE keeps out of the
	# history file (the rest is known once the next command runs)
	[[ -n $HISTFILE && -n $1 && $1 != [[:space:]]* ]] || return 0
	[[ -n ${HISTORY_IGNORE-} && ${1%$'\n'} == ${~HISTORY_IGNORE} ]] && return 0
	_zsh_autosuggest_recorder_wanted || return 0

	local dir cmd
	_zsh_autosuggest_recorder_encode "$PWD" dir; dir=$REPLY
	_zsh_autosuggest_recorder_encode "${1%$'\n'}"; cmd=$REPLY
	_ZSH_AUTOSUGGEST_RECORDER_PENDING="$dir"$'\t'"$cmd"
	typeset -g _ZSH_AUTOSUGGEST_RECORDER_PENDING_EVENT=$HISTCMD _ZSH_AUTOSUGGEST_RECORDER_PENDING_LINE=${1%$'\n'}
}

# Hold the command that just ran with its status (see above), then read what
# this and other shells have added since (precmd, first)
_zsh_autosuggest_recorder_precmd() {
	local -i exit_status=$?

	emulate -L zsh +o xtrace

	(( ${+_ZSH_AUTOSUGGEST_RECORDER_OFFSET} )) || {
		_zsh_autosuggest_recorder_wanted && [[ -n $HISTFILE ]] || return 0
	}

	if [[ -n ${_ZSH_AUTOSUGGEST_RECORDER_PENDING-} ]]; then
		typeset -g _ZSH_AUTOSUGGEST_RECORDER_HELD="$exit_status"$'\t'"$_ZSH_AUTOSUGGEST_RECORDER_PENDING"
		typeset -g _ZSH_AUTOSUGGEST_RECORDER_HELD_EVENT=$_ZSH_AUTOSUGGEST_RECORDER_PENDING_EVENT
		typeset -g _ZSH_AUTOSUGGEST_RECORDER_HELD_LINE=$_ZSH_AUTOSUGGEST_RECORDER_PENDING_LINE
		_ZSH_AUTOSUGGEST_RECORDER_PENDING=
	fi

	_zsh_autosuggest_recorder_sync
}

# True if the last recorded run of command $1 failed
_zsh_autosuggest_recorder_failed() {
	emulate -L zsh +o xtrace

	# Add the records read since the last lookup to the map from each
	# command (as stored) to the status of its newest run
	# (${+array} in an arithmetic expression costs as much as copying it)
	if (( _ZSH_AUTOSUGGEST_RECORDER_INDEXED < $#_ZSH_AUTOSUGGEST_RECORDS )); then
		local tab=$'\t'
		local -a new cmds statuses
		new=("${(@)_ZSH_AUTOSUGGEST_RECORDS[_ZSH_AUTOSUGGEST_RECORDER_INDEXED+1,-1]}")
		cmds=("${(@)${(@)new#*${tab}}#*${tab}}")
		statuses=("${(@)new%%${tab}*}")
		_ZSH_AUTOSUGGEST_RECORDER_STATUS+=("${(@)cmds:^statuses}")
		_ZSH_AUTOSUGGEST_RECORDER_INDEXED=${#_ZSH_AUTOSUGGEST_RECORDS}
	fi

	local REPLY
	_zsh_autosuggest_recorder_encode "$1"
	local exit_status=${_ZSH_AUTOSUGGEST_RECORDER_STATUS[$REPLY]-}

	# The command held in memory is newer than every record
	local held=${_ZSH_AUTOSUGGEST_RECORDER_HELD-} tab=$'\t'
	[[ -n $held && ${held#*$tab*$tab} == "$REPLY" ]] && exit_status=${held%%$tab*}
	[[ -n $exit_status && $exit_status != 0 ]]
}

#--------------------------------------------------------------------#
# Completion Suggestion Strategy                                     #
#--------------------------------------------------------------------#
# Fetches a suggestion from the completion engine
#

_zsh_autosuggest_capture_postcompletion() {
	# Insert the first completion into the buffer; with
	# ZSH_AUTOSUGGEST_COMPLETION_UNAMBIGUOUS and several, only what they share
	if (( ${+ZSH_AUTOSUGGEST_COMPLETION_UNAMBIGUOUS} && compstate[nmatches] > 1 )); then
		compstate[insert]=unambiguous
	else
		compstate[insert]=1
	fi

	# Don't list completions
	unset 'compstate[list]'
}

_zsh_autosuggest_capture_completion_widget() {
	# Add a post-completion hook to be called after all completions have been
	# gathered. The hook can modify compstate to affect what is done with the
	# gathered completions.
	local -a +h comppostfuncs
	comppostfuncs=(_zsh_autosuggest_capture_postcompletion)

	# Only capture completions at the end of the buffer
	CURSOR=${#BUFFER}

	# Complete with a widget of our own (see _zsh_autosuggest_capture_setup):
	# not wrapped by this plugin, so it doesn't recursively fetch suggestions
	zle _zsh_autosuggest_complete_word

	# The completion has been added, print the buffer as the suggestion.
	# Quoted with (q+), it holds no raw newline or other control character
	# the pty could translate on output (onlcr turns \n into \r\n).
	builtin print -rn -- $'\0'"${(q+)BUFFER}"$'\0'
}

# Named with a leading underscore so binding never wraps it (a wrapped one
# could start a fetch inside the completion pty)
zle -N _zsh_autosuggest_capture_completion _zsh_autosuggest_capture_completion_widget

_zsh_autosuggest_capture_setup() {
	# Try to avoid any suggestions that wouldn't match the prefix
	zstyle ':completion:*' matcher-list ''
	zstyle ':completion:*' path-completion false
	zstyle ':completion:*' max-errors 0 not-numeric

	# Our own completion widget. The one compinit makes
	# (completion:.complete-word:_main_complete) is gone when a plugin such as
	# zsh-autocomplete redefines complete-word, and that one may list or menu.
	zle -C _zsh_autosuggest_complete_word .complete-word _main_complete

	bindkey '^I' _zsh_autosuggest_capture_completion
}

_zsh_autosuggest_capture_completion_sync() {
	_zsh_autosuggest_capture_setup

	zle _zsh_autosuggest_capture_completion
}

_zsh_autosuggest_capture_completion_async() {
	_zsh_autosuggest_capture_setup

	# Make vared completion work as if for a normal command line
	# https://stackoverflow.com/a/7057118/154703
	autoload +X _complete
	functions[_original_complete]=$functions[_complete]
	function _complete() {
		unset 'compstate[vared]'
		_original_complete "$@"
	}

	# Open zle with buffer set so we can capture completions for it
	vared 1
}

_zsh_autosuggest_strategy_completion() {
	# Reset options to defaults and enable LOCAL_OPTIONS
	emulate -L zsh +o xtrace

	# Enable extended glob for completion ignore pattern
	setopt EXTENDED_GLOB NO_EQUALS

	typeset -g suggestion
	local line REPLY

	# Nothing to complete on an empty line (ZSH_AUTOSUGGEST_EMPTY_BUFFER)
	[[ -n "$1" ]] || return

	# Exit if we don't have completions
	whence compdef >/dev/null || return

	# Exit if we don't have zpty
	zmodload zsh/zpty 2>/dev/null || return

	# Exit if our search string matches the ignore pattern
	[[ -n "$ZSH_AUTOSUGGEST_COMPLETION_IGNORE" ]] && [[ "$1" == $~ZSH_AUTOSUGGEST_COMPLETION_IGNORE ]] && return

	# Zle will be inactive if we are in async mode
	if zle; then
		zpty $ZSH_AUTOSUGGEST_COMPLETIONS_PTY_NAME _zsh_autosuggest_capture_completion_sync
	else
		zpty $ZSH_AUTOSUGGEST_COMPLETIONS_PTY_NAME _zsh_autosuggest_capture_completion_async "\$1"
		# -n: send only the tab; a trailing newline would run whatever the
		# user bound to ^J in the pty's shell (#814)
		zpty -wn $ZSH_AUTOSUGGEST_COMPLETIONS_PTY_NAME $'\t'
	fi

	{
		# The completion result is surrounded by null bytes, so read the
		# content between the first two null bytes: within
		# ZSH_AUTOSUGGEST_COMPLETION_TIMEOUT seconds, polling (zpty -r alone
		# has no time limit), or for as long as it takes
		local timeout=$ZSH_AUTOSUGGEST_COMPLETION_TIMEOUT
		if [[ $timeout == ([0-9]##(.[0-9]#|)|.[0-9]##) ]] && (( timeout > 0 )) &&
			zmodload zsh/datetime zsh/zselect 2>/dev/null; then
			local chunk
			local -i read_status
			local -F deadline=$(( EPOCHREALTIME + timeout ))
			line=
			while [[ $line != *$'\0'*$'\0'* ]] && (( EPOCHREALTIME < deadline )); do
				chunk=
				zpty -rt $ZSH_AUTOSUGGEST_COMPLETIONS_PTY_NAME chunk '*'$'\0''*'$'\0'
				read_status=$?
				line+=$chunk
				(( read_status == 2 )) && break
				(( read_status )) && zselect -t 1
			done
		else
			zpty -r $ZSH_AUTOSUGGEST_COMPLETIONS_PTY_NAME line '*'$'\0''*'$'\0'
		fi

		# Extract the suggestion from between the null bytes and unquote it
		# (none when the time ran out first)
		if [[ $line == *$'\0'*$'\0'* ]]; then
			suggestion="${(Q)${(@0)line}[2]}"
		else
			suggestion=
		fi

		# A completion that adds nothing is no suggestion, so the next
		# strategy gets a chance
		[[ "$suggestion" == "$1" ]] && suggestion=
	} always {
		# Destroy the pty
		zpty -d $ZSH_AUTOSUGGEST_COMPLETIONS_PTY_NAME
	}
}

#--------------------------------------------------------------------#
# Directory Suggestion Strategy                                      #
#--------------------------------------------------------------------#
# Suggests the most recent command matching the prefix that was run in
# the current directory, else in a directory below it, from the
# command recorder (src/recorder.zsh). Gives nothing for commands run
# before the recorder was in use.

_zsh_autosuggest_strategy_directory() {
	# Reset options to defaults and enable LOCAL_OPTIONS
	emulate -L zsh +o xtrace

	# Enable the (x~y) and # glob operators
	setopt EXTENDED_GLOB NO_EQUALS

	typeset -g suggestion=

	local held=${_ZSH_AUTOSUGGEST_RECORDER_HELD-}
	(( ${#_ZSH_AUTOSUGGEST_RECORDS} )) || [[ -n $held ]] || return

	local tab=$'\t' dir prefix
	_zsh_autosuggest_recorder_encode "$PWD" dir; dir=${(b)REPLY}
	_zsh_autosuggest_recorder_encode "$1"; prefix="${(b)REPLY}*"
	(( ${+ZSH_AUTOSUGGEST_CASE_INSENSITIVE} )) && prefix="(#i)$prefix"

	# This directory, then those below it
	local -a places
	places=("$dir" "${dir%/}/[^$tab]##")

	local place pattern cmd
	local -i i tries n=${#_ZSH_AUTOSUGGEST_RECORDS}
	for place in $places; do
		pattern="<->$tab$place$tab$prefix"

		# The command that just ran, not written to the file yet (see the
		# recorder), is the newest
		if [[ -n $held && $held == $~pattern ]]; then
			cmd=${held#*$tab*$tab}
			cmd=${cmd//$_ZSH_AUTOSUGGEST_RS/$'\n'}
			if ! [[ -n $ZSH_AUTOSUGGEST_HISTORY_IGNORE && $cmd == $~ZSH_AUTOSUGGEST_HISTORY_IGNORE ]] &&
				_zsh_autosuggest_usable "$cmd"; then
				suggestion=$cmd
				return
			fi
		fi

		i=$(( n + 1 ))
		# The 200 most recent matches here, newest first: each search goes
		# back from just before the last match (b:N:), without copying
		for (( tries = 0; tries < 200 && i > 1; tries++ )); do
			i=${_ZSH_AUTOSUGGEST_RECORDS[(Ib:i-1:)$pattern]}
			(( i )) || break
			cmd=${_ZSH_AUTOSUGGEST_RECORDS[i]#*$tab*$tab}
			cmd=${cmd//$_ZSH_AUTOSUGGEST_RS/$'\n'}
			[[ -n $ZSH_AUTOSUGGEST_HISTORY_IGNORE && $cmd == $~ZSH_AUTOSUGGEST_HISTORY_IGNORE ]] && continue
			_zsh_autosuggest_usable "$cmd" || continue
			suggestion=$cmd
			return
		done
	done
}

#--------------------------------------------------------------------#
# histdb Suggestion Strategies                                       #
#--------------------------------------------------------------------#
# Suggest from the database of zsh-histdb (larkery/zsh-histdb), which
# records the directory, host and exit status of every command. They
# need zsh-histdb loaded (they query through its `_histdb_query`) and
# give no suggestion without it. Each keystroke starts sqlite3, so use
# them in async mode (the default).
#
# Strings are compared with substr rather than LIKE: `%` and `_` in the
# typed text stay literal. Case matters unless ZSH_AUTOSUGGEST_CASE_INSENSITIVE
# is set (then lower(), which folds only ASCII).

# REPLY: $1 as a quoted SQL string literal
_zsh_autosuggest_histdb_sql_str() {
	local text=${${1//\'/\'\'}//$'\0'}
	REPLY="'$text'"
}

# REPLY: condition that column $1 starts with $2. The range lets SQLite
# use an index on the column (commands.argv has one); substr is the
# exact test. With $3 (for the typed text under ZSH_AUTOSUGGEST_CASE_INSENSITIVE)
# case is ignored, without the range.
_zsh_autosuggest_histdb_sql_prefix() {
	_zsh_autosuggest_histdb_sql_str "$2"
	if [[ -n "$3" ]]; then
		REPLY="lower(substr($1, 1, length($REPLY))) = lower($REPLY)"
	else
		REPLY="$1 >= $REPLY AND $1 < $REPLY || char(1114111)
		AND substr($1, 1, length($REPLY)) = $REPLY"
	fi
}

# REPLY: condition that places.dir is $1 or below it (not a sibling
# such as $1-old). For / that is every directory.
_zsh_autosuggest_histdb_sql_under() {
	local dir under
	_zsh_autosuggest_histdb_sql_str "$1"; dir=$REPLY
	_zsh_autosuggest_histdb_sql_prefix places.dir "${1%/}/"; under=$REPLY
	REPLY="(places.dir = $dir OR $under)"
}

# Set suggestion to the first command query $1 gives (best first) that
# doesn't match ZSH_AUTOSUGGEST_HISTORY_IGNORE and, with
# a filter (ZSH_AUTOSUGGEST_EXISTING_*, _SKIP_FAILED), may be
# suggested. The query selects one column, hex(command), so that newlines
# and control characters survive any sqlite3 output mode (3.50 and later
# print control characters as ^X), without a LIMIT: this looks at the
# first 20 rows.
_zsh_autosuggest_histdb_query() {
	(( ${+functions[_histdb_query]} )) || return

	emulate -L zsh +o xtrace
	setopt EXTENDED_GLOB NO_EQUALS

	# _histdb_query prints "error in <SQL>" on stdout when sqlite3 fails
	# (a lock past its timeout, another schema): not a suggestion
	local out
	out=$(_histdb_query "$1 LIMIT 20" 2>/dev/null)
	suggestion=
	[[ $out == "error in "* ]] && return 0

	local hex row MATCH MBEGIN MEND
	for hex in "${(@f)out}"; do
		[[ $hex == ([0-9A-F][0-9A-F])## ]] || continue
		printf -v row '%b' "${hex//(#m)??/\\x$MATCH}"
		[[ -n $ZSH_AUTOSUGGEST_HISTORY_IGNORE && $row == ${~ZSH_AUTOSUGGEST_HISTORY_IGNORE} ]] && continue
		_zsh_autosuggest_filtering && ! _zsh_autosuggest_usable "$row" && continue
		suggestion=$row
		break
	done
	return 0
}

# The latest successful command (exit status 0 or empty; an unfinished
# command has none yet and is skipped) shorter than 100 characters that
# starts with $1, preferring one run in this directory or below it, then
# one run on this host; equal start times go to the newer row.
_zsh_autosuggest_strategy_histdb_top_recent() {
	emulate -L zsh +o xtrace

	typeset -g suggestion
	local REPLY prefix here host
	_zsh_autosuggest_histdb_sql_prefix commands.argv "$1" ${ZSH_AUTOSUGGEST_CASE_INSENSITIVE+i}; prefix=$REPLY
	_zsh_autosuggest_histdb_sql_under "$PWD"; here=$REPLY
	_zsh_autosuggest_histdb_sql_str "$HOST"; host=$REPLY

	_zsh_autosuggest_histdb_query "
		SELECT hex(commands.argv) FROM history
			JOIN commands ON history.command_id = commands.id
			JOIN places ON history.place_id = places.id
		WHERE $prefix
			AND length(commands.argv) < 100
			AND (history.exit_status = '' OR history.exit_status = 0)
		ORDER BY $here DESC, places.host = $host DESC,
			history.start_time DESC, history.id DESC"
}

# The command starting with $1 run most often in this directory or below
# it; ties go to the most recent.
_zsh_autosuggest_strategy_histdb_recent_here() {
	emulate -L zsh +o xtrace

	typeset -g suggestion
	local REPLY prefix here
	_zsh_autosuggest_histdb_sql_prefix commands.argv "$1" ${ZSH_AUTOSUGGEST_CASE_INSENSITIVE+i}; prefix=$REPLY
	_zsh_autosuggest_histdb_sql_under "$PWD"; here=$REPLY

	_zsh_autosuggest_histdb_query "
		SELECT hex(commands.argv) FROM history
			JOIN commands ON history.command_id = commands.id
			JOIN places ON history.place_id = places.id
		WHERE $here AND $prefix
		GROUP BY commands.argv
		ORDER BY count(*) DESC, max(history.start_time) DESC, max(history.id) DESC"
}

# The command starting with $1 run most often in exactly this directory,
# else most often in any one directory; ties go to the most recent.
_zsh_autosuggest_strategy_histdb_frequent_any() {
	emulate -L zsh +o xtrace

	typeset -g suggestion
	local REPLY prefix dir
	_zsh_autosuggest_histdb_sql_prefix commands.argv "$1" ${ZSH_AUTOSUGGEST_CASE_INSENSITIVE+i}; prefix=$REPLY
	_zsh_autosuggest_histdb_sql_str "$PWD"; dir=$REPLY

	_zsh_autosuggest_histdb_query "
		SELECT hex(commands.argv) FROM history
			JOIN commands ON history.command_id = commands.id
			JOIN places ON history.place_id = places.id
		WHERE $prefix
		GROUP BY commands.argv, places.dir
		ORDER BY places.dir = $dir DESC, count(*) DESC,
			max(history.start_time) DESC, max(history.id) DESC"
}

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
	setopt EXTENDED_GLOB NO_EQUALS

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
	# options, return at once. An async request's child sends what it cached
	# back to the shell (_zsh_autosuggest_async_misses). (From the samhvw8 fork.)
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

#--------------------------------------------------------------------#
# Match Previous Command Suggestion Strategy                         #
#--------------------------------------------------------------------#
# Suggests the most recent history item that matches the given
# prefix and whose preceding history item also matches the most
# recently executed command.
#
# For example, suppose your history has the following entries:
#   - pwd
#   - ls foo
#   - ls bar
#   - pwd
#
# Given the history list above, when you type 'ls', the suggestion
# will be 'ls foo' rather than 'ls bar' because your most recently
# executed command (pwd) was previously followed by 'ls foo'.
#
# Note that this strategy won't work as expected with ZSH options that don't
# preserve the history order such as `HIST_IGNORE_ALL_DUPS` or
# `HIST_EXPIRE_DUPS_FIRST`.

_zsh_autosuggest_strategy_match_prev_cmd() {
	# Reset options to defaults and enable LOCAL_OPTIONS
	emulate -L zsh +o xtrace

	# Enable the (x~y) glob operator for the ignore pattern
	setopt EXTENDED_GLOB NO_EQUALS

	# Quote the pattern characters in the prefix so it matches literally
	local prefix="${(b)1}"

	# Get the history items that match the prefix, excluding those that match
	# the ignore pattern
	local pattern="$prefix*"
	(( ${+ZSH_AUTOSUGGEST_CASE_INSENSITIVE} )) && pattern="(#i)$pattern"
	if [[ -n $ZSH_AUTOSUGGEST_HISTORY_IGNORE ]]; then
		pattern="($pattern)~($ZSH_AUTOSUGGEST_HISTORY_IGNORE)"
	fi

	# Get the previously executed command
	local prev_cmd="${history[$((HISTCMD-1))]-}"

	# How many of the most recent matches to look at (default 200; a negative
	# number means all of them; 0 means suggest the newest match)
	local -i max=200
	[[ $ZSH_AUTOSUGGEST_MATCH_PREV_MAX_CMDS == (-|)<-> ]] && max=$ZSH_AUTOSUGGEST_MATCH_PREV_MAX_CMDS

	local -i filtering=0
	_zsh_autosuggest_filtering && filtering=1

	# Walk the newest 128 events one by one first: lookups by event number
	# are cheap, while any access to the whole of $history costs time in
	# proportion to its size. It settles the suggestion when it finds a match
	# that followed the previous command, or when the window holds all the
	# matches to look at (or all of history).
	local -i k n=0 first=0 settled=0
	local entry
	for (( k = HISTCMD; k > 0 && k > HISTCMD - 128; k-- )); do
		entry=${history[$k]-}
		[[ -n $entry && $entry == $~pattern ]] || continue
		if (( max > 0 && n >= max )); then
			settled=1
			break
		fi
		(( n++ ))
		(( filtering )) && ! _zsh_autosuggest_usable "$entry" && continue
		(( first )) || first=$k
		(( max == 0 )) && break
		if (( k > 1 )) && [[ "${history[$((k - 1))]-}" == "$prev_cmd" ]]; then
			typeset -g suggestion=$entry
			return
		fi
	done
	(( k <= 0 || first && max == 0 )) && settled=1
	if (( settled )); then
		typeset -g suggestion=
		(( first )) && suggestion=${history[$first]}
		return
	fi

	# Get all history event numbers that correspond to history
	# entries that match the pattern
	local history_match_keys
	history_match_keys=(${(k)history[(R)$~pattern]})

	# By default we use the first history number (most recent history entry)
	local histkey="${history_match_keys[1]}"

	(( max < 0 )) && max=${#history_match_keys}
	local -i limit=$(( max > 0 ? max : ${#history_match_keys} ))

	# With a filter (ZSH_AUTOSUGGEST_EXISTING_*, _SKIP_FAILED), keep
	# only entries that may be suggested
	if (( filtering )); then
		local -a existing
		for k in "${(@)history_match_keys[1,limit]}"; do
			_zsh_autosuggest_usable "${history[$k]}" && existing+=($k)
		done
		history_match_keys=($existing)
		histkey=${history_match_keys[1]}
	fi

	# Iterate over those history event numbers that match $prefix
	local key
	for key in "${(@)history_match_keys[1,max]}"; do
		# Stop if we ran out of history
		[[ $key -gt 1 ]] || break

		# See if the history entry preceding the suggestion is the previous
		# command (quoted: compared literally, not as a pattern), and use it
		# if it is
		if [[ "${history[$((key - 1))]}" == "$prev_cmd" ]]; then
			histkey="$key"
			break
		fi
	done

	# Give back the matched history entry
	typeset -g suggestion="$history[$histkey]"
}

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
	setopt EXTENDED_GLOB NO_EQUALS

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
	while (( ${#words} > 2 )) && [[ ${words[-2]} == ${~_ZSH_AUTOSUGGEST_REDIRECTION} ]]; do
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

# Words before a command: an assignment, a redirection, and the precommand
# modifiers and wrappers (whose options are skipped too, with the value of
# those that take one)
typeset -g _ZSH_AUTOSUGGEST_ASSIGNMENT='[[:alpha:]_][[:alnum:]_]#(|\[*\])(|+)=*'
typeset -g _ZSH_AUTOSUGGEST_REDIRECTION='[0-9]#(<|>|>>|>[|!]|[<>]&|&>|&>>|<>|<<|<<-|<<<|>>[|!]|&>[|!]|&>>[|!])'
typeset -g _ZSH_AUTOSUGGEST_WRAPPER='(-|builtin|command|exec|nocorrect|noglob|sudo|doas|env|nice|nohup|time)'
typeset -gA _ZSH_AUTOSUGGEST_WRAPPER_VALUE_OPTIONS=(
	sudo '-u -g -C -D -h -p -r -t -T -U --user --group --close-from --chdir --host --prompt --role --type --command-timeout --other-user'
	doas '-u -C'
	env '-u -C -S --unset --chdir --split-string'
	nice '-n --adjustment'
	exec '-a'
)

# How many words of the caller's $words, from its index $i, come before a
# command: sets the caller's skip (0 when $words[i] is the command) and, past
# a wrapper, wrapper to its name
_zsh_autosuggest_prefix_words() {
	local word=$words[i]
	skip=0

	# An assignment; an array one (name=( ... )) runs to its closing )
	if [[ $word == ${~_ZSH_AUTOSUGGEST_ASSIGNMENT} ]]; then
		skip=1
		if [[ $word == *=\( ]]; then
			local -i j=i+1
			while (( j <= $#words )) && [[ $words[j] != \) ]]; do
				(( j++ ))
			done
			skip=$(( j - i + 1 ))
		fi
		return
	fi

	# A redirection with its target ({fd}> names its fd first)
	if [[ $word == \{[[:alpha:]_][[:alnum:]_]#\} && $words[i+1] == ${~_ZSH_AUTOSUGGEST_REDIRECTION} ]]; then
		skip=3
		return
	fi
	if [[ $word == ${~_ZSH_AUTOSUGGEST_REDIRECTION} ]]; then
		skip=2
		return
	fi

	if [[ $word == ${~_ZSH_AUTOSUGGEST_WRAPPER} ]]; then
		wrapper=$word
		skip=1
		return
	fi

	# A wrapper's option, with its value if it takes one as the next word
	if [[ -n $wrapper && $word == -?* ]]; then
		skip=1
		[[ " ${_ZSH_AUTOSUGGEST_WRAPPER_VALUE_OPTIONS[$wrapper]-} " == *" $word "* ]] && skip=2
		return
	fi

	# A function definition: its name is no command
	if [[ $words[i+1] == '()' ]]; then
		skip=2
	fi
}

# Succeeds unless ZSH_AUTOSUGGEST_EXISTING_COMMANDS is set and a command of
# $1 (each of a list or pipeline, past assignments and wrappers) is gone
_zsh_autosuggest_commands_exist() {
	(( ${+ZSH_AUTOSUGGEST_EXISTING_COMMANDS} )) || return 0

	emulate -L zsh +o xtrace
	setopt EXTENDED_GLOB NO_EQUALS

	local -a words
	words=(${(z)1})

	local word dir wrapper
	local -i i=0 skip at_start=1
	while (( i++ < $#words )); do
		word=$words[i]

		# A separator: a command follows
		if [[ $word == (\;|\&\&|\|\||\||\&|\|\&|$'\n'|\(|\{|\!) ]]; then
			at_start=1 wrapper=
			continue
		fi
		(( at_start )) || continue

		# Assignments, redirections, wrappers with their options
		_zsh_autosuggest_prefix_words
		if (( skip )); then
			(( i += skip - 1 ))
			continue
		fi
		at_start=0

		# Words it can't check: parameters, substitutions, globs, arithmetic
		# ((...)), an anonymous function (), =cmd, a job (%1)
		[[ $word == *[\$\`*?\[]* || $word == (\(\(*|\(\)|=*|%*) ]] && continue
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

# True if command line $1 may be suggested: its commands exist
# (ZSH_AUTOSUGGEST_EXISTING_COMMANDS), its paths exist
# (ZSH_AUTOSUGGEST_EXISTING_PATHS) and its last recorded run did not fail
# (ZSH_AUTOSUGGEST_SKIP_FAILED)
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


# Set REPLY to the key of ZSH_AUTOSUGGEST_COMMAND_STRATEGIES that applies to
# buffer $1, or to nothing. Looks at the words typed in full: the first that
# is a key, else the command they run, past assignments (FOO=1), precommand
# modifiers and wrappers (sudo, env, ...) with their options, and aliases.
_zsh_autosuggest_command_name() {
	emulate -L zsh +o xtrace
	setopt EXTENDED_GLOB NO_EQUALS

	REPLY=
	local -a words
	words=(${(z)1})

	# The last word is still being typed unless whitespace follows it
	local -i i n=$#words depth=0 skip
	[[ $1 == *[[:space:]] ]] || (( n-- ))

	local word wrapper
	for (( i = 1; i <= n; i++ )); do
		word=$words[i]
		if (( ${+ZSH_AUTOSUGGEST_COMMAND_STRATEGIES[$word]} )); then
			REPLY=$word
			return
		fi
		# A quoted name (\git, "git") runs the same command
		if [[ ${(Q)word} != $word ]] && (( ${+ZSH_AUTOSUGGEST_COMMAND_STRATEGIES[${(Q)word}]} )); then
			REPLY=${(Q)word}
			return
		fi

		# Assignments, redirections, wrappers with their options
		_zsh_autosuggest_prefix_words
		if (( skip )); then
			(( i += skip - 1 ))
			continue
		fi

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

	# In sync mode the strategies run in the user's shell: keep the
	# parameters they and their helpers set (typeset -g REPLY, (#m)) here
	local REPLY MATCH MBEGIN MEND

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

	# Set by a strategy for a suggestion it checked in a way of its own
	local _zsh_autosuggest_suggestion_checked

	for strategy in "${strategies[@]}"; do
		# Skip names with no strategy function (warned about in
		# _zsh_autosuggest_warn_unknown_strategies)
		(( ${+functions[_zsh_autosuggest_strategy_$strategy]} )) || continue

		# Try to get a suggestion from this strategy
		_zsh_autosuggest_suggestion_checked=
		_zsh_autosuggest_strategy_$strategy "$1"

		# Ensure the suggestion matches the prefix
		_zsh_autosuggest_starts_with "$suggestion" "$1" || typeset -g suggestion=

		# Drop one naming a missing path or command (ZSH_AUTOSUGGEST_EXISTING_*) or
		# one that failed (ZSH_AUTOSUGGEST_SKIP_FAILED); completion offers
		# only what exists
		[[ $strategy != completion && -z $_zsh_autosuggest_suggestion_checked ]] &&
			! _zsh_autosuggest_usable "$suggestion" && typeset -g suggestion=

		# Break once we've found a valid suggestion
		if [[ -n "$suggestion" ]]; then
			typeset -g suggestion_strategy=$strategy
			break
		fi
	done
}

#--------------------------------------------------------------------#
# Async                                                              #
#--------------------------------------------------------------------#

# Stop waiting for the pending request, if there is one: remove its
# handler, close its fd and terminate the process fetching the suggestion
_zsh_autosuggest_async_cancel() {
	typeset -g _ZSH_AUTOSUGGEST_ASYNC_FD _ZSH_AUTOSUGGEST_CHILD_PID

	if [[ -n "$_ZSH_AUTOSUGGEST_ASYNC_FD" ]]; then
		zle -F $_ZSH_AUTOSUGGEST_ASYNC_FD 2>/dev/null

		# The braces keep the stderr redirection from applying to the shell
		{ builtin exec {_ZSH_AUTOSUGGEST_ASYNC_FD}<&-; } 2>/dev/null

		# We won't know the pid unless the user has zsh/system module
		# installed. A negative pid is a process group (see below). When the
		# child doesn't lead one (zsh after 5.9, or NO_MONITOR), USR1 makes it
		# stop the processes it started itself, then exit.
		if [[ $_ZSH_AUTOSUGGEST_CHILD_PID == -* ]]; then
			builtin kill -TERM -- $_ZSH_AUTOSUGGEST_CHILD_PID 2>/dev/null ||
				builtin kill -USR1 -- ${_ZSH_AUTOSUGGEST_CHILD_PID#-} 2>/dev/null
		elif (( _ZSH_AUTOSUGGEST_CHILD_PID )); then
			builtin kill -USR1 -- $_ZSH_AUTOSUGGEST_CHILD_PID 2>/dev/null
		fi
	fi

	typeset -g _ZSH_AUTOSUGGEST_ASYNC_FD= _ZSH_AUTOSUGGEST_CHILD_PID=
}

_zsh_autosuggest_async_request() {
	zmodload zsh/system 2>/dev/null # For `$sysparams`

	typeset -g _ZSH_AUTOSUGGEST_ASYNC_FD _ZSH_AUTOSUGGEST_CHILD_PID

	_zsh_autosuggest_async_cancel

	# Fork a process to fetch a suggestion and open a pipe to read from it.
	# `builtin print -r` so that neither an `echo` alias or function nor a
	# suggestion starting with `-` can change what is written.
	builtin exec {_ZSH_AUTOSUGGEST_ASYNC_FD}< <(
		# A cancel that can't signal our process group sends USR1: stop what
		# we started (TRAPS_ASYNC: also while a command runs), then exit
		builtin setopt TRAPS_ASYNC
		TRAPUSR1() {
			_zsh_autosuggest_async_stop_children
			builtin exit 143
		}

		# Tell parent process our pid if we can
		builtin print -r -- ${sysparams[pid]:-}

		# Fetch and print the strategy that gave the suggestion (a line), the
		# misses the strategies cached (a line, see below), then the suggestion
		local REPLY misses_before
		_zsh_autosuggest_async_misses
		misses_before=$REPLY
		local suggestion suggestion_strategy
		# Our stdout is the response: what a strategy prints would shift its
		# lines, and a job it starts in the background would hold it open
		_zsh_autosuggest_fetch_suggestion "$1" >/dev/null
		_zsh_autosuggest_async_misses
		[[ $REPLY == "$misses_before" ]] && REPLY=
		builtin print -r -- "$suggestion_strategy"
		builtin print -r -- "$REPLY"
		builtin print -rn -- "$suggestion"
	)

	# Read the pid from the child process
	_zsh_autosuggest_async_read_pid

	# Zsh up to 5.9 makes a new process group for the child process if job
	# control is enabled (MONITOR option). Then signal the whole group when
	# cancelling, to also stop any processes the suggestion strategy forked;
	# later zsh keeps the child in the shell's group (cancel falls back).
	if [[ -o MONITOR ]]; then
		typeset -g _ZSH_AUTOSUGGEST_CHILD_PID=${_ZSH_AUTOSUGGEST_CHILD_PID:+-$_ZSH_AUTOSUGGEST_CHILD_PID}
	fi

	# When the fd is readable, call the response handler
	zle -F $_ZSH_AUTOSUGGEST_ASYNC_FD _zsh_autosuggest_async_response
}

# Terminate the processes the current shell started, and theirs (a request's
# child, on a cancel): found in one ps listing, as zsh has no list of the
# commands a subshell runs; without ps (minimal containers), in /proc
_zsh_autosuggest_async_stop_children() {
	emulate -L zsh +o xtrace
	setopt EXTENDED_GLOB NO_EQUALS

	(( ${+sysparams} )) || return
	local -a table fields found pids next
	local -A children
	local line pid stat
	table=(${(f)"$(command ps -A -o pid= -o ppid= 2>/dev/null)"})
	for line in $table; do
		fields=(${=line})
		children[${fields[2]}]+=" ${fields[1]}"
	done
	if (( ! $#table )); then
		# /proc/PID/stat: PID (NAME) STATE PPID ..., where NAME may hold
		# spaces and parentheses: the fields after the last ") "
		for stat in /proc/<->/stat(N); do
			line=$(<$stat) 2>/dev/null || continue
			fields=(${=line##*\) })
			(( $#fields >= 2 )) && children[${fields[2]}]+=" ${${stat%/stat}#/proc/}"
		done
	fi
	next=(${sysparams[pid]})
	while (( $#next )); do
		found=()
		for pid in $next; do
			found+=(${=children[$pid]-})
		done
		pids+=($found)
		next=($found)
	done
	(( $#pids )) && builtin kill -TERM -- $pids 2>/dev/null
	return 0
}

# Inside zle, the read builtin resets the terminal attributes with
# tcsetattr(TCSADRAIN), which waits until the terminal has taken all pending
# output. sysread (zsh/system, loaded for $sysparams) reads the pipe without
# touching the terminal. (From the samhvw8 fork.)
_zsh_autosuggest_async_read_pid() {
	local pid= char
	if (( ! ${+builtins[sysread]} )); then
		builtin read -r pid <&$_ZSH_AUTOSUGGEST_ASYNC_FD
	else
		while sysread -s 1 -i $_ZSH_AUTOSUGGEST_ASYNC_FD char && [[ $char != $'\n' ]]; do
			pid+=$char
		done
	fi
	typeset -g _ZSH_AUTOSUGGEST_CHILD_PID=$pid
}

# REPLY: everything left to read from fd $1
_zsh_autosuggest_async_read_all() {
	REPLY=
	if (( ! ${+builtins[sysread]} )); then
		IFS='' builtin read -rd '' -u $1 REPLY
		return 0
	fi

	local chunk
	while sysread -i $1 chunk; do
		REPLY+=$chunk
	done
	return 0
}

# A strategy caches a miss (history, pipe: a prefix that found nothing in this
# history) in globals, which a request's child sets for itself alone; when it
# changed them it sends them back, so the next request starts with them.
# Without that, every keystroke of a prefix that finds nothing in a large
# history would scan it whole again.

# REPLY: the misses cached, as a line of names and (qqqq)-quoted values
_zsh_autosuggest_async_misses() {
	emulate -L zsh +o xtrace

	local -a misses
	local name
	for name in ${(ko)parameters[(I)_ZSH_AUTOSUGGEST_*_MISS_*]}; do
		misses+=($name ${(qqqq)${(P)name}})
	done
	typeset -g REPLY=${(j: :)misses}
}

# Set the misses from such a line
_zsh_autosuggest_async_keep_misses() {
	emulate -L zsh +o xtrace
	setopt EXTENDED_GLOB NO_EQUALS

	local -a words
	words=(${(z)1})
	local -i i
	for (( i = 1; i < $#words; i += 2 )); do
		[[ ${words[i]} == _ZSH_AUTOSUGGEST_[A-Z_]##_MISS_[A-Z]## ]] || continue
		typeset -g ${words[i]}=${(Q)words[i + 1]}
	done
}

# Called when new data is ready to be read from the pipe
# First arg will be fd ready for reading
# Second arg will be passed in case of error
_zsh_autosuggest_async_response() {
	emulate -L zsh +o xtrace

	typeset -g _ZSH_AUTOSUGGEST_ASYNC_FD _ZSH_AUTOSUGGEST_CHILD_PID
	local suggestion strategy REPLY

	# Always remove the handler
	zle -F $1

	if [[ $# == 1 || $2 == hup ]]; then
		# Read the strategy's line, the misses' line, then everything else as
		# the suggestion
		_zsh_autosuggest_async_read_all $1
		if [[ $REPLY == *$'\n'*$'\n'* ]]; then
			strategy=${REPLY%%$'\n'*}
			REPLY=${REPLY#*$'\n'}
			_zsh_autosuggest_async_keep_misses "${REPLY%%$'\n'*}"
			suggestion=${REPLY#*$'\n'}
		fi

		# Don't become $LASTWIDGET, so widgets that compare it with their
		# own name still see the user's last widget (zsh 5.9 and later).
		# -w: a zle -f in it applies to this widget, which then stands for the
		# last command (see _zsh_autosuggest_suggest).
		local _zsh_autosuggest_async_delivery=1
		zle autosuggest-suggest $_ZSH_AUTOSUGGEST_ZLE_NOLAST -w -- "$suggestion" "$strategy"
	fi

	# Close the fd on every path but an invalid one (nval: already closed),
	# so a failed request can't leak it
	if [[ $2 != nval ]]; then
		builtin exec {1}<&-
	fi

	# Forget the request, unless a newer one has replaced it meanwhile
	if [[ $1 == $_ZSH_AUTOSUGGEST_ASYNC_FD ]]; then
		typeset -g _ZSH_AUTOSUGGEST_ASYNC_FD= _ZSH_AUTOSUGGEST_CHILD_PID=
	fi
}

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

# Remove a suggestion still shown when the line finishes, so it doesn't stay
# in the scrollback: after a widget left unwrapped (ZSH_AUTOSUGGEST_IGNORE_WIDGETS;
# run-help and which-command push the line and run a command named after
# the widget, so they cannot be wrapped: `run-help gitatus`), or a user
# widget that accepts the line itself.
_zsh_autosuggest_line_finish() {
	emulate -L zsh +o xtrace

	# A request still running would hand its pipe to the command about to run
	# and keep running beside it; its answer would be dropped anyway
	(( ${+ZSH_AUTOSUGGEST_USE_ASYNC} )) && _zsh_autosuggest_async_cancel

	# A suggestion left on the line stays in the scrollback: after an ignored
	# widget, or a user widget that accepts through .accept-line (the wrapper
	# around it fetched again)
	_zsh_autosuggest_showing || return 0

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
	_zsh_autosuggest_fetchable || return 0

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
