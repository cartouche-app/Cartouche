---
title: La ficha de un juego
description: Lo que te dice la ficha de un juego, cómo comprueba tu iPhone y todo lo que te deja hacer con tu juego.
sidebar:
  order: 2
---

Cada juego tiene una ficha: **Detalles** en la pantalla de inicio, o <kbd>X</kbd> en un mando. Dice si el juego funciona en tu iPhone o iPad, y reúne todo lo que puedes hacer con él.

![La ficha de un juego](../../../../assets/screens/es-iphone-sheet-mine.webp)

## Arriba

- **Jugar** y **Ajustes del juego** para tu propio juego; **Reanudar**, **Ajustes del juego** y **Salir** mientras está [en pausa detrás de la consola](/es/iphone/playing/).
- **Instalar desde** tu carpeta de juegos, para un juego que está allí y aún no está instalado, o **Importar mi copia** para un juego que no tienes.
- **Actualizar desde** tu carpeta de juegos cuando tiene una compilación más reciente, con la compilación instalada y la más reciente.
- Debajo de **Jugar**, para un juego que [necesita más memoria de la que tiene detrás de la consola](/es/iphone/playing/#un-juego-que-necesita-más-memoria), o que tiene el [**Micrófono**](/es/iphone/game-settings/#micrófono) activado, una línea dice que se abre en lugar de Cartouche, y que volver a Cartouche lo cierra.

## Lo que te dice

- **La descripción**, la tuya o la de IGDB. El iPhone la traduce al idioma de Cartouche, con **Ver el original** al lado.
- **Tiempo de juego y tamaño:** cuánto has jugado, cuántas veces y cuándo por última vez; el espacio que ocupan el juego y sus datos en este iPhone, y el tamaño de su IPA en tu carpeta de juegos.
- **Lo que necesita el juego** frente a lo que tiene este iPhone: la memoria, la versión de iOS y el chip gráfico. Cuando todo está, se resume en una línea, *Este iPhone tiene lo que necesita*.
- **Resultados de los testers**, los de tu modelo primero: cómo funciona el juego en él, según lo que midieron otros jugadores. Sus notas también se traducen.
- **Detalles técnicos:** los ajustes recomendados, lo que nxnative dice del juego y la compilación instalada.

En un iPhone cuyo chip gráfico no lee texturas BC (iPhone 15 y anteriores), un juego funciona en cuanto está compilado para él, con nxnative-nobc ([iPhone 11 a 15](/es/start/requirements/#iphone-11-a-15)). La ficha de un juego del que no tienes copia dice cómo funcionaría esa compilación, y quién la hace. Una copia compilada así dice *Texturas convertidas para esta GPU por la compilación de este juego*; cualquier otra se detiene antes de su primera imagen, y su ficha lo dice.

## Lo que puedes hacer

- **[Ajustes del juego](/es/iphone/game-settings/):** fotogramas por segundo, escala de renderizado, portátil o en la base, idioma del juego, y más.
- **[Partidas guardadas](/es/iphone/saves/):** dónde se guardan, restaurar una copia anterior o traer una partida de tu consola.
- **[Mods](#mods):** archivos que cambian las texturas, los textos, la música o los niveles del juego, activados en el orden que elijas.
- **[Trucos](#trucos):** el archivo de trucos de Atmosphère del juego, con los trucos que quieras marcados.
- **[Amiibo](#amiibo):** uno de tus amiibo, de los archivos `.bin` de tus propias figuras, en el lector del juego cuando se inicia, o mientras se juega.
- **[Álbum](#álbum):** las capturas que el juego guardó desde su modo foto, para conservarlas en Fotos o compartirlas.
- **Editar la información del juego:** da a tu juego un nombre, una plataforma, un género, una descripción y una portada propios, desde Fotos o Archivos. Se quedan en este iPhone. **Volver a la información de Cartouche** los deshace. Un juego fuera de la lista de nxnative, compilado con una bifurcación por ejemplo, encuentra su portada y su género en IGDB por su nombre.
- **Siri y pantalla de inicio:** qué decirle a Siri, *«Juega a Stardew Valley en Cartouche»*, cómo dar al juego su propio icono en la pantalla de inicio con la acción de Atajos **Jugar a un juego**, y cómo abrirlo cuando tu mando se conecta.
- **Compartir el registro:** el registro del juego, para quien te ayuda, por Mensajes, Mail o AirDrop, o **Enviar a Cartouche**, que primero quita tus rutas, direcciones y nombres. Para enviarlo a Cartouche, toca lo que salió mal: **Cierre inesperado**, **Bloqueo o carga infinita**, **Imagen**, **Sonido**, **Lentitud** o **Todo va bien**. Si ninguno encaja, escríbelo. Ves lo que se envía antes de que se envíe.
- **Compilaciones en** tu Mac: con un Mac emparejado, cómo va allí la compilación del juego, y un botón para compilarlo o detenerlo. Mira [Tu iPhone y tu Mac](/es/mac/iphone/).
- **Copiar a** tu carpeta de juegos, y **Desinstalar**, que pregunta si sus partidas guardadas se quedan.

<div class="screens">

![Editar la información del juego](../../../../assets/screens/es-iphone-game-info.webp)

![Siri y pantalla de inicio](../../../../assets/screens/es-iphone-game-shortcuts.webp)

![El registro de un juego, listo para compartir](../../../../assets/screens/es-iphone-gamelog.webp)

</div>

## Mods

Un mod cambia las texturas, los textos, la música o los niveles de un juego: el juego lee sus archivos en lugar de los suyos. **Mods**, en la ficha, dice cuántos están activados. **Añadir un mod** toma uno de Archivos, como carpeta o como ZIP, tal como circulan los mods: Cartouche guarda su carpeta `romfs`, esté donde esté dentro. Si lo que eliges contiene varios mods, llegan todos, desactivados.

- Activa o desactiva cada mod. Cuando dos cambian el mismo archivo, gana el de más arriba: **Subir** y **Bajar** fijan el orden. Puede haber hasta 16 activados a la vez.
- Los cambios se aplican la próxima vez que inicies el juego. Sal antes del juego si está en pausa detrás de la consola.
- Un mod añadido con otra versión del juego lo indica: un mod hecho para una versión puede no funcionar con otra.
- Un mod que también cambia el código del juego, con una carpeta `exefs`, no puede funcionar en un iPhone o un iPad: iOS solo ejecuta el código firmado con el juego. Cartouche lo dice y lo deja fuera. Cartouche en el Mac lo acepta ([La consola en el Mac](/es/mac/console/)); uno que llega desde tu Mac por tu carpeta de partidas guardadas queda desactivado aquí.
- Con una carpeta de partidas guardadas, elegida en **Sistema › Almacenamiento**, tus mods te siguen a tus otros iPhone, iPad y Mac, en el mismo orden, cada uno activado o no como aquí: se van con las partidas guardadas del juego, y llegan cuando instalas el juego y antes de jugar. Un mod eliminado aquí desaparece también de tus otros dispositivos. Sin carpeta, se quedan en este iPhone. **Eliminar** quita un mod y sus archivos.

Cartouche no descarga ningún mod: traes los tuyos.

## Trucos

Un truco cambia valores en la memoria del juego mientras se juega: vidas, dinero, objetos. Cartouche lee los archivos de trucos de Atmosphère, los archivos de texto que se comparten para una Switch, cada uno con el nombre de la build del juego para la que está hecho, como `0123456789ABCDEF.txt`. **Trucos**, en la ficha, dice cuántos están marcados. **Añadir trucos** toma el archivo del juego de Archivos, como `.txt`, o una carpeta o un ZIP que lo contiene, en su raíz o en `atmosphere/contents/<title ID>/cheats/`, como en la tarjeta microSD de una Switch.

- Marca los trucos que quieras. El código maestro de un archivo siempre está activo: los otros trucos pueden necesitarlo. Un archivo con secciones muestra los trucos de cada una bajo su nombre.
- Un archivo que `scripts/cheat_anchor.py` de nxnative hizo para la versión instalada dice más, en el `<build>.meta.tsv` que escribe a su lado, que **Añadir trucos** trae con el `.txt`: la nota de un truco, bajo su nombre; un par de activar y desactivar, como un solo truco que marcar; un valor que escribes bajo su truco, dentro de sus límites, desde el próximo inicio del juego, o el del archivo si lo dejas vacío; y un truco que se aplica una vez, mientras el juego está en marcha, desde la ventana Cheats de nxnative en un Mac, que un iPhone no puede aplicar. Los trucos que dejó fuera de esta versión aparecen en **No están en esta versión**.
- Los trucos marcados se aplican la próxima vez que inicies el juego. Sal antes del juego si está en pausa detrás de la consola. Un truco puede hacer que un juego se comporte de forma extraña: si pasa, desmárcalo, o **Desmarcarlos todos**.
- Un archivo de trucos está hecho para una versión del juego: la ficha muestra los trucos de la versión instalada y guarda aparte los archivos de otras versiones, que solo funcionan con la suya. Un `.txt` cuyo nombre no dice su versión se toma para la versión instalada. Cuando la versión instalada no tiene ninguno, Cartouche en tu Mac lo hace a partir del archivo de otra versión, con `cheat_anchor.py` de nxnative, que no puede ejecutarse en un iPhone, y llega aquí a través de tu carpeta de partidas guardadas ([La consola en el Mac](/es/mac/console/#trucos)).
- En un iPhone o un iPad solo funcionan los trucos que cambian los datos del juego: uno que cambia su código se queda desactivado, ya que iOS solo ejecuta el código firmado con el juego. Un truco con una instrucción que nxnative no ejecuta, o una línea que no es código, también se queda desactivado, y dice por qué.
- Con una carpeta de partidas guardadas, tus trucos te siguen a tus otros dispositivos, marcados como aquí. Un truco que cambia el código del juego, marcado en tu Mac, sigue desactivado en este iPhone, y marcado para tu Mac. Sin carpeta de partidas guardadas, se quedan en este iPhone. **Eliminar estos trucos** quita el archivo, aquí y en tus otros dispositivos.

Cartouche no descarga ningún truco: traes los tuyos.

## Amiibo

Un amiibo es una figura que un juego lee para desbloquear algo: un traje, un objeto, un personaje. Cartouche lee los archivos `.bin` extraídos de tus propias figuras, la copia del chip de la figura, de 520 a 572 bytes. **Amiibo**, en la ficha, dice con cuál se inicia el juego. **Añadir amiibo** toma uno o varios archivos de Archivos, o una carpeta que los contiene: los añades una vez, y cada juego puede elegir uno.

- Elige el amiibo con el que se inicia el juego, o **Ningún amiibo**. El juego lo encuentra la primera vez que busca uno tras iniciarse, una vez por partida, como una figura que se coloca en el mando y se retira.
- La elección se aplica la próxima vez que inicies el juego. Mientras el juego está en pausa detrás de la consola, **Colocar** pone un amiibo en su lector al momento, para cuando el juego pida uno; colócalo de nuevo cada vez que el juego lo pida. **Quitarlo del lector** lo vacía. Un juego iniciado antes de que añadieras tu primer amiibo tiene que volver a iniciarse para ello.
- Lo que la figura guarda de sí misma no pasa: su apodo, su Mii y su progreso. El juego la ve nueva, y guarda en este iPhone lo que registra para ella.
- Un archivo que no es el de un amiibo, o que no tiene su tamaño, se queda fuera, y Cartouche dice por qué.
- Un juego compilado antes del 30 de noviembre de 2026 no lee amiibo: vuelve a compilarlo.
- Con una carpeta de partidas guardadas, elegida en **Sistema › Almacenamiento**, tus amiibo te siguen a tus otros iPhone, iPad y Mac, y también el amiibo con el que empieza cada juego: llegan cuando instalas un juego y antes de jugar. Un amiibo quitado aquí desaparece también de tus otros dispositivos, y dos amiibo con el mismo nombre añadidos en dos dispositivos se conservan los dos, uno con un número después de su nombre. Sin carpeta de partidas guardadas, se quedan en este iPhone. **Quitar** elimina uno, para todos tus juegos.

Cartouche no da ningún archivo de amiibo: traes los tuyos.

## Álbum

Un juego con modo foto, o con una cámara propia, guarda sus capturas en su álbum, como en una consola. Desde su primera captura, la ficha muestra las más recientes en fila; **Álbum** las abre todas, las más recientes primero, y una captura en grande, la siguiente a un deslizamiento.

- **Guardar en Fotos** conserva una captura en tu fototeca, con la fecha en que el juego la guardó; **Guardar todas en Fotos** las conserva todas. La primera vez, iOS pregunta si Cartouche puede añadir a Fotos: solo añade capturas, y nunca lee tu fototeca.
- **Compartir** envía una captura por Mensajes, Mail o AirDrop, o a otra app; **Compartir todas** las envía todas.
- **Eliminar** borra una captura de este iPhone, tras preguntarte. Una copia guardada en Fotos se queda allí.
- Las capturas se guardan con las partidas del juego en este iPhone, y se borran con ellas: guárdalas en Fotos para conservarlas.

Un juego construido con un nxnative anterior al 23 de noviembre de 2026 no guarda ninguna captura: **Guardar** en su modo foto falla. Vuelve a construirlo con un nxnative más reciente para guardarlas.

## Juegos fuera de la lista de nxnative

Un juego para el que Cartouche no tiene ficha se muestra igualmente, como *Aún sin ficha*, y se abre: Cartouche simplemente no puede comprobar lo que necesita. Su portada viene de IGDB por su ID de título o su nombre.
