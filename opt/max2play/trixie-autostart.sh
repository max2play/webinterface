#!/bin/bash
set -eu
for player in squeezelite shairport; do
    if grep -qx "$player=1" /opt/max2play/autostart.conf; then
        systemctl start "max2play-$player.service"
    fi
done
