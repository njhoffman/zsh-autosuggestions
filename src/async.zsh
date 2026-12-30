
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
