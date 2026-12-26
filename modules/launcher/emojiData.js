.pragma library

const CATEGORIES = [
    { id: "all", label: "Todos" },
    { id: "recent", label: "Recientes" },
    { id: "faces", label: "Caras" },
    { id: "gestures", label: "Gestos" },
    { id: "hearts", label: "Corazones" },
    { id: "objects", label: "Objetos" },
    { id: "tech", label: "Tecnología" },
    { id: "symbols", label: "Símbolos" }
];

// Catálogo liviano con nombres en español y palabras clave en español + inglés
const EMOJIS = [
    // --- Caras ---
    { e: "😀", n: "Sonrisa grande", c: "faces", k: "feliz alegre sonrisa grinning happy smile" },
    { e: "😃", n: "Alegre", c: "faces", k: "feliz contento sonrisa happy joyful smile" },
    { e: "😄", n: "Muy feliz", c: "faces", k: "risa alegre sonrisa laugh smile happy" },
    { e: "😁", n: "Radiante", c: "faces", k: "dientes feliz sonrisa beam grin happy" },
    { e: "😆", n: "Carcajada", c: "faces", k: "risa jaja xd laugh haha squint" },
    { e: "😅", n: "Alivio", c: "faces", k: "sudor nervioso risa phew sweat smile" },
    { e: "🤣", n: "Muerto de risa", c: "faces", k: "risa jaja rofl lol floor laughing" },
    { e: "😂", n: "Llorando de risa", c: "faces", k: "risa jaja lagrima lol joy tears laugh" },
    { e: "🙂", n: "Sonrisa leve", c: "faces", k: "bien tranquilo ok slight smile" },
    { e: "🙃", n: "Al revés", c: "faces", k: "sarcasmo ironia upside down face" },
    { e: "😉", n: "Guiño", c: "faces", k: "guino complice wink flirt" },
    { e: "😊", n: "Sonrojado feliz", c: "faces", k: "tierno feliz blush warm smile" },
    { e: "😇", n: "Ángel", c: "faces", k: "inocente santo halo angel innocent" },
    { e: "🥰", n: "Enamorado", c: "faces", k: "amor carino corazones love hearts smiling" },
    { e: "😍", n: "Ojos de corazón", c: "faces", k: "amor encanta love heart eyes" },
    { e: "🤩", n: "Asombrado", c: "faces", k: "estrella wow genial star struck amazed" },
    { e: "😘", n: "Beso", c: "faces", k: "amor beso muak kiss blowing" },
    { e: "😋", n: "Delicioso", c: "faces", k: "rico comida lengua yum delicious tasty" },
    { e: "😜", n: "Broma", c: "faces", k: "loco lengua guino wink tongue playful" },
    { e: "🤪", n: "Chiflado", c: "faces", k: "loco divertido goofy zany crazy" },
    { e: "🤗", n: "Abrazo", c: "faces", k: "carino abrazo hug warm" },
    { e: "🤭", n: "Ups", c: "faces", k: "secreto risa timido oops giggle" },
    { e: "🤫", n: "Silencio", c: "faces", k: "callar secreto shh quiet secret" },
    { e: "🤔", n: "Pensando", c: "faces", k: "duda idea pensar hmm thinking wonder" },
    { e: "🤨", n: "Escéptico", c: "faces", k: "ceja sospecha duda eyebrow skeptical" },
    { e: "😐", n: "Neutral", c: "faces", k: "serio sin expresion neutral meh" },
    { e: "😑", n: "Sin palabras", c: "faces", k: "aburrido expressionless blank" },
    { e: "😶", n: "Callado", c: "faces", k: "mudo silencio speechless quiet" },
    { e: "😏", n: "Pícaro", c: "faces", k: "sonrisa media smirk sly" },
    { e: "😒", n: "Fastidiado", c: "faces", k: "molesto aburrido unamused annoyed" },
    { e: "🙄", n: "Ojos en blanco", c: "faces", k: "sarcasmo obvio eye roll" },
    { e: "😬", n: "Incómodo", c: "faces", k: "uy dientes nervioso grimace awkward" },
    { e: "😌", n: "Tranquilo", c: "faces", k: "paz alivio relajado relieved calm" },
    { e: "😔", n: "Pensativo triste", c: "faces", k: "triste bajon pensive sad" },
    { e: "😪", n: "Con sueño", c: "faces", k: "sueno cansado sleepy tired" },
    { e: "😴", n: "Durmiendo", c: "faces", k: "siesta zzz dormir sleeping nap" },
    { e: "😷", n: "Barbijo", c: "faces", k: "enfermo mascara mask sick" },
    { e: "🤯", n: "Mente explotada", c: "faces", k: "wow increible sorpresa mind blown shocked" },
    { e: "🥳", n: "Fiesta", c: "faces", k: "festejo cumple celebrar party celebrate" },
    { e: "😎", n: "Con lentes", c: "faces", k: "genial fachero gafas cool sunglasses" },
    { e: "🤓", n: "Nerd", c: "faces", k: "estudio lentes inteligente nerd geek" },
    { e: "🧐", n: "Analizando", c: "faces", k: "monoculo investigar monocle inspect" },
    { e: "😕", n: "Confundido", c: "faces", k: "duda raro confused" },
    { e: "😟", n: "Preocupado", c: "faces", k: "ansioso nervioso worried concerned" },
    { e: "😮", n: "Sorpresa", c: "faces", k: "oh wow sorpresa surprised gasp" },
    { e: "😲", n: "Asombro", c: "faces", k: "impactado astonished shocked" },
    { e: "😳", n: "Sonrojado", c: "faces", k: "verguenza sorpresa flushed embarrassed" },
    { e: "🥺", n: "Por favor", c: "faces", k: "ojitos tierno suplica pleading puppy" },
    { e: "😢", n: "Llorando", c: "faces", k: "triste lagrima crying sad tear" },
    { e: "😭", n: "Llanto fuerte", c: "faces", k: "triste llorar drama sobbing crying" },
    { e: "😤", n: "Resoplando", c: "faces", k: "enojado orgullo triumph steam" },
    { e: "😠", n: "Enojado", c: "faces", k: "rabia molesto angry mad" },
    { e: "😡", n: "Furioso", c: "faces", k: "rojo rabia enojado rage furious angry" },
    { e: "🤬", n: "Maldiciendo", c: "faces", k: "enojado insulto cursing swearing" },
    { e: "💀", n: "Calavera", c: "faces", k: "muerto risa skull dead" },
    { e: "🤡", n: "Payaso", c: "faces", k: "broma clown joke" },
    { e: "👻", n: "Fantasma", c: "faces", k: "boo miedo ghost spooky" },
    { e: "👽", n: "Alienígena", c: "faces", k: "extraterrestre ovni alien ufo" },

    // --- Gestos ---
    { e: "👍", n: "Pulgar arriba", c: "gestures", k: "ok bien genial like thumbs up yes" },
    { e: "👎", n: "Pulgar abajo", c: "gestures", k: "mal no dislike thumbs down" },
    { e: "👌", n: "Perfecto", c: "gestures", k: "ok perfecto exacto perfect okay" },
    { e: "🤌", n: "Gesto italiano", c: "gestures", k: "perfeccion chef pinched fingers" },
    { e: "✌️", n: "Paz y amor", c: "gestures", k: "victoria paz peace victory" },
    { e: "🤞", n: "Dedos cruzados", c: "gestures", k: "suerte ojala fingers crossed luck" },
    { e: "🤟", n: "Te quiero", c: "gestures", k: "rock amor love you gesture" },
    { e: "🤘", n: "Rock", c: "gestures", k: "metal musica horns rock" },
    { e: "🤙", n: "Llamame", c: "gestures", k: "shaka onda call me chill" },
    { e: "👋", n: "Saludo", c: "gestures", k: "hola chau wave hello bye" },
    { e: "👏", n: "Aplausos", c: "gestures", k: "bravo aplaudir clap applause" },
    { e: "🙌", n: "Manos arriba", c: "gestures", k: "celebrar genio hooray hands up" },
    { e: "🙏", n: "Gracias / Por favor", c: "gestures", k: "rezar gracias favor pray thanks please" },
    { e: "🤝", n: "Apretón de manos", c: "gestures", k: "trato acuerdo handshake deal agree" },
    { e: "💪", n: "Fuerza", c: "gestures", k: "musculo animo gym strong muscle flex" },
    { e: "🫡", n: "Entendido", c: "gestures", k: "saludo militar respeto salute yes sir" },
    { e: "🫶", n: "Manos de corazón", c: "gestures", k: "amor carino heart hands love" },
    { e: "👀", n: "Ojos mirando", c: "gestures", k: "mirar atento ojos eyes look watch" },
    { e: "🧠", n: "Cerebro", c: "gestures", k: "mente idea pensar brain smart" },
    { e: "👆", n: "Apuntar arriba", c: "gestures", k: "arriba senalar point up" },
    { e: "👇", n: "Apuntar abajo", c: "gestures", k: "abajo senalar point down" },
    { e: "👈", n: "Apuntar izquierda", c: "gestures", k: "izquierda point left" },
    { e: "👉", n: "Apuntar derecha", c: "gestures", k: "derecha point right" },
    { e: "✍️", n: "Escribiendo", c: "gestures", k: "nota firma escribir writing note" },
    { e: "🤦", n: "Palmada en la frente", c: "gestures", k: "no puede ser facepalm" },
    { e: "🤷", n: "Encogerse de hombros", c: "gestures", k: "no se ni idea shrug idk" },

    // --- Corazones ---
    { e: "❤️", n: "Corazón rojo", c: "hearts", k: "amor querer red heart love" },
    { e: "🧡", n: "Corazón naranja", c: "hearts", k: "amor calido orange heart" },
    { e: "💛", n: "Corazón amarillo", c: "hearts", k: "amistad amor yellow heart" },
    { e: "💚", n: "Corazón verde", c: "hearts", k: "verde naturaleza green heart" },
    { e: "💙", n: "Corazón azul", c: "hearts", k: "azul confianza blue heart" },
    { e: "💜", n: "Corazón violeta", c: "hearts", k: "morado purpura purple heart" },
    { e: "🖤", n: "Corazón negro", c: "hearts", k: "oscuro negro black heart dark" },
    { e: "🤍", n: "Corazón blanco", c: "hearts", k: "puro blanco white heart" },
    { e: "🩷", n: "Corazón rosa", c: "hearts", k: "tierno rosa pink heart" },
    { e: "🩵", n: "Corazón celeste", c: "hearts", k: "celeste light blue heart" },
    { e: "💔", n: "Corazón roto", c: "hearts", k: "triste ruptura broken heart" },
    { e: "💖", n: "Corazón brillante", c: "hearts", k: "brillo amor sparkling heart" },
    { e: "💗", n: "Corazón creciente", c: "hearts", k: "amor latir growing heart" },
    { e: "💕", n: "Dos corazones", c: "hearts", k: "carino amor two hearts" },
    { e: "💯", n: "Cien por ciento", c: "hearts", k: "perfecto top 100 hundred" },
    { e: "🔥", n: "Fuego", c: "hearts", k: "genial caliente lit fire hot" },
    { e: "✨", n: "Brillos", c: "hearts", k: "magia limpio nuevo sparkles shine magic" },
    { e: "⭐", n: "Estrella", c: "hearts", k: "favorito top star favorite" },

    // --- Objetos ---
    { e: "🎉", n: "Confeti", c: "objects", k: "fiesta celebrar party tada confetti" },
    { e: "🎁", n: "Regalo", c: "objects", k: "presente cumple gift present" },
    { e: "🏆", n: "Trofeo", c: "objects", k: "ganar premio logro trophy win award" },
    { e: "🎯", n: "Diana", c: "objects", k: "objetivo meta target goal bullseye" },
    { e: "📌", n: "Chincheta", c: "objects", k: "fijar anclar pin pushpin" },
    { e: "📎", n: "Clip", c: "objects", k: "adjunto archivo paperclip attach" },
    { e: "📝", n: "Nota", c: "objects", k: "escribir tarea memo note write" },
    { e: "📚", n: "Libros", c: "objects", k: "estudio leer books study read" },
    { e: "📅", n: "Calendario", c: "objects", k: "fecha agenda calendar date schedule" },
    { e: "⏰", n: "Alarma", c: "objects", k: "hora reloj tiempo alarm clock time" },
    { e: "⏳", n: "Reloj de arena", c: "objects", k: "esperar tiempo hourglass wait" },
    { e: "💡", n: "Idea", c: "objects", k: "lamparita pensar tip idea bulb" },
    { e: "🔑", n: "Llave", c: "objects", k: "acceso clave key password" },
    { e: "🔒", n: "Candado cerrado", c: "objects", k: "seguridad privado lock secure" },
    { e: "🔓", n: "Candado abierto", c: "objects", k: "desbloquear unlock open" },
    { e: "🎵", n: "Nota musical", c: "objects", k: "musica cancion audio music note" },
    { e: "🎶", n: "Música", c: "objects", k: "melodia cancion notes music" },
    { e: "🎧", n: "Auriculares", c: "objects", k: "audio musica headphones listen" },
    { e: "☕", n: "Café", c: "objects", k: "taza bebida manana coffee break" },
    { e: "🧉", n: "Mate", c: "objects", k: "argentina yerba bebida mate drink" },
    { e: "🍕", n: "Pizza", c: "objects", k: "comida cena pizza food" },
    { e: "🍔", n: "Hamburguesa", c: "objects", k: "comida burger food" },
    { e: "🚀", n: "Cohete", c: "objects", k: "lanzar rapido deploy rocket launch fast" },
    { e: "⚡", n: "Rayo", c: "objects", k: "energia rapido lightning bolt fast power" },

    // --- Tecnología / Trabajo ---
    { e: "💻", n: "Laptop", c: "tech", k: "pc computadora codigo dev laptop computer code" },
    { e: "🖥️", n: "Monitor", c: "tech", k: "escritorio pantalla desktop monitor pc" },
    { e: "⌨️", n: "Teclado", c: "tech", k: "escribir atajo keyboard type" },
    { e: "🖱️", n: "Mouse", c: "tech", k: "raton clic mouse click" },
    { e: "📱", n: "Celular", c: "tech", k: "telefono movil phone mobile" },
    { e: "🔌", n: "Enchufe", c: "tech", k: "conectar energia plug power" },
    { e: "🔋", n: "Batería", c: "tech", k: "carga energia battery charge" },
    { e: "💾", n: "Guardar", c: "tech", k: "diskette disco backup save disk" },
    { e: "📁", n: "Carpeta", c: "tech", k: "directorio archivo folder directory" },
    { e: "📂", n: "Carpeta abierta", c: "tech", k: "archivos open folder" },
    { e: "📄", n: "Documento", c: "tech", k: "archivo texto page document file" },
    { e: "📊", n: "Gráfico", c: "tech", k: "datos estadistica chart stats data" },
    { e: "📈", n: "Subida", c: "tech", k: "crecimiento mejora chart up growth" },
    { e: "🔧", n: "Llave inglesa", c: "tech", k: "arreglo herramienta fix wrench tool" },
    { e: "🔨", n: "Martillo", c: "tech", k: "construir build hammer tool" },
    { e: "⚙️", n: "Configuración", c: "tech", k: "ajuste engranaje settings gear config" },
    { e: "🛠️", n: "Herramientas", c: "tech", k: "reparar soporte tools maintenance" },
    { e: "🧪", n: "Pruebas", c: "tech", k: "test experimento lab test tube" },
    { e: "🐛", n: "Bug", c: "tech", k: "error fallo insecto bug issue" },
    { e: "🔍", n: "Buscar", c: "tech", k: "lupa explorar search find zoom" },
    { e: "🌐", n: "Internet", c: "tech", k: "web red globo web globe network" },
    { e: "📡", n: "Señal", c: "tech", k: "red antena satellite signal" },
    { e: "🤖", n: "Robot / IA", c: "tech", k: "inteligencia artificial bot robot ai" },
    { e: "🎮", n: "Videojuego", c: "tech", k: "gaming mando game controller" },
    { e: "🎬", n: "Video", c: "tech", k: "grabacion obs cine video clapper record" },
    { e: "📷", n: "Cámara", c: "tech", k: "foto imagen camera photo" },
    { e: "🎙️", n: "Micrófono", c: "tech", k: "audio voz stream mic microphone" },
    { e: "📦", n: "Paquete", c: "tech", k: "build release caja package box" },

    // --- Símbolos ---
    { e: "✅", n: "Hecho", c: "symbols", k: "ok listo check aprobado done check mark" },
    { e: "✔️", n: "Check", c: "symbols", k: "bien si correcto checkmark ok" },
    { e: "❌", n: "Error / No", c: "symbols", k: "mal cancelar cruz cross x error wrong" },
    { e: "⚠️", n: "Advertencia", c: "symbols", k: "aviso cuidado alerta warning alert" },
    { e: "🚫", n: "Prohibido", c: "symbols", k: "bloqueado no stop banned forbidden" },
    { e: "❗", n: "Exclamación", c: "symbols", k: "importante atencion exclamation important" },
    { e: "❓", n: "Pregunta", c: "symbols", k: "duda ayuda question help" },
    { e: "ℹ️", n: "Información", c: "symbols", k: "info detalle information" },
    { e: "➕", n: "Más", c: "symbols", k: "agregar suma plus add" },
    { e: "➖", n: "Menos", c: "symbols", k: "quitar resta minus remove" },
    { e: "➡️", n: "Flecha derecha", c: "symbols", k: "siguiente avanzar arrow right next" },
    { e: "⬅️", n: "Flecha izquierda", c: "symbols", k: "anterior volver arrow left back" },
    { e: "⬆️", n: "Flecha arriba", c: "symbols", k: "subir arrow up" },
    { e: "⬇️", n: "Flecha abajo", c: "symbols", k: "bajar arrow down" },
    { e: "🔄", n: "Recargar", c: "symbols", k: "sincronizar actualizar refresh reload sync" },
    { e: "🟢", n: "Verde", c: "symbols", k: "activo online green circle" },
    { e: "🟡", n: "Amarillo", c: "symbols", k: "pausa aviso yellow circle" },
    { e: "🔴", n: "Rojo", c: "symbols", k: "grabando alerta red circle record" },
    { e: "🔵", n: "Azul", c: "symbols", k: "info azul blue circle" },
    { e: "🟣", n: "Violeta", c: "symbols", k: "morado purple circle" },
    { e: "⚫", n: "Negro", c: "symbols", k: "oscuro black circle" },
    { e: "⚪", n: "Blanco", c: "symbols", k: "claro white circle" },
    { e: "🏁", n: "Meta", c: "symbols", k: "fin completado flag finish" },
    { e: "💬", n: "Mensaje", c: "symbols", k: "chat comentario speech bubble message" },
    { e: "🔔", n: "Campana", c: "symbols", k: "aviso notificacion bell notification" },
    { e: "🔕", n: "Silenciado", c: "symbols", k: "no molestar mute bell off dnd" },
    { e: "🏷️", n: "Etiqueta", c: "symbols", k: "tag release version label tag" },
    { e: "💎", n: "Diamante", c: "symbols", k: "joya calidad gem diamond" },
    { e: "🌙", n: "Luna", c: "symbols", k: "noche oscuro moon night dark" },
    { e: "☀️", n: "Sol", c: "symbols", k: "dia calor sun day light" }
];

function normalize(str) {
    if (!str)
        return "";
    return String(str)
        .toLowerCase()
        .normalize("NFD")
        .replace(/[\u0300-\u036f]/g, "")
        .trim();
}

const BY_EMOJI = ({});
const INDEXED = EMOJIS.map(function(item) {
    const entry = {
        e: item.e,
        n: item.n,
        c: item.c,
        searchNorm: normalize(item.n + " " + item.k + " " + item.c)
    };
    BY_EMOJI[item.e] = entry;
    return entry;
});

function findByEmoji(emoji) {
    return BY_EMOJI[String(emoji || "")] || null;
}

function categories(hasRecents) {
    const out = [];
    for (let i = 0; i < CATEGORIES.length; i++) {
        const cat = CATEGORIES[i];
        if (cat.id === "recent" && !hasRecents)
            continue;
        out.push(cat);
    }
    return out;
}

function filter(query, categoryId, recentList) {
    const q = normalize(query);
    const cat = String(categoryId || "all");
    const out = [];

    if (q.length === 0 && cat === "recent") {
        const recents = Array.isArray(recentList) ? recentList : [];
        for (let i = 0; i < recents.length; i++) {
            const known = BY_EMOJI[recents[i]];
            if (known)
                out.push(known);
            else if (String(recents[i] || "").length > 0)
                out.push({ e: String(recents[i]), n: "Reciente", c: "recent", searchNorm: "" });
        }
        return out;
    }

    const terms = q.length > 0 ? q.split(/\s+/) : [];
    for (let i = 0; i < INDEXED.length; i++) {
        const it = INDEXED[i];
        if (q.length === 0 && cat !== "all" && it.c !== cat)
            continue;
        if (terms.length > 0) {
            let match = true;
            for (let t = 0; t < terms.length; t++) {
                if (it.searchNorm.indexOf(terms[t]) === -1 && it.e.indexOf(terms[t]) === -1) {
                    match = false;
                    break;
                }
            }
            if (!match)
                continue;
        }
        out.push(it);
    }
    return out;
}
