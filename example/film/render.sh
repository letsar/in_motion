#!/bin/bash
# Renders every image of the README into doc/. Needs macOS, for its fonts, and
# ffmpeg. Run it from example/: film/render.sh
set -euo pipefail

mkdir -p build/film

film() {
  FILM="build/film/$1" flutter test "film/$2_test.dart"
}

# gif <film> <image> <colours> <filters> [options of ffmpeg]
gif() {
  local palette="palettegen=max_colors=$3:stats_mode=full"
  local use="paletteuse=dither=none:diff_mode=rectangle"
  ffmpeg -v error -y "${@:5}" -i "build/film/$1" \
    -vf "$4,split[a][b];[a]${palette}[p];[b][p]${use}" "../doc/$2.gif"
}

film banner.mkv banner
film comparison.mkv comparison
film formations.mkv formations
film film.mkv film

gif banner.mkv banner 96 "scale=1200:-1:flags=lanczos"
gif comparison.mkv comparison 96 "scale=800:-1:flags=lanczos"
gif formations.mkv formations_small 64 "fps=20,scale=400:-1:flags=lanczos"

# Parts of the film, without its caption.
part="crop=1080:1120:0:0,fps=20,scale=360:-2:flags=lanczos"
gif film.mkv rearrange 96 "$part" -ss 1.8 -t 3.2
gif film.mkv drag 96 "$part" -ss 4.8 -t 2.7
gif film.mkv open 96 "$part" -ss 8.5 -t 4
gif film.mkv fly 96 "$part" -ss 13.4 -t 2.9
