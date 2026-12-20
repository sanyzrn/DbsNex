#!/bin/bash
set -eu
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
g++ -O3 -std=c++17 relief.cpp -o "$tmp/peak"
"$tmp/peak" | ffmpeg -loglevel error -y -f rawvideo -s 1600x544 -pix_fmt ya8 -i - -start_number 0 -pix_fmt ya8 "../../apps/client/assets/damavand/%d.png"
