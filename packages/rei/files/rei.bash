_rei()
{
	local cur prev
	cur="${COMP_WORDS[COMP_CWORD]}"
	prev="${COMP_WORDS[COMP_CWORD-1]}"

	if [ "$COMP_CWORD" -eq 1 ]; then
		COMPREPLY=( $(compgen -W "install remove update search info list installed files owns orphans autoremove clean aur build version help" -- "$cur") )
		return 0
	fi

	case "$prev" in
		info|files|owns)
			COMPREPLY=( $(compgen -W "$(pacman -Qq 2>/dev/null)" -- "$cur") )
			;;
		aur)
			COMPREPLY=( $(compgen -W "install build" -- "$cur") )
			;;
	esac
}

complete -F _rei rei
