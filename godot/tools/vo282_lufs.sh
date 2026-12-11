#!/bin/bash
## vo282 step 1: integrated LUFS, true peak and length of one voice file (ffmpeg ebur128). ls audio/voice*/*.{ogg,mp3} | xargs -P4 -n1 tools/vo282_lufs.sh > /tmp/vo/lufs.tsv
f="$1"
out=$(ffmpeg -nostats -hide_banner -i "$f" -af ebur128=peak=true -f null - 2>&1 | tail -14)
I=$(echo "$out" | grep -m1 " I:" | awk '{print $2}')
P=$(echo "$out" | grep -m1 "Peak:" | awk '{print $2}')
D=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$f")
echo "$f	$I	$P	$D"
