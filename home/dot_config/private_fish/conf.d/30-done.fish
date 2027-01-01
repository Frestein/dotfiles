status is-interactive; or exit

set -U __done_exclude $__fr_interactive_commands_re '^(?:sudo\s+)?(?:command\s+)?(?:.*/)?git\s+(?!(?:push|pull|fetch)(?:\s|$))'
