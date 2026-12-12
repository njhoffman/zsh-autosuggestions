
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

# Set suggestion to the first row of SQL query $1
_zsh_autosuggest_histdb_query() {
	(( ${+functions[_histdb_query]} )) || return

	# _histdb_query prints "error in <SQL>" on stdout when sqlite3 fails
	# (a lock past its timeout, another schema): not a suggestion
	suggestion=$(_histdb_query "$1" 2>/dev/null)
	[[ $suggestion == "error in "* ]] && suggestion=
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
		SELECT commands.argv FROM history
			JOIN commands ON history.command_id = commands.id
			JOIN places ON history.place_id = places.id
		WHERE $prefix
			AND length(commands.argv) < 100
			AND (history.exit_status = '' OR history.exit_status = 0)
		ORDER BY $here DESC, places.host = $host DESC,
			history.start_time DESC, history.id DESC
		LIMIT 1"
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
		SELECT commands.argv FROM history
			JOIN commands ON history.command_id = commands.id
			JOIN places ON history.place_id = places.id
		WHERE $here AND $prefix
		GROUP BY commands.argv
		ORDER BY count(*) DESC, max(history.start_time) DESC, max(history.id) DESC
		LIMIT 1"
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
		SELECT commands.argv FROM history
			JOIN commands ON history.command_id = commands.id
			JOIN places ON history.place_id = places.id
		WHERE $prefix
		GROUP BY commands.argv, places.dir
		ORDER BY places.dir = $dir DESC, count(*) DESC,
			max(history.start_time) DESC, max(history.id) DESC
		LIMIT 1"
}
