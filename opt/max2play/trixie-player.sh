#!/bin/bash
set -eu
name=$(cat /opt/max2play/playername.txt)
player=$1
shift
case $player in
    squeezelite) exec /usr/bin/squeezelite -n "$name" "$@" ;;
    shairport) exec /usr/bin/shairport-sync --name "$name" -o alsa -- "$@" ;;
    *) exit 2 ;;
esac
