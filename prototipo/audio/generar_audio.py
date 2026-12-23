"""Genera los sonidos, voces y música del juego con la API de ElevenLabs.

Uso:  ELEVENLABS_API_KEY=... python3 audio/generar_audio.py [solo_estos ...]
Escribe en assets/audio/{sfx,voces,musica}/. Lo que ya existe no se vuelve a pedir.
"""
import json
import os
import pathlib
import sys
import time
import urllib.error
import urllib.request

API = "https://api.elevenlabs.io/v1"
CLAVE = os.environ.get("ELEVENLABS_API_KEY", "x")
RAIZ = pathlib.Path(__file__).resolve().parent / "crudo"   # mp3 crudos; procesar_audio.sh los pasa a assets/audio

VOZ = {
    "narrador": "sKgg4MPUDBy69X7iv3fA",   # Alejandro Durán: cálido, grave
    "bautista": "ByVRQtaK1WDOvTmP1PKO",   # Agustín: rioplatense, maduro
    "benito": "QQmx4Nv0jTzoEFw0Y993",     # Agustín De Angelis: joven
    "rufina": "ZxwBjAVRQs7nFLdaWAy9",     # Mirta: rioplatense, grave y algo ronca
    "sereno": "l1zE9xgNpUTaQCZzpNJa",     # Alberto Rodríguez: serio
    "ingles_a": "JBFqnCBsd6RMkjVDRZzb",   # George: británico
    "ingles_b": "onwK4e9ZLuTAKqWW03F9",   # Daniel: británico
}

SFX = {
    "paso_barro": (2.5, "slow footsteps walking on wet muddy dirt street, close up, four steps, quiet night"),
    "pala": (1.2, "a single shovel strike digging into packed damp earth, close, underground"),
    "pico": (1.2, "a single iron pickaxe strike against old bricks and stone foundation, underground"),
    "silbido": (1.2, "a short sharp human two-note whistle outdoors at night"),
    "piedra": (1.0, "a small stone hitting cobblestones and rolling away"),
    "campanas": (8.0, "old colonial church bronze bells tolling over a sleeping city at night, distant, reverb"),
    "tambores": (5.0, "british redcoat military snare drums beating the alarm, soldiers shouting in the distance, urgent"),
    "ambiente_noche": (22.0, "quiet winter night in a colonial town, light drizzle on roofs, gentle wind, a far away dog barking once, no music"),
    "ambiente_subsuelo": (20.0, "inside a narrow underground tunnel, slow water drips, muffled earth, faint low rumble, claustrophobic, no music"),
    "explosion": (6.0, "massive black powder mine explosion under a building, deep boom, bricks collapsing, debris raining down"),
    "perro": (2.0, "a medium dog barking aggressively three times outdoors at night"),
    "polvora": (3.0, "placing a heavy wooden barrel on an earth floor, then pouring black gunpowder grains"),
    "trampilla": (1.5, "an old wooden trapdoor creaking open"),
    "escalera": (2.0, "climbing a creaky wooden ladder, a few rungs"),
    "agua": (2.0, "pouring water from a clay jug into a tin cup"),
    "papel": (0.6, "a short soft paper page rustle, subtle"),
    "sospecha": (2.5, "low cello tremolo swell with a soft drum hit, suspense stinger"),
    "lluvia_charco": (1.0, "a single footstep splashing in a shallow puddle"),
    "golpe": (0.8, "a dull heavy thump of a wooden shovel handle hitting a soldier's head, muffled grunt"),
    "cuerpo": (1.0, "an unconscious man collapsing onto a muddy dirt floor, body fall"),
    "soga": (1.6, "quickly tying a rough hemp rope tight around wrists, rope creaks and pulls"),
    "mosquete": (2.0, "a single 18th century flintlock musket shot, flint click then loud black powder bang with echo between buildings"),
    "cebar": (1.2, "a soldier cocking a flintlock musket hammer, metallic click"),
    "herido": (0.8, "a musket ball impact on a man, cloth tear and pained grunt"),
}

VOCES = {
    # narración de la intro
    "intro_1": ("narrador", "Buenos Aires, julio de mil ochocientos seis. Hace tres semanas que la bandera inglesa flamea sobre el Fuerte."),
    "intro_2": ("narrador", "El virrey huyó a Córdoba. Mil seiscientos casacas rojas duermen en la ciudad."),
    "intro_3": ("narrador", "Pero no todos juraron obediencia al rey Jorge. Con la plata de don Martín de Álzaga, unos pocos vecinos alquilan casas frente a los cuarteles... y cavan."),
    "intro_4": ("narrador", "Esta noche, frente a la Ranchería, Bautista el pocero baja al sótano con su pala. Benito, el aguatero, le cuida la calle."),
    "intro_5": ("narrador", "Que no los vean. Que no los oigan. Y cuando suenen las campanas... a cavar."),
    "final_1": ("narrador", "Esa noche nadie oyó nada. La pólvora quedó esperando bajo el muro de la Ranchería."),
    "final_2": ("narrador", "Al alba del doce de agosto, cuando las tropas de Liniers entraron a la ciudad, las campanas tocaron a rebato. Era la señal."),
    "derrota": ("narrador", "Sonaron los tambores en la Ranchería. Esa noche, la ciudad perdió una mina... y dos valientes."),
    # Bautista
    "b_inicio": ("bautista", "Treinta varas hasta la cuadra de los ingleses. Si me oyen, estamos fritos."),
    "b_cavar": ("bautista", "Vamos, despacito..."),
    "b_ok_1": ("bautista", "Voy."),
    "b_ok_2": ("bautista", "Ahí voy."),
    "b_ok_3": ("bautista", "Bueno."),
    "b_campanas": ("bautista", "¡Las campanas! Ahora, que no se oye nada."),
    "b_objetivo": ("bautista", "Estoy debajo. Se los oye roncar."),
    "b_polvora": ("bautista", "Listo el barril. Nos vamos."),
    "b_quieto": ("bautista", "Shh... arriba hay uno."),
    # Benito
    "n_inicio": ("benito", "Yo te cuido la calle. Un aguatero no le llama la atención a nadie."),
    "n_ok_1": ("benito", "Ya voy."),
    "n_ok_2": ("benito", "Dale."),
    "n_ok_3": ("benito", "Vamos."),
    "n_aviso": ("benito", "¡Pará, Bautista! Viene uno."),
    "n_agua": ("benito", "¿Agüita fresca, mister? Del río, recién sacada."),
    # el sereno
    "s_hora_1": ("sereno", "¡Las once han dado... y garuando!"),
    "s_hora_2": ("sereno", "¡Ave María Purísima! ¡Las doce han dado... y sereno!"),
    "s_hora_3": ("sereno", "¡La una ha dado... y nublado!"),
    "s_quien": ("sereno", "¿Quién anda ahí? ¡Guardia! ¡Guardia!"),
    "capturado": ("narrador", "Los soldados los rodearon. La casa alquilada quedó expuesta, y con ella, el plan de las minas."),
    "b_golpe_1": ("bautista", "A dormir, inglés."),
    "b_golpe_2": ("bautista", "Shh... tranquilo."),
    "b_cargar": ("bautista", "Pesa como un ternero."),
    "b_herido": ("bautista", "¡Me dieron! ¡Sigo de pie!"),
    "b_esconder": ("bautista", "Acá no me ve nadie."),
    "n_atar_1": ("benito", "Bien atadito, y calladito."),
    "n_atar_2": ("benito", "Quieto, que es por tu bien."),
    "n_herido": ("benito", "¡Ay! ¡Me rozó!"),
    "n_sena": ("benito", "Cuando des la seña, vamos."),
    "n_esconder": ("benito", "Me meto acá."),
    # los otros dos finales de Las minas
    "final_1_techo": ("narrador", "Esa noche nadie miró para arriba. La pólvora bajó por la claraboya, despacio, entre los ronquidos."),
    "final_1_carro": ("narrador", "Esa noche el agua llegó como siempre. Nadie preguntó por qué el carro pesaba tanto."),
    "n_carro": ("benito", "Agua fresca para los señores... Que les aproveche."),
    # Rufina, la pulpera
    "intro_6": ("narrador", "En la esquina, Rufina atiende su pulpería. Los ingleses le toman la caña... y le cuentan todo."),
    "r_inicio": ("rufina", "De la puerta para acá mando yo. Los ingleses vienen solos: les gusta la caña."),
    "r_ok_1": ("rufina", "Voy."),
    "r_ok_2": ("rufina", "Ya salgo."),
    "r_ok_3": ("rufina", "Bueno, bueno."),
    "r_llamar_1": ("rufina", "¡Eh, soldado! Venga, que la casa convida."),
    "r_llamar_2": ("rufina", "Psst... Míster. ¿No tiene sed?"),
    "r_cana_1": ("rufina", "Tome, tome. Es de la buena."),
    "r_cana_2": ("rufina", "Un traguito, para el frío."),
    "r_escucha": ("rufina", "Hablan delante mío como si fuera un mueble."),
    "r_atar_1": ("rufina", "Y de acá no se me mueve."),
    # la seña del río
    # La Defensa
    "def_1": ("narrador", "Cinco de julio de mil ochocientos siete. Los ingleses volvieron, y son más de ocho mil. Avanzan en columnas, por calles paralelas, con los mosquetes descargados."),
    "def_2": ("narrador", "Una de esas calles pasa por la puerta de Rufina. Dos cuadras más allá está la plaza."),
    "def_3": ("narrador", "Esta vez nadie los espera en la oscuridad. Los esperan en las azoteas, con tejas, con cascotes y con agua hirviendo."),
    "def_4": ("narrador", "Falta poco para que amanezca. Lo que no esté hecho para entonces, no se hace más."),
    "dr_inicio": ("rufina", "Los vecinos suben si se los pide alguien que conocen. Dejámelos a mí."),
    "db_inicio": ("bautista", "Yo abro la calle. Que alguien me dé una mano con la tierra."),
    "dn_inicio": ("benito", "Y yo pongo el agua. Pero esta vez no es para tomar."),
    "db_zanja": ("bautista", "Listo el pozo. El que entra, sale en cuatro patas."),
    "db_mina": ("bautista", "Queda enterrada. Cuando estén arriba, avisen."),
    "dn_caldero": ("benito", "Va a hervir. No se arrimen al borde."),
    "dr_vecinos": ("rufina", "Ya suben. Dicen que hace un año que juntan cascotes."),
    "dn_vienen": ("benito", "¡Ahí vienen! ¡Todos arriba!"),
    "dn_norte": ("benito", "¡Por el norte! ¡Vienen por el norte!"),
    "dr_dos": ("rufina", "¡Vienen por los dos lados! ¡No aflojen!"),
    "dr_adentro_1": ("rufina", "¡Por acá, muchachos! ¡Adentro, que los matan!"),
    "dr_adentro_2": ("rufina", "¡Míster, míster! ¡Entre, que acá no tiran!"),
    "db_barricada": ("bautista", "¡Pasaron la barricada!"),
    "dn_viva": ("benito", "¡Se rinden! ¡Se rinden todos! ¡Viva Buenos Aires!"),
    "di_adelante": ("ingles_a", "Column, forward! Do not stop to fire!"),
    "di_cargar": ("ingles_b", "They're on the rooftops! Load! Load!"),
    "di_oficial": ("ingles_b", "The captain's down! The captain's down!"),
    "di_rendicion": ("ingles_a", "Enough! Quarter! We surrender!"),
    "di_atras": ("ingles_a", "Fall back! Back to the Retiro!"),
    "def_final_1": ("narrador", "Por esa calle no pasó nadie. Los que venían a tomar la plaza terminaron sentados en el cordón de la vereda."),
    "def_final_1b": ("narrador", "Algunos llegaron a la plaza. No les alcanzó. Al mediodía estaban rodeados."),
    "def_final_2": ("narrador", "Dos días después, el general Whitelocke firmó la capitulación. En San Telmo, cuentan, una pulpera entregó once prisioneros. El número doce se casó con su hija."),
    "def_final_3": ("narrador", "Buenos Aires se había defendido sola. Y ya no se iba a olvidar."),
    "def_derrota": ("narrador", "La columna llegó a la plaza. Detrás de ella, entraron las demás."),
    "rio_1": ("narrador", "Agosto de mil ochocientos seis. La escuadra inglesa cierra el Río de la Plata. Del otro lado, en Colonia, Liniers junta gente y barcos."),
    "rio_2": ("narrador", "Los ingleses se hablan con banderas. En la casilla de la playa guardan el libro que dice qué significa cada una."),
    "rio_3": ("narrador", "Una sumaca espera fondeada, con las velas bajas. Si el libro llega a bordo, la flotilla cruza como si fuera inglesa."),
    "rio_4": ("narrador", "Bautista nunca vio el río tan cerca. Benito lo conoce desde chico: todas las mañanas le saca el agua."),
    "rio_final_sena": ("narrador", "Las banderas inglesas les abrieron el paso. El bote cruzó entre las lanchas, y nadie preguntó nada."),
    "rio_final_juncos": ("narrador", "Lo que se vio desde la playa fue un juncal moviéndose con el viento. Nada más."),
    "rio_final_abierto": ("narrador", "Cruzaron por el medio del río, a remo limpio. A veces, lo que está a la vista es lo que nadie mira."),
    "rio_final_2": ("narrador", "El cuatro de agosto, con sudestada, la flotilla de Liniers pasó frente a los ingleses y desembarcó en Las Conchas. Buenos Aires ya no estaba sola."),
    "capturado_rio": ("narrador", "Los rodearon en la arena, con el bote a la vista. El libro volvió a su mesa, y la flotilla siguió esperando."),
    "rn_inicio": ("benito", "El río está planchado. Vos remá, que yo te digo por dónde."),
    "rb_inicio": ("bautista", "Prefiero abajo de la tierra... pero vamos."),
    "rn_libro": ("benito", "Acá está. Pesa como un ladrillo."),
    "rb_libro": ("bautista", "Tiene plomo en las tapas. Por si hay que tirarlo."),
    "rn_sena": ("benito", "Volvé a tu barco, inglés... que te llaman."),
    "rb_sena": ("bautista", "A tu barco, inglés, que te están llamando."),
}
for v in ("a", "b"):
    for k, t in {
        "oye_1": "What was that?", "oye_2": "Did you hear that?", "oye_3": "Hm? Who's there?",
        "nada_1": "Must've been rats.", "nada_2": "Bloody dogs.", "nada_3": "Nothing. Just this cursed town.",
        "sospecha_1": "Who goes there?", "sospecha_2": "Halt! Show yourself!",
        "alarma_1": "Alarm! Alarm!", "alarma_2": "Spies! To arms!",
        "mina_1": "Someone's digging under here! Alarm!",
        "agua_1": "Water? Aye, go on then.", "agua_2": "Cheers, lad.",
        "cuerpo_1": "Man down! Sound the alarm!", "cuerpo_2": "Wake up, man! Who did this to you?",
        "fuego_1": "There he is! Fire!", "fuego_2": "Halt, or I shoot!",
        "buscar_1": "Search every doorway!", "buscar_2": "They can't have gone far.",
        "despierta_1": "Ugh... my head... Intruders! Alarm!",
        "calma_1": "Stand down, lads. But keep your eyes open.",
        "aguatero_1": "You there, water boy! Stop right there!",
    }.items():
        VOCES[f"g{v}_{k}"] = (f"ingles_{v}", t)

MUSICA = {
    "alarma": (60000, "Urgent action music for a historical stealth game when the alarm is raised in colonial Buenos Aires, 1806: "
               "fast military snare drums, staccato low strings, tense brass stabs, Spanish guitar rasgueado, driving, "
               "instrumental, no vocals, loopable."),
    "noche": (120000, "Sparse, tense stealth score for a historical stealth game set at night in colonial Buenos Aires, 1806. "
              "Plucked Spanish classical guitar, low cello drones, soft frame drum like a heartbeat, occasional harpsichord notes. "
              "Minor key, slow, mysterious, restrained, instrumental, no vocals, loopable."),
    "victoria": (35000, "Short triumphant but restrained ending theme for a historical game set in colonial Buenos Aires, 1806: "
                 "Spanish guitars and strings swelling into a proud colonial march with church bells, instrumental, no vocals."),
    "titulo": (60000, "Melancholic and noble main title theme for a historical stealth game about the 1806 British invasion of Buenos Aires: "
               "solo Spanish guitar melody joined by strings and a distant military snare, instrumental, no vocals."),
}


def pedir(url: str, cuerpo: dict, destino: pathlib.Path) -> None:
    req = urllib.request.Request(url, data=json.dumps(cuerpo).encode(), method="POST",
                                 headers={"xi-api-key": CLAVE, "Content-Type": "application/json", "Accept": "audio/mpeg"})
    for intento in range(6):
        try:
            with urllib.request.urlopen(req, timeout=300) as r:
                datos = r.read()
            break
        except urllib.error.HTTPError as e:
            if e.code != 429 or intento == 5:
                raise
            time.sleep(8 * (intento + 1))
    destino.parent.mkdir(parents=True, exist_ok=True)
    destino.write_bytes(datos)
    print("OK", destino.relative_to(RAIZ), len(datos))


def main(solo: list[str]) -> None:
    def quiero(nombre: str) -> bool:
        return not solo or nombre in solo

    for nombre, (dur, texto) in SFX.items():
        d = RAIZ / "sfx" / f"{nombre}.mp3"
        if quiero(nombre) and not d.exists():
            cuerpo = {"text": texto, "duration_seconds": dur, "prompt_influence": 0.5}
            if nombre.startswith("ambiente"):
                cuerpo["loop"] = True
            pedir(f"{API}/sound-generation", cuerpo, d)
    for nombre, (voz, texto) in VOCES.items():
        d = RAIZ / "voces" / f"{nombre}.mp3"
        if quiero(nombre) and not d.exists():
            ajustes = {"stability": 0.45, "similarity_boost": 0.8, "style": 0.35}
            pedir(f"{API}/text-to-speech/{VOZ[voz]}?output_format=mp3_44100_128",
                  {"text": texto, "model_id": "eleven_multilingual_v2", "voice_settings": ajustes}, d)
    for nombre, (ms, texto) in MUSICA.items():
        d = RAIZ / "musica" / f"{nombre}.mp3"
        if quiero(nombre) and not d.exists():
            pedir(f"{API}/music", {"prompt": texto, "music_length_ms": ms}, d)


if __name__ == "__main__":
    main(sys.argv[1:])
