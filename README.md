# RECONQUISTA — sigilo táctico en Buenos Aires, 1806

Proyecto de videojuego de sigilo táctico (en la línea de los clásicos de comandos) ambientado en las Invasiones Inglesas al Río de la Plata.

## Contenido

- `prototipo/` — prototipo jugable de la misión **«Las minas»** (Godot 4.7, renderer Compatibility; modelos generados con Blender). Ver `prototipo/README.md` para controles, sistemas y cómo correr los tests.
- `tratamiento.md` / `.docx` / `.pdf` — tratamiento del proyecto.
- `capturas_nuevas/`, `capturas_tacticas/` y PNG sueltos — capturas del prototipo.

## Abrir y jugar

1. Instalar Godot 4.7 (estándar, no .NET).
2. Abrir `prototipo/project.godot`. La primera vez Godot reimporta los recursos (la carpeta `.godot/` no se versiona).
3. F5 para jugar.

## Exportar para web

```
godot --headless --path prototipo --export-release "Web" ../web/index.html
python3 prototipo/web/preparar_web.py web
```

## Tests

```
RECONQUISTA_SIN_INTRO=1 godot --headless --path prototipo --script tests/test_logica.gd
RECONQUISTA_SIN_INTRO=1 godot --headless --path prototipo --fixed-fps 30 --script tests/test_sistemas.gd
RECONQUISTA_SIN_INTRO=1 godot --headless --path prototipo --fixed-fps 30 --script tests/test_morral.gd
```
