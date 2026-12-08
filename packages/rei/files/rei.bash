_rei()
{
	local cur prev
	cur="${COMP_WORDS[COMP_CWORD]}"
	prev="${COMP_WORDS[COMP_CWORD-1]}"

	if [ "$COMP_CWORD" -eq 1 ]; then
		COMPREPLY=( $(compgen -W "install remove update search info list installed autoremove clean hold unhold install-src build-src src-init src-update version help" -- "$cur") )
		return 0
	fi

	case "$prev" in
		info|hold|unhold|install-src|build-src)
			COMPREPLY=( $(compgen -W "$(xbps-query -l 2>/dev/null | awk '{print $2}')" -- "$cur") )
			;;
	esac
}

complete -F _rei rei
