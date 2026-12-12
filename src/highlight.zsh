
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
