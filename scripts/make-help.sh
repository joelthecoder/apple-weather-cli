#!/bin/sh

set -eu

color=false
if [ -z "${NO_COLOR+x}" ]; then
    case "${FORCE_COLOR:-}" in
        0) color=false ;;
        ?*) color=true ;;
        *)
            if [ -t 1 ] && [ "${TERM:-dumb}" != "dumb" ]; then
                color=true
            fi
            ;;
    esac
fi

if [ "$color" = true ]; then
    escape=$(printf '\033')
    sun="${escape}[38;2;255;207;64m"
    sky="${escape}[38;2;59;184;255m"
    ice="${escape}[38;2;190;235;255m"
    text="${escape}[38;2;222;241;255m"
    muted="${escape}[38;2;91;121;157m"
    rail="${escape}[38;2;35;77;128m"
    bold="${escape}[1m"
    reset="${escape}[0m"
else
    sun=
    sky=
    ice=
    text=
    muted=
    rail=
    bold=
    reset=
fi

columns=${COLUMNS:-}
if [ -z "$columns" ] && [ -t 1 ] && command -v tput >/dev/null 2>&1; then
    columns=$(tput cols 2>/dev/null || true)
fi
case "$columns" in
    ''|*[!0-9]*) columns=80 ;;
esac

printf '\n'
if [ "${WEATHER_HELP_COMPACT:-}" = "1" ] || [ "$columns" -lt 76 ]; then
    printf '%s░▒▓█  %s%sWEATHER%s  %s//%s  %sNATIVE FORECAST%s  %s█▓▒░%s\n' \
        "$muted" "$bold" "$sky" "$reset" "$muted" "$reset" "$ice" "$reset" "$muted" "$reset"
else
    printf '%s░▒▓%s██████████████████████████████████████████████████████████████████%s▓▒░%s\n' "$muted" "$rail" "$muted" "$reset"
    printf '%s██╗    ██╗███████╗ █████╗ %s████████╗██╗  ██╗███████╗██████╗ %s\n' "$sky" "$ice" "$reset"
    printf '%s██║    ██║██╔════╝██╔══██╗%s╚══██╔══╝██║  ██║██╔════╝██╔══██╗%s\n' "$sky" "$ice" "$reset"
    printf '%s██║ █╗ ██║█████╗  ███████║%s   ██║   ███████║█████╗  ██████╔╝%s\n' "$sky" "$ice" "$reset"
    printf '%s██║███╗██║██╔══╝  ██╔══██║%s   ██║   ██╔══██║██╔══╝  ██╔══██╗%s\n' "$sky" "$ice" "$reset"
    printf '%s╚███╔███╔╝███████╗██║  ██║%s   ██║   ██║  ██║███████╗██║  ██║%s\n' "$sky" "$ice" "$reset"
    printf '%s ╚══╝╚══╝ ╚══════╝╚═╝  ╚═╝%s   ╚═╝   ╚═╝  ╚═╝╚══════╝╚═╝  ╚═╝%s\n' "$sky" "$ice" "$reset"
    printf '%s░▒▓%s██████████████████████████████████████████████████████████████████%s▓▒░%s\n' "$muted" "$rail" "$muted" "$reset"
    printf '  %s%sNATIVE MACOS FORECAST%s  %s//%s  %sNO API KEYS%s  %s//%s  %sOPERATOR BUILD%s\n' \
        "$bold" "$text" "$reset" "$muted" "$reset" "$sun" "$reset" "$muted" "$reset" "$text" "$reset"
fi

printf '\n'
printf '  %s%sTARGET%s                    %s%sACTION%s\n' "$bold" "$sun" "$reset" "$bold" "$sun" "$reset"
printf '  %s──────────────────────────────────────────────────────────────%s\n' "$rail" "$reset"
awk -v target="$sky" -v detail="$text" -v reset="$reset" '
    BEGIN { FS = ":.*?## " }
    /^[a-zA-Z0-9_-]+:.*## / {
        printf "  %s%-24s%s  %s%s%s\n", target, $1, reset, detail, $2, reset
    }
' "$@"
printf '\n'
printf '  %s::%s %sRun%s %smake <target>%s %sfor a one-off action.%s\n\n' \
    "$sun" "$reset" "$text" "$reset" "$sky" "$reset" "$text" "$reset"
