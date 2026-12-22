@echo off
rem Graba el video de juego sin cortes. Uso: herramientas\grabar_video.bat C:\ruta\Godot_v4.7.exe
cd /d "%~dp0.."
"%~1" --headless --path . --import
"%~1" --path . --write-movie "%TEMP%\demo.avi" --fixed-fps 30 --script res://tests/demo.gd
ffmpeg -v error -y -i "%TEMP%\demo.avi" -c:v libx264 -crf 18 -pix_fmt yuv420p -c:a aac -b:a 192k -movflags +faststart -map_metadata -1 ..\reconquista_gameplay.mp4
del "%TEMP%\demo.avi"
echo Listo: ..\reconquista_gameplay.mp4
