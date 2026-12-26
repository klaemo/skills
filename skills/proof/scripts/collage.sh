#!/bin/sh
# Puts captures side by side, each under its label, at the same height.
# collage.sh <out.png> <label> <image> [<label> <image>]...
set -eu
[ $# -ge 3 ] && [ $(($# % 2)) -eq 1 ] || { sed -n '2,3p' "$0" >&2; exit 2; }

out=$1; shift
dir=$(mktemp -d); trap 'rm -r "$dir"' EXIT
height=0; n=$(($# / 2)); i=0
for arg in "$@"; do
  i=$((i + 1))
  [ $((i % 2)) -eq 0 ] || continue
  h=$(ffprobe -v error -select_streams v:0 -show_entries stream=height -of csv=p=0 "$arg")
  [ "$h" -gt "$height" ] && height=$h
done

graph=; pads=; k=0
while [ $# -gt 0 ]; do
  printf %s "$1" > "$dir/$k.txt"
  cp "$2" "$dir/$k.img"
  graph="$graph[$k:v]scale=-2:$height,pad=iw+24:ih+68:12:56:white,drawtext=expansion=none:textfile=$dir/$k.txt:x=12:y=14:fontsize=28:fontcolor=black[p$k];"
  pads="$pads[p$k]"; k=$((k + 1)); shift 2
done

set --
k=0; while [ $k -lt $n ]; do set -- "$@" -i "$dir/$k.img"; k=$((k + 1)); done
[ $n -gt 1 ] && graph="$graph${pads}hstack=inputs=$n" || graph="${graph%\[p0\];}"
ffmpeg -v error -y "$@" -filter_complex "$graph" -frames:v 1 "$out"
echo "$out"
