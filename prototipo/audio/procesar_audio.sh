#!/bin/bash
# Normaliza el audio crudo de ElevenLabs (audio/crudo) a OGG en assets/audio.
set -e
cd "$(dirname "$0")/.."
SAL=assets/audio
mkdir -p $SAL/sfx $SAL/voces $SAL/musica
norm() { ffmpeg -v error -y -i "$1" -af "loudnorm=I=$3:TP=-1.5:LRA=11" -ar 44100 -c:a libvorbis -q:a 5 "$2"; }
for f in audio/crudo/sfx/*.mp3; do
  n=$(basename "$f" .mp3)
  case $n in ambiente_*) I=-27 ;; paso_barro|lluvia_charco|papel) I=-24 ;; *) I=-18 ;; esac
  norm "$f" $SAL/sfx/$n.ogg $I
done
for f in audio/crudo/voces/*.mp3; do norm "$f" $SAL/voces/$(basename "$f" .mp3).ogg -17; done
for f in audio/crudo/musica/*.mp3; do norm "$f" $SAL/musica/$(basename "$f" .mp3).ogg -22; done
# los pasos: se corta la grabación en golpes sueltos
python3 - <<'PY'
import subprocess, re
src = "assets/audio/sfx/paso_barro.ogg"
out = subprocess.run(["ffmpeg", "-i", src, "-af", "silencedetect=noise=-38dB:d=0.08", "-f", "null", "-"], capture_output=True, text=True).stderr
ini = [float(x) for x in re.findall(r"silence_end: ([0-9.]+)", out)]
dur = float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", src], capture_output=True, text=True).stdout)
ini = [0.0] + ini if not ini or ini[0] > 0.15 else ini
n = 0
for a in ini:
    if a + 0.12 < dur and n < 4:
        n += 1
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", str(max(0, a - 0.02)), "-t", "0.32", "-i", src,
                        "-af", "afade=t=out:st=0.24:d=0.08", "-c:a", "libvorbis", "-q:a", "5", f"assets/audio/sfx/paso_{n}.ogg"])
print("pasos:", n, ini)
PY
echo AUDIO OK
