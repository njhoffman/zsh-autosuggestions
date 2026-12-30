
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
