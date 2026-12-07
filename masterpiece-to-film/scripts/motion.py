#!/usr/bin/env python3
"""打出视频每 0.125 秒的画面变化量（0–255 的平均像素差）。
用法: python3 motion.py 片段.mp4 [阈值，默认 1.5]
连续低于阈值的区间 = 人物基本没动，是剪辑时要剪掉的候选（结尾故意定格的除外）。"""
import subprocess, sys, json
import numpy as np
f = sys.argv[1]; th = float(sys.argv[2]) if len(sys.argv) > 2 else 1.5
r = subprocess.run(["ffprobe","-v","error","-select_streams","v","-show_entries","stream=r_frame_rate","-of","json",f],capture_output=True,text=True)
num, den = json.loads(r.stdout)["streams"][0]["r_frame_rate"].split("/"); fps = float(num)/float(den)
w, h = 96, 128
raw = subprocess.run(["ffmpeg","-v","error","-i",f,"-vf",f"scale={w}:{h},format=gray","-f","rawvideo","-"],capture_output=True).stdout
a = np.frombuffer(raw, np.uint8).reshape(-1, h, w).astype(float)
d = np.abs(np.diff(a, axis=0)).mean(axis=(1, 2))
step = max(1, round(fps / 8))
print(f"{f}  fps={fps:g}")
print(" ".join(f"{i/fps:.2f}:{d[i]:.1f}" for i in range(0, len(d), step)))
still, start = [], None
for i, v in enumerate(d):
    if v < th and start is None: start = i
    if (v >= th or i == len(d)-1) and start is not None:
        if (i - start) / fps >= 0.3: still.append((start/fps, i/fps))
        start = None
print("静止区间(≥0.3秒):", ", ".join(f"{s:.2f}-{e:.2f}" for s, e in still) or "无")
