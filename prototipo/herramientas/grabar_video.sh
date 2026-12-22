#!/bin/bash
# Graba el video de juego sin cortes (unos 2:25) con la imagen de escritorio. Hace falta placa de video, Godot 4.7 y ffmpeg.
#   bash herramientas/grabar_video.sh /ruta/a/godot [salida.mp4]
set -e
cd "$(dirname "$0")/.."
GODOT="${1:-godot}"; SALIDA="${2:-../reconquista_gameplay.mp4}"; AVI="$(mktemp -d)/demo.avi"
"$GODOT" --headless --path . --import
"$GODOT" --path . --write-movie "$AVI" --fixed-fps 30 --script res://tests/demo.gd
ffmpeg -v error -y -i "$AVI" -c:v libx264 -crf 18 -pix_fmt yuv420p -c:a aac -b:a 192k -movflags +faststart -map_metadata -1 "$SALIDA"
rm -f "$AVI"; echo "Listo: $SALIDA"
