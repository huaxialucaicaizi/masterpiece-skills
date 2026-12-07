#!/usr/bin/env bash
# 截取并统一一个片段: cut.sh 输入.mp4 输出.mp4 "起-止" ["起-止" ...]   （止 可写 end）
# 例: cut.sh seg3.mp4 m3.mp4 0.3-2.5 3.9-end
set -e
in=$1; out=$2; shift 2
N="scale=1080:1440:flags=lanczos,setsar=1,fps=24,format=yuv420p"
A="aresample=48000,aformat=channel_layouts=stereo"
fc=""; vl=""; i=0
for r in "$@"; do s=${r%-*}; e=${r#*-}; et=""; [ "$e" != "end" ] && et=":end=$e"
  fc="$fc[0:v]trim=start=$s$et,setpts=PTS-STARTPTS[v$i];[0:a]atrim=start=$s$et,asetpts=PTS-STARTPTS[a$i];"; vl="$vl[v$i][a$i]"; i=$((i+1)); done
ffmpeg -v error -y -i "$in" -filter_complex "${fc}${vl}concat=n=$i:v=1:a=1[cv][ca];[cv]$N[v];[ca]$A[a]" -map "[v]" -map "[a]" -c:v libx264 -crf 16 -preset veryfast -c:a aac -b:a 192k "$out"
