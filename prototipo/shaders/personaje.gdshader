// Acuarela para personajes y objetos sueltos: igual que el nivel, pero marca el esténcil
// con 2 para que las siluetas no rayen por encima de otro personaje.
shader_type spatial;
render_mode cull_disabled;
stencil_mode write, compare_always, 2;

#include "res://shaders/acuarela.gdshaderinc"
