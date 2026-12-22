# Pendientes (orden de trabajo)

Vara: que se vea y se juegue al nivel de Commandos 3, con arte e ideas propias, ambientado en 1806.
Método: capturar con las sondas, comparar, corregir lo más flojo y repetir.

1. **Realismo** (en curso): texturas CC0 de Poly Haven (`herramientas/texturas_foto.py`), hojas de ambientCG
   (`herramientas/follaje_foto.py`), piezas 3D CC0 (`herramientas/bajar_modelos.py` + `blender/piezas.py`).
   `construir_nivel.py` anota las piezas en `assets/niveles/las_minas_piezas.json`; falta que `juego.gd` las instancie
   (MultiMesh + `Estilo.material_foto`) y volver a generar el nivel. Después: charcos, manchas de los muros, desgaste de bordes.
2. **Sombras e iluminación**: contacto bajo personajes y objetos, sombras de faroles y árboles, faroles que iluminen de verdad.
3. **Clima**: lluvia con salpicaduras y ondas, mojado con reflejo, chorros de las tejas, niebla baja, viento, relámpagos.
   La lluvia fuerte tapa el ruido de los pasos.
4. **Personajes**: proporciones, caras, pliegues, telas y animaciones.
5. **Funciones**: investigar las de Commandos 3 y pasar las mejores a 1806 (carretas y caballos, cañones que giran y disparan,
   botes, barriles de pólvora, tipos de misión nuevos).
6. **Mouse**: ya no abre un círculo en los techos; lo tapado se ve por silueta o por el corte del edificio. Verificar que se sienta bien.
7. **Entrega**: todas las pruebas y la demo, capturas nuevas, exportación web, video nuevo, ZIP y README con créditos CC0.
