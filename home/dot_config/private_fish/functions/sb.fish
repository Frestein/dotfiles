type -q asroot; or exit

function sb -d 'Run clipboard content in bash with privileges'
    fish_clipboard_paste | asroot bash
end
