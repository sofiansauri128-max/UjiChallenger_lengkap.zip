#!/bin/sh
# Membuat ulang GLB dan peta kilap dari file asli. Perlu: python3, numpy, pillow.
set -e
cd "$(dirname "$0")"
unzip -oq ../asli/16challengervehicles_extracted.zip
mkdir -p _glb ../model ../peta
python3 1_konversi.py
python3 2_animasi.py
cp _glb/*.glb ../model/
rm -f ./*.yft ./*.ytd
rm -rf _glb
