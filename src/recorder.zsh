
#--------------------------------------------------------------------#
# Command Recorder                                                   #
#--------------------------------------------------------------------#
# Records each command with its directory and exit status, for the
# `directory` strategy and ZSH_AUTOSUGGEST_SKIP_FAILED. One line per
# command in ZSH_AUTOSUGGEST_RECORDER_FILE: STATUS<TAB>DIR<TAB>COMMAND,
# newlines (and tabs in DIR) stored as \x1e. The lines are kept in
# memory, oldest first, and searched with patterns; the file is read
# again only when another shell has changed it.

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
	REPLY=${1//$'\n'/$_ZSH_AUTOSUGGEST_RS}
	[[ -n $2 ]] && REPLY=${REPLY//$'\t'/$_ZSH_AUTOSUGGEST_RS}
	return 0
}

# Read the file into memory, trimming it when it has grown past twice
# ZSH_AUTOSUGGEST_RECORDER_SIZE
_zsh_autosuggest_recorder_load() {
	emulate -L zsh +o xtrace

	typeset -ga _ZSH_AUTOSUGGEST_RECORDS
	typeset -g _ZSH_AUTOSUGGEST_RECORDER_MTIME
	local file=$ZSH_AUTOSUGGEST_RECORDER_FILE

	_ZSH_AUTOSUGGEST_RECORDS=()
	[[ -r $file ]] || return 0

	zmodload zsh/mapfile 2>/dev/null &&
		_ZSH_AUTOSUGGEST_RECORDS=("${(@f)mapfile[$file]}") ||
		_ZSH_AUTOSUGGEST_RECORDS=("${(@f)$(<$file)}")
	_ZSH_AUTOSUGGEST_RECORDS=("${(@)_ZSH_AUTOSUGGEST_RECORDS:#}")

	local -i size=10000
	[[ $ZSH_AUTOSUGGEST_RECORDER_SIZE == <1-> ]] && size=$ZSH_AUTOSUGGEST_RECORDER_SIZE
	if (( ${#_ZSH_AUTOSUGGEST_RECORDS} > 2 * size )); then
		_ZSH_AUTOSUGGEST_RECORDS=("${(@)_ZSH_AUTOSUGGEST_RECORDS[-size,-1]}")
		builtin print -rl -- "${(@)_ZSH_AUTOSUGGEST_RECORDS}" >| $file
	fi

	_zsh_autosuggest_recorder_mtime
	_ZSH_AUTOSUGGEST_RECORDER_MTIME=$REPLY
}

# REPLY: the file's modification time and size (mtime has one-second
# resolution), empty if it has none
_zsh_autosuggest_recorder_mtime() {
	REPLY=
	zmodload -F zsh/stat b:zstat 2>/dev/null || return 0
	local -A st
	zstat -H st -- "$ZSH_AUTOSUGGEST_RECORDER_FILE" 2>/dev/null && REPLY="${st[mtime]}:${st[size]}"
	return 0
}

# Remember the command about to run and where (preexec)
_zsh_autosuggest_recorder_preexec() {
	emulate -L zsh +o xtrace
	local REPLY

	typeset -g _ZSH_AUTOSUGGEST_RECORDER_PENDING=

	# Only while the shell keeps a history file (so not in shells that keep
	# none, such as test shells), and only commands history would keep
	[[ -n $HISTFILE && -n $1 && $1 != [[:space:]]* ]] || return 0
	_zsh_autosuggest_recorder_wanted || return 0

	local dir cmd
	_zsh_autosuggest_recorder_encode "$PWD" dir; dir=$REPLY
	_zsh_autosuggest_recorder_encode "${1%$'\n'}"; cmd=$REPLY
	_ZSH_AUTOSUGGEST_RECORDER_PENDING="$dir"$'\t'"$cmd"
}

# Record the command that just ran with its status (precmd, first)
_zsh_autosuggest_recorder_precmd() {
	local -i exit_status=$?

	emulate -L zsh +o xtrace
	local REPLY

	(( ${+_ZSH_AUTOSUGGEST_RECORDS} )) || {
		_zsh_autosuggest_recorder_wanted && [[ -n $HISTFILE ]] || return 0
		_zsh_autosuggest_recorder_load
	}

	# Another shell wrote to the file: read it again
	_zsh_autosuggest_recorder_mtime
	[[ $REPLY != "$_ZSH_AUTOSUGGEST_RECORDER_MTIME" ]] && _zsh_autosuggest_recorder_load

	[[ -n ${_ZSH_AUTOSUGGEST_RECORDER_PENDING-} ]] || return 0

	local line="$exit_status"$'\t'"$_ZSH_AUTOSUGGEST_RECORDER_PENDING"
	_ZSH_AUTOSUGGEST_RECORDER_PENDING=
	_ZSH_AUTOSUGGEST_RECORDS+=("$line")

	local file=$ZSH_AUTOSUGGEST_RECORDER_FILE
	if [[ ! -d ${file:h} ]]; then
		zmodload -F zsh/files b:zf_mkdir 2>/dev/null && zf_mkdir -p -- ${file:h} 2>/dev/null ||
			command mkdir -p -- ${file:h} 2>/dev/null
	fi
	builtin print -r -- "$line" >> $file 2>/dev/null

	_zsh_autosuggest_recorder_mtime
	_ZSH_AUTOSUGGEST_RECORDER_MTIME=$REPLY
}

# True if the last recorded run of command $1 failed
_zsh_autosuggest_recorder_failed() {
	emulate -L zsh +o xtrace
	setopt EXTENDED_GLOB

	(( ${#_ZSH_AUTOSUGGEST_RECORDS} )) || return 1

	local tab=$'\t'
	_zsh_autosuggest_recorder_encode "$1"
	local pattern="<->${tab}[^${tab}]#${tab}${(b)REPLY}"
	local last=${_ZSH_AUTOSUGGEST_RECORDS[(R)$pattern]}
	[[ -n $last && ${last%%$tab*} != 0 ]]
}
