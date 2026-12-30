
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
