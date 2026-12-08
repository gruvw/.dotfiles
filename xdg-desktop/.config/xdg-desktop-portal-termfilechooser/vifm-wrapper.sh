#!/usr/bin/env bash
# This wrapper script is invoked by xdg-desktop-portal-termfilechooser.
#
# For more information about input/output arguments read `xdg-desktop-portal-termfilechooser(5)`

multiple="$1"
directory="$2"
save="$3"
path="$4"
out="$5"
debug="$6"

shift 6 # remaining positional args are TERMCMD

set -e

if [ "$debug" = 1 ]; then
    set -x
fi

cmd="vifm"

# Put a usage hint above the user's own statusline
# (%%N becomes %N, vifm's statusline line break)
hint() {
    printf "let &statusline = ' %s%%N' . &statusline" "$1"
}

# Put a copy of a file in the trash before it gets overwritten.
# The original stays in place: the portal checks it exists before saving.
# Without gio or trash-put, the copy stays next to it as <name>.bak-<timestamp>
backup() {
    local copy
    copy="$1.bak-$(date +%Y%m%d-%H%M%S)"
    cp -p -- "$1" "$copy" || return 0
    gio trash -- "$copy" 2>/dev/null || trash-put -- "$copy" 2>/dev/null || true
}

run_command() {
    if [ "$save" = "1" ]; then
        # save a file
        # The portal normally creates the placeholder already; only create it
        # if missing, so an existing file is never emptied
        [ -e "$path" ] || : >"$path"
        set -- "$@" $cmd --choose-files "$out" -c "only" -c "map <esc> :cquit<cr>" \
            -c "$(hint 'Save As: <Enter> save here (rename/move first if needed), <Esc> cancel')" \
            --select "$path"
    elif [ "$directory" = "1" ]; then
        # upload files from a directory
        set -- "$@" $cmd --choose-dir "$out" -c "only" -c "map <esc> :cquit<cr>" \
            -c "nnoremap <space> :quit<cr>" \
            -c "$(hint 'Select Directory: go into it then <Space>, <Esc> cancel')"
    elif [ "$multiple" = "1" ]; then
        # upload multiple files
        set -- "$@" $cmd --choose-files "$out" -c "only" -c "map <esc> :cquit<cr>" \
            -c "$(hint 'Select File(s): <t> mark or <v>, <Enter> confirm, <Esc> cancel')"
    else
        # upload only 1 file
        set -- "$@" $cmd --choose-files "$out" -c "only" -c "map <esc> :cquit<cr>" \
            -c "$(hint 'Select File: <Enter> choose, <Esc> cancel')"
    fi

    "$@" # this runs the whole command: $TERMCMD $cmd $@

    # Save mode: an existing file other than the placeholder was chosen,
    # so keep a copy of it in the trash before the browser overwrites it
    if [ "$save" = "1" ] && [ -s "$out" ]; then
        chosen=$(head -n 1 "$out")
        if [ "$chosen" != "$path" ] && [ -f "$chosen" ]; then
            backup "$chosen"
        fi
    fi
}
run_command "$@" # $@ == TERMCMD
