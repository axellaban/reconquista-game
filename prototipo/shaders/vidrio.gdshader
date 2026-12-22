// Panel de vidrio oscuro: desenfoca lo que hay atrás y lo tiñe. El color y las esquinas salen del StyleBox.
shader_type canvas_item;

uniform sampler2D pantalla : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float tinte = 0.74;      // la opacidad con que se definió el fondo del panel

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * 5.0;
	vec3 b = vec3(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			b += textureLod(pantalla, SCREEN_UV + vec2(float(x), float(y)) * px, 3.0).rgb;
		}
	}
	float mascara = clamp(COLOR.a / tinte, 0.0, 1.0);
	COLOR = vec4(mix(b / 9.0, COLOR.rgb, tinte), mascara);
}
