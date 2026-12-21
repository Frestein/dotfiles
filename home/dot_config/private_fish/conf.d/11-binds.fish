status is-interactive; or exit

function fish_user_key_bindings
    # Erase presets that shadow custom bindings on non-Latin layouts.
    bind --preset -M default --erase ctrl-w
    bind --preset -M insert --erase ctrl-n ctrl-w
    bind --preset -M visual --erase ctrl-w

    bind yy fish_clipboard_copy
    bind Y fish_clipboard_copy
    bind p fish_clipboard_paste

    bind -M insert ctrl-p up-or-search
    bind -M visual ctrl-p up-or-search
    bind ctrl-p up-or-search

    bind -M insert ctrl-n down-or-search
    bind -M visual ctrl-n down-or-search
    bind ctrl-n down-or-search

    bind -M insert ctrl-w forward-bigword
    bind -M visual ctrl-w forward-bigword
    bind ctrl-w forward-bigword

    bind -M insert ctrl-\\ forward-char
    bind -M visual ctrl-\\ forward-char
    bind ctrl-\\ forward-char
end
