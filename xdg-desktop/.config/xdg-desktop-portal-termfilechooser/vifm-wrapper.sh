#!/usr/bin/env bash
# This wrapper script is invoked by xdg-desktop-portal-termfilechooser.
#
# For more information about input/output arguments read `xdg-desktop-portal-termfilechooser(5)`
#
# Meant for create_help_file=0: no placeholder is created or removed, by the
# portal or by this script. In save mode, press <s> to create a file with the
# suggested name yourself (or the next free "name_N.ext" if it's taken), using
# the touch-free script, which must be next to this script.

multiple="$1"
directory="$2"
save="$3"
path="$4"
out="$5"
debug="$6"

shift 6 # remaining positional args are TERMCMD

# The portal shell-escapes ' as '\'' in the path, but the script isn't run
# through a shell, so undo it to get the real path
path=${path//"'\\''"/"'"}

set -e

if [ "$debug" = 1 ]; then
    set -x
fi

cmd="vifm"

# Put lines of text above the user's own statusline, one line per argument
# (%N is vifm's statusline line break)
hint() {
    local line lines=""
    for line in "$@"; do
        line=${line//\%/%%}     # a literal % must be %% in vifm's statusline
        line=${line//\'/\'\'}   # a literal ' must be '' in a vifm '...' string
        lines+=" $line%N"
    done
    printf "let &statusline = '%s' . &statusline" "$lines"
}

# Put a copy of a file in the trash before it gets overwritten.
# The original stays in place for the browser to overwrite.
# Without gio or trash-put, the copy stays next to it as <name>.bak-<timestamp>
backup() {
    local copy
    copy="$1.bak-$(date +%Y%m%d-%H%M%S)"
    cp -p -- "$1" "$copy" || { rm -f -- "$copy"; return 0; }
    gio trash -- "$copy" 2>/dev/null || trash-put -- "$copy" 2>/dev/null || true
}

run_command() {
    if [ "$save" = "1" ]; then
        # save a file
        # Strip the " (N)" the app added to make the name unique, e.g.
        # "app (2).txt" -> "app.txt". Apps only add it when the plain name is
        # taken, so only strip when that name exists in the suggested folder
        # (a file really called "Track (1).mp3" is left alone)
        name="${path##*/}"
        if [[ $name =~ ^(.+)\ \([0-9]+\)(\..*)?$ ]] &&
            [ -e "${path%/*}/${BASH_REMATCH[1]}${BASH_REMATCH[2]}" ]; then
            name="${BASH_REMATCH[1]}${BASH_REMATCH[2]}"
        fi
        path="${path%/*}/$name"
        # <s>: create the suggested name (or a free variant) in the current
        # directory with touch-free and put the cursor on it. Names are passed
        # through the environment, and the picker uses sh as vifm's shell, so
        # this works with any file name and whatever 'shell' your vifmrc sets
        self_dir=$(dirname -- "$(readlink -f -- "$(command -v -- "$0")")")
        export VIFM_SAVE_NAME="$name" VIFM_TOUCH_FREE="$self_dir/touch-free"
        # When entering a folder that has a file with the suggested name, put
        # the cursor on it, so overwriting it is just <Enter>.
        # Going up to a parent folder is the exception: vifm then puts the
        # cursor back on the folder you came from, after DirEnter has run.
        # <S> does the same jump on demand for that case
        jump="if system('[ -e \"\$VIFM_SAVE_NAME\" ] && printf 1') == '1' | execute 'goto' fnameescape(\$VIFM_SAVE_NAME)"
        jump_args=(
            -c "autocmd DirEnter * $jump | endif"
            -c "nnoremap <silent> S :$jump | else | echo \$VIFM_SAVE_NAME . ' is not in this folder' | endif<cr>"
        )
        s_map="nnoremap <silent> s :execute 'goto' fnameescape(system('\"\$VIFM_TOUCH_FREE\" \"\$VIFM_SAVE_NAME\"'))<cr>"
        set -- "$@" $cmd --choose-files "$out" -c "only" -c "nnoremap <esc> :cquit<cr>" \
            -c "set shell=/bin/sh shellcmdflag=-c" \
            -c "$s_map" \
            "${jump_args[@]}" \
            -c "$(hint "Save As: $name" "<Enter> on a file to save, <s> create file, <Esc> cancel")" \
            --select "$path"
    elif [ "$directory" = "1" ]; then
        # upload files from a directory
        set -- "$@" $cmd --choose-dir "$out" -c "only" -c "nnoremap <esc> :cquit<cr>" \
            -c "nnoremap s :quit<cr>" \
            -c "$(hint 'Select Directory: go into it then <s>, <Esc> cancel')"
    elif [ "$multiple" = "1" ]; then
        # upload multiple files
        set -- "$@" $cmd --choose-files "$out" -c "only" -c "nnoremap <esc> :cquit<cr>" \
            -c "$(hint 'Select File(s): <t> mark or <v>, <Enter> confirm, <Esc> cancel')"
    else
        # upload only 1 file
        set -- "$@" $cmd --choose-files "$out" -c "only" -c "nnoremap <esc> :cquit<cr>" \
            -c "$(hint 'Select File: <Enter> choose, <Esc> cancel')"
    fi

    "$@" # this runs the whole command: $TERMCMD $cmd $@

    # Save mode: a non-empty existing file was chosen, so keep a copy of it in
    # the trash before the browser overwrites it (empty files, like one just
    # made with <s>, have nothing to lose)
    if [ "$save" = "1" ] && [ -s "$out" ]; then
        chosen=$(head -n 1 "$out")
        if [ -f "$chosen" ] && [ -s "$chosen" ]; then
            backup "$chosen"
        fi
    fi
}
run_command "$@" # $@ == TERMCMD
