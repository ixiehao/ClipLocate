#!/bin/sh
# Create a repeatable preview / indexing matrix from the existing synthetic MP4 fixture.
set -eu
if [ "$#" -ne 2 ] || [ ! -s "$1" ]; then
    printf '%s\n' 'Usage: sh tools/create-format-fixtures.sh SAMPLE_MP4 OUTPUT_DIRECTORY' >&2
    exit 2
fi
source=$1
output=$2
mkdir -p "$output"
encode() {
    name=$1
    shift
    ffmpeg -nostdin -hide_banner -loglevel error -y -i "$source" -t 3 -an -threads 2 "$@" "$output/$name"
}
encode h264.mp4 -c:v copy
encode h264.mov -c:v copy
encode h264.mkv -c:v copy
encode h264.m4v -c:v copy
encode h264.ts -c:v copy
encode hevc.mp4 -c:v libx265 -preset ultrafast -x265-params 'pools=2:frame-threads=1' -tag:v hvc1
encode prores.mov -c:v prores_ks -profile:v 1
encode mpeg4.avi -c:v mpeg4
encode mjpeg.avi -c:v mjpeg
encode mpeg2.mpg -c:v mpeg2video
encode vp8.webm -c:v libvpx -deadline realtime
encode vp9.webm -c:v libvpx-vp9 -deadline realtime
if ffmpeg -hide_banner -encoders 2>/dev/null | grep -q 'libsvtav1'; then
    encode av1.mkv -c:v libsvtav1 -preset 12
else
    encode av1.mkv -c:v libaom-av1 -cpu-used 8
fi
encode flv.flv -c:v flv
encode wmv.wmv -c:v wmv2
encode h264.mp4v -c:v copy -f mp4
