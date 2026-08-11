#!/bin/sh
set -eu

source_svg=${1:-Assets/weather-glass.svg}
output_icns=${2:-Assets/apple-weather.icns}
iconset=$(mktemp -d "${TMPDIR:-/tmp}/apple-weather-icon.XXXXXX")/apple-weather.iconset
trap 'rm -rf "$(dirname "$iconset")"' EXIT

if ! command -v rsvg-convert >/dev/null 2>&1; then
  echo "rsvg-convert is required (brew install librsvg)." >&2
  exit 1
fi

mkdir -p "$iconset"
render() {
  pixels=$1
  file=$2
  rsvg-convert --width "$pixels" --height "$pixels" "$source_svg" > "$iconset/$file"
}

render 16 icon_16x16.png
render 32 icon_16x16@2x.png
render 32 icon_32x32.png
render 64 icon_32x32@2x.png
render 128 icon_128x128.png
render 256 icon_128x128@2x.png
render 256 icon_256x256.png
render 512 icon_256x256@2x.png
render 512 icon_512x512.png
render 1024 icon_512x512@2x.png

iconutil --convert icns --output "$output_icns" "$iconset"
echo "Built $output_icns"
