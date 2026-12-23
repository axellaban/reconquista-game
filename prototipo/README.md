# Reconquista · prototipo de tres misiones

Sigilo y táctica en el Buenos Aires de 1806 y 1807. Bautista (el Pocero) cava desde el sótano
de una casa alquilada hasta debajo de la cuadra de la Ranchería y coloca la pólvora;
Benito (el Aguatero) pasa disfrazado por la calle y distrae a los soldados. En la segunda misión,
de día, los dos roban un libro de señas y cruzan el río en bote. En la tercera, con Rufina (la Pulpera),
arman la defensa de una calle y la sostienen contra las columnas inglesas. Hecho con
**Godot 4.7**, **Blender 5.3** y audio generado con **ElevenLabs**.

## Qué hay en esta versión
- **Flujo completo**: título → intro narrada (5 planos) → briefing → misión → final
  cinemático (alba del 12 de agosto, campanas y voladura) → puntaje con estrellas y nota histórica.
- **Tres misiones**: "Las minas" (noche, ciudad, lluvia), "La seña del río" (día, playa y fondeadero) y "La Defensa" (5 de julio
  de 1807, de la madrugada al sol). Se eligen en el
  título y al ganar la primera se pasa a la segunda, que recuerda cómo se ganó: por el techo hay un centinela más,
  con la mina falta el oficial y con el carro a Benito lo reconocen de cerca.
- **El río**: un bote que se maneja remando. Despacio no se oye; apurado, los remos hacen ruido. Echados en el fondo o entre
  los juncos no los ven. Dos lanchas inglesas patrullan y persiguen; se las desvía con una piedra o con una seña falsa en
  el mástil, y se las hunde con el cañón de la playa. Tres maneras de cruzar: con la seña, por los juncos o a remo abierto.
- **La Defensa, preparar y ejecutar**: tres minutos para armar la calle con lo que hay (17 lugares: zanjas, barricadas,
  calderos, vecinos en las azoteas y una mina; cada obra lleva tiempo, manos y materiales) y después tres oleadas de infantería en
  formación. Cada columna tiene ánimo: baja con las bajas, el agua hirviendo, la metralla o sin su oficial, y en cero se rinde
  entera. Los ingleses contestan: cargan, tiran a las azoteas y rompen la barricada a culatazos. El sol sale durante la batalla.
- **Rufina, la Pulpera**: tercer personaje. Llama a un soldado y se lo lleva (F), le sirve caña hasta que se duerme (H) y en
  La Defensa encierra en su casa a los que se quedan atrás.
- **Sigilo sistémico**: las campanas de la iglesia tapan el ruido de la pala (cada 38 s,
  durante 8 s); el sereno recorre la calle con su farol y canta la hora; un perro duerme en
  el patio vecino y ladra si te acercás; Benito, vestido de aguatero, es invisible para los
  soldados si camina tranquilo por la calle y puede ofrecerles agua (H) para entretenerlos.
- **Táctica a lo Commandos, sin muertes**: Bautista noquea (X) y carga cuerpos (V); Benito
  ata (X). Los cuerpos se esconden en barriles y carretas, y los comandos también (Z). Un
  soldado que ve a un compañero tirado da la alarma; uno noqueado que nadie ató se despierta.
  **Alarma escalonada**: tambores, música de alarma, dos refuerzos por vez desde el portón de
  la Ranchería, búsqueda por las calles y mosquetes que apuntan (línea roja) y disparan.
  Cada comando aguanta heridas (corazones) con unos segundos de gracia entre una y otra: la
  misión solo se pierde si descubren la mina o si los atrapan.
- **Guía jugable**: los primeros minutos enseñan haciendo (mirar, disfrazarse, distraer, esconderse, cavar,
  frenar a tiempo), con la marca en el lugar del mundo. Se puede saltar y se vuelve a ver desde el menú.
- **Tres maneras de ganar**: por abajo (el túnel), por arriba (Bautista tira una soga de techo a techo y baja la
  pólvora por la claraboya) o por la puerta (la pólvora viaja en el carro del aguatero). Cada una tiene su final y
  deja una consecuencia para la misión siguiente.
- **Soldados que se coordinan**: se reparten la búsqueda y cierran por los costados, revisan los escondites, piden
  compañía si oyen dos veces lo mismo, notan un puesto vacío y una puerta que se mueve sola.
- **La seña**: Shift + cualquier orden la deja preparada (marca azul en el mundo); T da la seña
  y todos actúan a la vez. Selección por caja y con Ctrl, camino y destino dibujados.
- **Información**: pasar el ratón sobre un soldado muestra su ronda y su estado (y qué
  acción hace el clic); Alt muestra escondites, trampillas, escaleras y todas las rondas;
  flechas en el borde avisan de soldados que sospechan o buscan fuera de cámara;
  "¡LO VEN!" parpadea en el retrato de quien está siendo visto.
- **El oficial**: patrulla la calle principal, no se deja engañar por el disfraz de aguatero ni
  acepta agua. **Huellas**: con la garúa, el barro guarda las pisadas y los soldados las siguen.
  La casa alquilada es el refugio: los soldados no entran y lo que pasa adentro no se ve.
- **Campanas a pedido** (B, una vez por misión), **guardado rápido** (F5/F9 y desde el menú),
  **tres dificultades** (visión, oído, heridas, tiempo de desmayo, puntería y refuerzos) y
  pantalla final con estadísticas y menciones.
- **Sonido**: 28 efectos, 82 líneas de voz (narrador, protagonistas, sereno y soldados
  ingleses en inglés con subtítulos), 4 temas musicales (incluida la de alarma); audio 3D posicional, ambiente que
  cambia al bajar al túnel y filtro de "tierra" en el subsuelo.
- **Imagen realista**: revoques, ladrillo, tejas, madera y tierra fotográficos con relieve y rugosidad,
  piezas y follaje escaneados, luz física con sombras de luna y de cada farol, oclusión, resplandor en las
  ventanas y ciudad de fondo con iglesia y campanario.
- **Personajes con anatomía real**: cuerpo y rostro distintos para cada uno (hay dos infantes que se alternan),
  ropa cortada sobre ese cuerpo, piel que deja pasar la luz, esperas naturales y retratos sacados del mismo modelo.
- **Render actual (escritorio, Forward+)**: luz rebotada, niebla con volumen, reflejos en lo mojado, antialias
  temporal, profundidad de campo al acercarse y cámara con perspectiva. La versión web usa Compatibility.
- **Mundo vivo**: una patrulla de dragones a caballo (no se la voltea de un golpe, pero una piedra a los pies del
  caballo o un estallido lo encabrita, tira al jinete y el animal dispara calle abajo; el dragón va a buscarlo y
  vuelve a montar), perro, gatos, ratas, gallinas que cacarean si las espantás y palomas que levantan vuelo.
  Por las escaleras suben los dos a las azoteas, de a uno y peldaño por peldaño (también la del sótano, con su tapa que se levanta), y lo que
  tiraste o dejaste en el piso se vuelve a levantar con un clic.
  Las puertas se abren solo ante quien las va a cruzar y se cierran solas, y cerradas tapan la vista. Los soldados siguen con la mirada lo que
  les llama la atención; los estallidos tiran cuerpos, tablas y cascotes con física.
- **Clima**: garúa, aguacero, relámpagos, viento en los árboles, niebla baja, charcos y paredes mojadas.
  La lluvia fuerte tapa el ruido de los pasos y de la pala.
- **Máquinas y pólvora de 1806**: el carro del aguatero se empuja y sirve de cobertura móvil, los barriles de pólvora
  se encienden con mecha y el cañón se carga, se apunta y se dispara. **Al acecho** (N): pegado a la esquina,
  el comando reduce al primer soldado que pasa.
- **El Río de la Plata a pocas cuadras**: agua barrosa "color de león" con camino de luna y
  espuma contra la tosca; la flota británica fondeada lejos de la costa (fragatas y bergantines
  con faroles de popa reflejados) y botes; la barranca, la Alameda con sus árboles, bancos y
  faroles, el Fuerte con bastiones, garitas y cañones, carretas de ruedas enormes con bueyes
  metidas en el agua y lavanderas sobre la tosca.
- **Interiores y tejados**: casas de cal ocre, rosa, celeste y blanca con postigos verdes;
  camas, mesas con mate y vela, baúles, aparadores, literas y armeros en la cuadra, mostrador
  de pulpería con botellas y barriles; techos de teja española; velas que titilan adentro.
- **Morral, bolsillos y señuelos**: cada comando lleva un morral (Bautista tabaco negro, Benito
  un frasco de ginebra). R revisa los bolsillos de un soldado desmayado o atado (tabaco, ginebra;
  el oficial lleva la **orden de guardia**, y leerla deja a la vista todas las rondas). J/K deja
  o tira a pocos metros ginebra o tabaco: el primer soldado que lo ve va a buscarlo; con el tabaco
  se queda fumando sin ver ni oír, con la ginebra queda borracho (ve a la mitad, oye poco, camina
  lento). El oficial no cae en vicios.
- **Luz y sombra**: el juego calcula un mapa de luz con cada farol, vela y pared. En lo oscuro los
  soldados ven a menos distancia y tardan más en reconocer; la ficha de cada personaje muestra cuánta
  luz le da. Benito apaga faroles (L, o clic en el farol) y una piedra bien tirada los rompe; el sereno
  deja la ronda para volver a encenderlos, y mientras Benito manipula un farol el disfraz no alcanza.
- **Azoteas vivas**: medianeras, ropa tendida, tinajas, malvones, claraboyas, un palomar.
- **Seis desafíos** opcionales por misión, para volver a jugarla de otra manera.
- **Interfaz actual**: paneles de vidrio oscuro, retratos en 3D, íconos y cursores propios, plano de la misión (M).
- **Calidad gráfica** alta, media o baja. La nitidez del 3D se acomoda sola para mantener la fluidez sin apagar
  efectos, y el menú tiene un medidor de rendimiento.
- **Movimiento realista**: aceleración y frenado, caminos suavizados, tres posturas (de pie,
  agachado, cuerpo a tierra: casi invisible pero lentísimo) y animación al ritmo de la velocidad.

## Jugar
- Abrí el proyecto con Godot 4.7 (renderer Forward+; pide Vulkan, D3D12 o Metal) y apretá F5.
- Controles: clic elige y mueve (doble clic corre) · arrastrar elige a los dos · Ctrl+clic suma ·
  clic sobre un soldado: golpear, atar o cargar · clic derecho cancela · 1/2 personaje ·
  Tab cambia de nivel (azoteas, calle y casas, sótano y túnel; el corte de la derecha muestra quién está en cada uno) · **Bautista**: F cavar, G pólvora, X golpear, V cargar/soltar,
  Z esconderse · **Benito**: F silbar, G piedra, H agua, X atar, Z esconderse · los dos: N al acecho · Shift+orden
  prepara, T da la seña · R revisar bolsillos · J ginebra · K tabaco · B campanas · L apagar farol (Benito) · M plano · Alt ver todo · F1 controles · F5/F9 guardar/cargar ·
  Espacio pausa táctica · Esc menú · R reintentar · C postura (agachado / cuerpo a tierra).
- En el río: B (o clic en el bote) sube y baja · clic en el agua rema, doble clic rema fuerte · C se echan en el fondo ·
  clic en el libro, el mástil o el cañón los usa.
- En La Defensa: clic en un ícono manda al elegido a trabajar ahí (dos rinden más) · en la batalla, un clic en vecinos, caldero o
  mina los usa · G cañón (Bautista) o piedra (Benito) · F llamar (Rufina) · Enter adelanta la batalla.
- Cámara: mouse contra el borde, WASD o flechas desplazan (Shift, más rápido) · arrastrar con el botón derecho agarra
  el mapa · rueda acerca hacia el mouse ·
  en Mac, con el trackpad: dos dedos mueven el mapa y el pellizco acerca (se puede cambiar en el menú) · Ctrl apretado y mover el mouse gira libre en 360° e inclina
  (también el botón del medio) · Q/E gira 90° · clic en el mapita lleva ahí · doble 1/2 o doble clic en el retrato va al personaje · Inicio: vista normal
  en el elegido · F3 lo sigue · el empuje del borde se apaga en el menú.
- Visualización: los edificios se abren por nivel como una casa de muñecas y el que taparía la calle baja sus muros
  (se ve el ladrillo del corte); siluetas de soldados tapados (rojas), comandos (celestes) y sereno (ámbar).

## Un solo archivo manda: `misiones/las_minas.txt`, `misiones/el_rio.txt` y `misiones/la_defensa.txt`
Cada mapa (superficie, azotea, subsuelo y entidades) está escrito como texto legible.
Blender construye el arte del nivel con ese archivo y Godot usa el mismo archivo para
la lógica: cambiás una pared y se actualizan las dos cosas.

## Reconstruir el arte con Blender
```
blender -b --python blender/construir_nivel.py -- misiones/las_minas.txt assets/niveles/las_minas.glb
blender -b --python blender/construir_rio.py -- misiones/el_rio.txt assets/niveles/el_rio.glb
blender -b --python blender/construir_defensa.py -- misiones/la_defensa.txt assets/niveles/la_defensa.glb
blender -b --python blender/caldero.py -- assets/piezas_obra/caldero.glb
blender -b --python blender/roca.py -- assets/piezas/roca.glb
blender -b --python blender/personajes.py -- assets/personajes/ual/AnimationLibrary_Godot_Standard.gltf assets/personajes
blender -b --python blender/animales.py -- assets/animales
python3 audio/animales.py assets/audio/sfx            # caballo, gallina, gato, palomas y puertas, sintetizados
python3 audio/rio.py                                 # ambiente del río, remos y chapuzón, sintetizados
blender -b --python blender/carro.py -- assets/piezas assets/texturas
python3 herramientas/texturas_foto.py                # texturas fotográficas CC0
python3 herramientas/humano.py                       # datos anatómicos CC0 -> blender/fuente/humano_cc0.npz
python3 herramientas/iconos.py assets/ui             # íconos y cursores SVG
```
La paleta vive en `blender/comun.py` (en sRGB, como se ve en pantalla).

## Tests
```
godot --headless --path . --script res://tests/test_logica.gd
RECONQUISTA_SIN_INTRO=1 PRUEBA=victoria godot --headless --path . --script res://tests/test_mision.gd
RECONQUISTA_SIN_INTRO=1 PRUEBA=ruido    godot --headless --path . --script res://tests/test_mision.gd
RECONQUISTA_SIN_INTRO=1 godot --headless --path . --script res://tests/test_sistemas.gd
RECONQUISTA_SIN_INTRO=1 godot --headless --path . --script res://tests/test_morral.gd
RECONQUISTA_SIN_INTRO=1 godot --headless --path . --script res://tests/test_luz.gd
RECONQUISTA_SIN_INTRO=1 godot --headless --path . --fixed-fps 30 --script res://tests/test_vivo.gd
RECONQUISTA_SIN_INTRO=1 godot --headless --path . --fixed-fps 30 --script res://tests/test_detalles.gd
RECONQUISTA_SIN_INTRO=1 godot --headless --path . --fixed-fps 30 --script res://tests/test_camara.gd
RECONQUISTA_SIN_INTRO=1 godot --headless --path . --fixed-fps 30 --script res://tests/test_rio.gd        # la misión del río, sistemas y partida entera
RECONQUISTA_SIN_INTRO=1 godot --headless --path . --fixed-fps 30 --script res://tests/test_defensa.gd    # obras, batalla, guardado, ganar y perder
PLAN=bueno DIF=1 SEMILLA=1 godot --headless --path . --fixed-fps 30 --script res://tests/bot_defensa.gd  # juega La Defensa sola, para medir el equilibrio
godot --headless --path . --fixed-fps 30 --script res://tests/test_recorrido.gd                          # de una misión a la otra, con intro y final
RECONQUISTA_SIN_INTRO=1 godot --headless --path . --fixed-fps 30 --script res://tests/test_choques.gd
RECONQUISTA_SIN_INTRO=1 godot --headless --path . --fixed-fps 30 --script res://tests/test_rutas.gd      # techo, carro y guía
RECONQUISTA_SIN_INTRO=1 godot --headless --path . --fixed-fps 30 --script res://tests/test_cuadrilla.gd  # soldados coordinados
RECONQUISTA_SIN_INTRO=1 CAPTURAS_DIR=/tmp/tactica xvfb-run godot --path . --audio-driver Dummy --script res://tests/galeria_tactica.gd
CAPTURAS_DIR=/tmp/capturas xvfb-run godot --path . --resolution 1600x900 --script res://tests/capturas.gd
CAPTURAS_DIR=/tmp/galeria xvfb-run godot --path . --audio-driver Dummy --resolution 1600x900 --script res://tests/galeria.gd
DEMO_RAPIDO=1 godot --headless --path . --script res://tests/demo.gd
```
`test_choques.gd` recorre todos los caminos posibles y un minuto y medio de patrullas midiendo, contra la
huella real de las mallas, que nadie atraviese muebles, cañones, carros, postes ni a otra persona.

`test_sistemas.gd` recorre noquear → atar → cargar → esconder, la seña, las huellas, el cuerpo
descubierto (alarma sin derrota), heridas, guardar y cargar, y la captura.
`demo.gd` juega la partida completa, de la pantalla de título a la voladura (unos 2:15):
emboscada al oficial en la puerta, lo atan dentro de la casa, Benito distrae al centinela y apaga un farol,
Bautista cava con las campanas y vuelven.
Con el Movie Maker de Godot graba el video de gameplay sin cortes:
```
bash herramientas/grabar_video.sh /ruta/a/godot          # Windows: herramientas\grabar_video.bat C:\ruta\Godot.exe
```

## Audio
```
ELEVENLABS_API_KEY=... python3 audio/generar_audio.py   # genera audio/crudo/*.mp3
bash audio/procesar_audio.sh                            # normaliza a OGG en assets/audio/
```
`test_mision` juega la misión sola: "victoria" la gana, "ruido" comprueba que los guardias
oyen la excavación y descubren la mina.

## Export web
```
godot --headless --path . --export-release "Web" ../web/index.html
python3 web/preparar_web.py ../web
```
`preparar_web.py` comprime el wasm y el pck (gzip y base64 en `.txt`) para que entren en
el hosting de artifacts; la página los rearma en el navegador.

## Estructura
- `scripts/` — mision (mapa y reglas), navegacion (AStar3D por perfil y, adentro
  de cada nivel, grilla de 20 cm sobre `las_minas_huella.json`, lo que ocupa cada cosa medido al armar el nivel), geometria (línea de
  visión), unidad, comando, guardia, casco, bote, lancha, guion (y guion_minas, guion_rio, guion_defensa: lo propio de cada misión), obra, columna, fusilero, vecino, defensa_vista, cuadrilla, guia, sereno, perro, cono_vision, subsuelo, efectos, sonido,
  animal, caballo, dragon, bicho, bandada, puerta, mirada, escombros, camara, luces (mapa de luz), hud, ficha, plano, boton_icono, juego.
- `shaders/` — acuarela (superficies del nivel y los personajes, mojado, corte), agua, estela, gallardete, cielo_dia, lluvia, niebla, fuego,
  hojas, cono, anillo de ruido, papel (gradación nocturna), bandera.
- `audio/` — guion de voces y prompts de efectos/música, y el script de normalización.
- `blender/` — generadores del nivel y de los personajes.

## Créditos de material libre (CC0, sin obligación de atribución)
- **Poly Haven**: texturas de muros, pisos, maderas y tierra, y piezas 3D (muebles, plantas, cañón).
- **ambientCG**: hojas y pastos.
- **Quaternius**, Universal Animation Library: esqueleto y parte de las animaciones de los comandos (las de soldados, oficial y sereno, y las de pala, atar y cargar, son propias).
- **MakeHuman / MPFB2**: malla humana, variaciones anatómicas y pesos base de los personajes.

Las construcciones, la ropa, los sombreros, las armas, los barcos, los carros, los shaders y la interfaz son propios.
