#!/usr/bin/env bash
# Refresh the bundled, anonymous gallery proofs after changing paper artwork.
# From flutter_app run KHATTATI_PRINT_PROOFS=... flutter test test/designs_test.dart
# followed by bash tool/gallery_thumbnails.sh with the same output directory.
set -euo pipefail
proofs="${KHATTATI_PRINT_PROOFS:?Select the proof directory from designs_test.dart}"
mkdir -p assets/gallery
for image in "$proofs"/{day,year}-*.png; do
  name="$(basename "$image" .png)"
  convert "$image" -resize 320x -quality 84 "assets/gallery/$name.webp"
done
