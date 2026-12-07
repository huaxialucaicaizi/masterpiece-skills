#!/usr/bin/env bash
# 拼接成片（3:4 和 9:16）。片段需先用 cut.sh 统一格式；最后一段为回到原作的那段。
# 用法: stitch.sh 输出名前缀 "标题" "副标题" "点题句" 片段1.mp4 片段2.mp4 ... 最后一段.mp4
# 例: stitch.sh 秋千 "世界名画《秋千》" "弗拉戈纳尔 ｜ 约1767年 ｜ 伦敦华莱士收藏馆" "推秋千的人，没看见那只鞋飞向了谁。" m1.mp4 m2.mp4 m3.mp4 m4.mp4 m5.mp4
# 需要: ffmpeg（含 drawtext）、python3、中文字体（Noto CJK / 思源 / 苹方，可用 FONT_TITLE / FONT_BODY 指定路径）
set -e
OUT=$1; TITLE=$2; SUB=$3; LINE=$4; shift 4; CLIPS=("$@"); n=${#CLIPS[@]}
X=0.3; HOLD=2.5
FT=${FONT_TITLE:-$(fc-list :lang=zh file | grep -iE 'serif.*bold|Songti' | head -1 | cut -d: -f1)}
FB=${FONT_BODY:-$(fc-list :lang=zh file | grep -iE 'sans|PingFang|Heiti' | head -1 | cut -d: -f1)}
d() { ffprobe -v error -show_entries format=duration -of csv=p=0 "$1"; }
last=${CLIPS[$((n-1))]}
ffmpeg -v error -y -i "$last" -filter_complex "[0:v]tpad=stop_mode=clone:stop_duration=$HOLD[v];[0:a]apad=pad_dur=$HOLD[a]" -map "[v]" -map "[a]" -c:v libx264 -crf 16 -preset veryfast -c:a aac _last_hold.mp4
CLIPS[$((n-1))]=_last_hold.mp4
ins=""; fc=""; durs=""
for i in "${!CLIPS[@]}"; do ins="$ins -i ${CLIPS[$i]}"; fc="$fc[$i:v]settb=AVTB[v$i];"; durs="$durs$(d ${CLIPS[$i]}),"; done
read -r OFFS T <<< "$(python3 -c "
d=[$durs];x=$X;o=[];t=d[0]
for k in d[1:]: o.append(round(t-x,4)); t=t-x+k
print(','.join(map(str,o)), t)")"
IFS=, read -ra O <<< "$OFFS"
prev="v0"; afc="[0:a]anull[A0];"
for ((i=1;i<n;i++)); do fc="$fc[$prev][v$i]xfade=transition=fade:duration=$X:offset=${O[$((i-1))]}[x$i];"; prev="x$i"
  afc="$afc[A$((i-1))][$i:a]acrossfade=d=$X[A$i];"; done
TC=$(python3 -c "print($T-$HOLD-1.8)"); al="if(lt(t,$TC),0,min(1,(t-$TC)/0.6))"
fc="$fc[$prev]drawbox=y=1090:w=iw:h=350:color=black@0.45:t=fill:enable='gte(t,$TC)',\
drawtext=fontfile=$FT:text='$TITLE':fontsize=72:fontcolor=white:x=(w-text_w)/2:y=1130:alpha='$al',\
drawtext=fontfile=$FB:text='$SUB':fontsize=36:fontcolor=white@0.9:x=(w-text_w)/2:y=1235:alpha='$al',\
drawtext=fontfile=$FT:text='$LINE':fontsize=44:fontcolor=0xFFD9E0:x=(w-text_w)/2:y=1320:alpha='$al',format=yuv420p[v];"
fc="$fc$afc[A$((n-1))]afade=t=out:st=$(python3 -c "print($T-1.5)"):d=1.5,loudnorm=I=-16:TP=-1.5[a]"
ffmpeg -v error -y $ins -filter_complex "$fc" -map "[v]" -map "[a]" -c:v libx264 -crf 19 -preset slow -maxrate 8M -bufsize 16M -c:a aac -b:a 192k -movflags +faststart "${OUT}_3x4.mp4"
ffmpeg -v error -y -i "${OUT}_3x4.mp4" -filter_complex "[0:v]split[a][b];[a]scale=1080:1920:force_original_aspect_ratio=increase,crop=1080:1920,gblur=sigma=40,eq=brightness=-0.12[bg];[bg][b]overlay=0:240,format=yuv420p[v]" -map "[v]" -map 0:a -c:v libx264 -crf 19 -preset slow -maxrate 8M -bufsize 16M -c:a copy -movflags +faststart "${OUT}_9x16.mp4"
rm -f _last_hold.mp4
for f in "${OUT}_3x4.mp4" "${OUT}_9x16.mp4"; do echo "$f $(d "$f")s"; done
