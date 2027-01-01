status is-interactive; or exit

# Commands whose interactive run time is not meaningful.
set -g __fr_interactive_commands_re '^(?:sudo\s+)?(?:command\s+)?(?:.*/)?(?:nvim|vim|vi|nano|emacs|emacsclient|btm|btop|yazi|yy|hx|helix|less|man|fzf|tv|journalctl|cha)(?:\s|$)'

# Git subcommands that wait for the user in a pager or an editor.
set -g __fr_omp_git_interactive_re '^(?:sudo\s+)?(?:command\s+)?(?:.*/)?git(?:\s+(?:-C\s+\S+|-c\s+\S+|--no-pager|--paginate|--git-dir(?:=|\s+)\S+|--work-tree(?:=|\s+)\S+))*\s+(?:(?:log|diff|show|commit|mergetool|difftool)(?:\s|$)|rebase\b.*\s(?:-i|--interactive)(?:\s|$)|add\b.*\s(?:-p|--patch)(?:\s|$))'

function __fr_omp_skip_execution_time -d "Check whether command timing is meaningless"
    string match -qr -- $__fr_interactive_commands_re $argv[1]
    or string match -qr -- $__fr_omp_git_interactive_re $argv[1]
end

type -q oh-my-posh; or exit

# INFO: This function is masked and does nothing
function fish_default_mode_prompt -d "Display vi prompt mode"
end

oh-my-posh init fish --config="$XDG_CONFIG_HOME/oh-my-posh/themes/brackets.omp.toml" | source

function rerender_on_bind_mode_change --on-variable fish_bind_mode -d "Trigger oh-my-posh repaint on vi mode change"
    if test "$fish_bind_mode" != paste -a "$fish_bind_mode" != "$FISH__BIND_MODE"
        set -gx FISH__BIND_MODE $fish_bind_mode
        omp_repaint_prompt
    end
end

function rerender_on_dir_change --on-variable PWD -d "Trigger oh-my-posh repaint on prevd/nextd"
    omp_repaint_prompt
end

function __fr_omp_record_command --on-event fish_postexec -d "Remember the last command line"
    set --global __fr_omp_last_command $argv[1]
end

function __fr_omp_prompt_is_wrapped
    functions fish_prompt | string match -q -- '*__fr_omp_fish_prompt*'
end

if functions -q fish_prompt
    and not __fr_omp_prompt_is_wrapped
    if functions -q __fr_omp_fish_prompt
        functions -e __fr_omp_fish_prompt
    end
    functions -c fish_prompt __fr_omp_fish_prompt
end

function fish_prompt -d "Render the Oh My Posh prompt"
    set --local duration $CMD_DURATION
    if set --query __fr_omp_last_command
        and __fr_omp_skip_execution_time "$__fr_omp_last_command"
        set --global CMD_DURATION 0
    end
    __fr_omp_fish_prompt
    set --local rc $status
    set --global CMD_DURATION $duration
    return $rc
end
