function b -d 'Edit clipboard as a bash command'
    set -l text
    fish_clipboard_paste | read -z text
    if test -z "$text"
        echo "Clipboard is empty" >&2
        return 1
    end

    set -l escaped (string escape -- $text)
    commandline -r -- "bash -c $escaped"
    commandline -f repaint
end
