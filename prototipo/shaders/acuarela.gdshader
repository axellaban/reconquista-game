// Acuarela: pigmento sobre texturas propias pintadas (herramientas/texturas.py), relieve
// real por normales y luz en bandas suaves. Lo usan el nivel, los barcos y los personajes.
shader_type spatial;
render_mode cull_disabled;
stencil_mode write, compare_always, 1;

#include "res://shaders/acuarela.gdshaderinc"
