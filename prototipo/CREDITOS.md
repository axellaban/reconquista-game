# Créditos y licencias de terceros

- **Godot Engine 4.7** — MIT. https://godotengine.org
- **Blender 5.3** — GPL (herramienta; los archivos generados son nuestros). https://blender.org
- **Universal Animation Library**, Quaternius — CC0 1.0 (maniquí y animaciones de los
  personajes; recoloreados y con accesorios agregados). `assets/personajes/ual/LICENSE`
- **Archivo**, Omnibus-Type (Buenos Aires) — SIL Open Font License 1.1. `assets/fuentes/OFL.txt`
- **Poly Haven** — CC0 1.0. Texturas fotográficas de las superficies (`assets/texturas/`, lista en
  `herramientas/texturas_foto.py`) y muebles y utensilios escaneados (`assets/piezas/`). https://polyhaven.com
- **ambientCG** — CC0 1.0. Hojas fotografiadas con las que se armó el follaje. https://ambientcg.com
- **MakeHuman / MPFB2** — datos anatómicos CC0 1.0 (malla base, formas y pesos) sobre los que se modelaron
  los personajes. `herramientas/humano.py`
- **Voces, efectos de sonido y música**: generados para el proyecto con **ElevenLabs**
  (text-to-speech multilingüe, sound generation y music), con voces de su biblioteca
  pública. El uso comercial está cubierto por el plan pago con el que se generaron. Los
  textos, el guion y la mezcla (normalización con ffmpeg/loudnorm) son del proyecto.
  Guion y parámetros en `audio/generar_audio.py`.
- **ffmpeg** — LGPL/GPL (herramienta de procesamiento de audio).
- Algoritmo de línea en grilla según el artículo "Line drawing on a grid" de Red Blob Games.

- **Rufina, los vecinos, las vecinas y el caldero**: modelado propio (`blender/personajes.py`, `blender/caldero.py`) sobre las formas
  anatómicas CC0 de MakeHuman.
- **Animales** (caballo, perro, gatos, gallinas, ratas, palomas), **barcos** y sus animaciones: modelado propio con
  `blender/animales.py` y `blender/barcos.py`. Las rocas del río, `blender/roca.py`. Los sonidos del río están
  sintetizados en `audio/rio.py`. Los sonidos de animales y puertas están sintetizados en `audio/animales.py`.

Todo el resto (código, shaders, mapa, generadores de Blender y textos) es original del proyecto.
