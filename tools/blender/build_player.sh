#!/bin/sh
# Rebuild the player, props and preview sheets. Set BLENDER to the blender executable.
set -e
cd "$(dirname "$0")/../.."
B="${BLENDER:-/d/Tools/Blender/blender-5.2.5-windows-x64/blender.exe}"
"$B" -b --factory-startup --python-exit-code 1 -P tools/blender/player.py >/dev/null
P=art/previews
"$B" -b --factory-startup --python-exit-code 1 -P tools/blender/sheet.py -- $P/player_turnaround.png 4 \
  $P/turn/front.png $P/turn/quarter.png $P/turn/side.png $P/turn/back.png >/dev/null
"$B" -b --factory-startup --python-exit-code 1 -P tools/blender/sheet.py -- $P/player_poses.png 4 \
  $P/poses/idle_00.png $P/poses/run_00.png $P/poses/run_04.png $P/poses/bat_idle_00.png \
  $P/poses/swing_05.png $P/poses/swing_09.png $P/poses/swing_15.png $P/poses/pitch_14.png \
  $P/poses/pitch_25.png $P/poses/pitch_29.png $P/poses/throw_06.png $P/poses/catch_08.png >/dev/null
