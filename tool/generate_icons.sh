#!/usr/bin/env bash
# Regenerates all launcher icons and the in-app wordmark asset from remmy.svg
# (the single source of truth for the logo). Requires ImageMagick with an
# SVG delegate (librsvg). Run from the repository root after editing remmy.svg.
set -euo pipefail
cd "$(dirname "$0")/.."

BG="#FA5805"
MASTER=/tmp/remmy-icon-master-1024.png
INNER=/tmp/remmy-icon-inner.png

# Rounded orange canvas with the logo at 80% (more orange border around it).
magick -size 1024x1024 xc:none -fill "$BG" \
  -draw "roundrectangle 0,0 1023,1023 190,190" /tmp/remmy-icon-bg.png
magick remmy.svg -resize 820x820! "$INNER"
magick /tmp/remmy-icon-bg.png "$INNER" -gravity center -composite "$MASTER"

gen() { # density size
  magick "$MASTER" -resize ${2}x${2}! "android/app/src/main/res/mipmap-$1/ic_launcher.png"
  cp "android/app/src/main/res/mipmap-$1/ic_launcher.png" \
     "android/app/src/main/res/mipmap-$1/ic_launcher_round.png"
}
gen mdpi 48
gen hdpi 72
gen xhdpi 96
gen xxhdpi 144
gen xxxhdpi 192

# Adaptive-icon foregrounds: logo at 62% inside the 108dp canvas (safe zone).
gen_fg() { # density canvas
  local inner=$(( $2 * 62 / 100 ))
  local off=$(( ($2 - inner) / 2 ))
  magick remmy.svg -resize ${inner}x${inner}! "$INNER"
  magick -size ${2}x${2} xc:none "$INNER" -geometry +${off}+${off} -composite \
    "android/app/src/main/res/mipmap-$1/ic_launcher_foreground.png"
}
gen_fg mdpi 108
gen_fg hdpi 162
gen_fg xhdpi 216
gen_fg xxhdpi 324
gen_fg xxxhdpi 432

# In-app wordmark asset.
echo "Icons regenerated from remmy.svg"
