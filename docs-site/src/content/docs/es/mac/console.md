---
title: La consola en el Mac
description: La consola de Cartouche en el Mac, jugar allí tus juegos con tus partidas guardadas más recientes, y el mismo almacenamiento que tu iPhone.
sidebar:
  order: 3
---

**Console**, arriba en la ventana o <kbd>⌘</kbd><kbd>1</kbd>, muestra la consola de Cartouche, como en el iPhone: tus juegos compilados para este Mac, con sus portadas, el juego seleccionado con **Jugar**, y su ficha al lado.

![La consola de Cartouche en el Mac](../../../../assets/screens/es-mac-console.webp)

## Jugar en el Mac

**Jugar** abre el juego enseguida, a pantalla completa, con la ventana de Cartouche detrás, y con tus partidas guardadas más recientes. <kbd>⌃</kbd><kbd>⌘</kbd><kbd>F</kbd> lo pone en una ventana. Cuando el juego termina, Cartouche vuelve delante.

- **Ajustes del juego** abre los ajustes del juego en su ficha, como en el iPhone, con los propios del Mac: modo de pantalla, pantalla completa o ventana, y mandos.
- **Movimiento**, en esos ajustes, dice lo que sigue el juego cuando [apuntas o inclinas con movimiento](/es/iphone/game-settings/#movimiento): **Automático**, tu mando si tiene giroscopio, **El joystick derecho**, para uno que no lo tiene, o **Desactivado**. Mientras juegas, <kbd>⇧</kbd><kbd>⌘</kbd><kbd>G</kbd>, en la ventana del juego, pasa el joystick derecho de la cámara al movimiento, y al revés.
- El juego habla el idioma de tu Mac cuando lo tiene, hasta que elijas uno.
- Un juego que guarda tu NAS y que aún no está en este Mac también aparece: **Instalar desde el NAS** lo instala, y luego **Jugar** lo abre. **Detener**, en su tarjeta, interrumpe una instalación: lo que ya se ha copiado se borra, y la versión que ya tenías en este Mac se puede seguir jugando. El menú junto a **Mi biblioteca** los muestra todos, solo los **Instalados** en este Mac, o solo los que están **Sin instalar**, como en el iPhone.
- **Quitar de este Mac** manda su app a la Papelera; el juego se queda en tu carpeta de juegos.
- Cuando el último mando se desconecta durante una partida, el juego se pone en pausa 3 segundos después y Cartouche vuelve delante, que lo dice. Un mando conectado de nuevo reanuda el juego, como **Reanudar**, o el juego traído delante desde el Dock. **Sistema › Mientras funciona un juego** lo desactiva.

La ficha también dice cuánto has jugado el juego en este Mac y si funciona aquí.

## Tus partidas guardadas en el Mac

El Mac mantiene al día las partidas de los juegos jugados en él con tu carpeta de partidas guardadas, como hace el iPhone: la copia más reciente llega antes de que empiece un juego, y las partidas del Mac se van unos segundos después de que el juego guarde. Cuando ambos lados cambiaron, ganan las partidas escritas en último lugar y las otras se conservan como copia. Todos los perfiles del juego van con ellas, con el espacio que el juego hizo a cada uno, y los shaders que preparó vuelven, como en el iPhone. La ficha las muestra, con **Sincronizar ahora con …** y **Restaurar una copia**, y trae una partida de tu consola como en el iPhone. **Restaurar una copia** también muestra, en **En este Mac**, las copias que cada juego hace de sus partidas al arrancar, para volver al inicio de una partida ([Tus partidas guardadas](/es/iphone/saves/)).

Cuando tu carpeta de partidas guardadas lleva tres días sin estar disponible, por ejemplo en un NAS apagado, el inicio de la consola lo dice y abre la página Almacenamiento, que dice por qué. Las partidas se van en cuanto vuelve a estar disponible.

La copia en este Mac de un juego que guarda tu NAS queda fuera de Time Machine: vuelve desde el NAS. Las partidas guardadas del juego siguen entrando.

Sin una carpeta de partidas guardadas elegida por ti, Cartouche para Mac guarda las partidas en su propia carpeta, solo en este Mac: cuando termina tu primera partida, el inicio de la consola te propone elegir una, en iCloud Drive o tu NAS, y su × quita la propuesta para siempre.

## Mods

La ficha de un juego también tiene **Mods** en el Mac, como en el iPhone ([La ficha de un juego](/es/iphone/game-sheet/#mods)): añade un mod desde una carpeta o un ZIP de este Mac, actívalo o desactívalo y fija el orden. Un mod que también cambia el código del juego, con una carpeta `exefs` de módulos, funciona en el Mac: Cartouche prepara su código para la compilación del juego de este Mac al añadirlo, con nxnative, y de nuevo antes de que el juego arranque si se volvió a compilar. Bajo el mod, la ficha dice si su código está preparado; si nxnative no pudo prepararlo, el mod queda fuera del juego, y la ficha dice por qué, con **Volver a preparar** y **Copiar el informe**. Hace falta que el Builder haya instalado nxnative. Un mod que reemplaza el propio código del juego, su `main`, no funciona. Con una carpeta de partidas guardadas en una de tus conexiones, te siguen a tus iPhone y iPad, en el mismo orden y cada uno activado o no como aquí, y los suyos llegan aquí.

## Trucos

La ficha de un juego también tiene **Trucos** en el Mac, como en el iPhone ([La ficha de un juego](/es/iphone/game-sheet/#trucos)): añade el archivo de trucos del juego desde este Mac, como `.txt`, como carpeta o como ZIP, y marca los trucos que quieras. En el Mac, un truco que cambia el código del juego también funciona. Con una carpeta de partidas guardadas en una de tus conexiones, te siguen a tus iPhone y iPad, marcados como aquí: un truco que cambia el código del juego sigue desactivado allí, y marcado aquí. Un truco que se aplica una vez, de un archivo que hizo `cheat_anchor.py` de nxnative, se aplica mientras el juego está en marcha: en la barra de menús del juego, elige **Cheats › Show Cheats Window** (⇧⌘C) y después **Apply**.

Un archivo de trucos está hecho para una versión del juego: compilado de nuevo desde otra versión, el juego guarda sus trucos en **Otras versiones del juego**, que nxnative no ejecuta. En la página de una versión que no tiene ninguno, **Hacerlos a partir del archivo de la versión …** hace que `cheat_anchor.py` de nxnative cree ese archivo para la versión instalada, con el código del juego de las dos versiones, que Cartouche encuentra entre los archivos del juego en tu carpeta de dumps: su dump, su ZIP, o su NSP o XCI con tu `prod.keys`. Puede tardar unos minutos. Tus marcas y los valores que escribiste van con ellos, y un truco cuyo sitio no se encuentra en esta versión aparece en **No están en esta versión**. Con una carpeta de partidas guardadas, el nuevo archivo te sigue a tus iPhone y iPad, que no pueden crearlo.

## Amiibo

La ficha de un juego también tiene **Amiibo** en el Mac, como en el iPhone ([La ficha de un juego](/es/iphone/game-sheet/#amiibo)): añade los archivos `.bin` de tus propias figuras desde este Mac, y elige el que el juego encuentra en su lector cuando se inicia, o, mientras se juega, coloca uno en su lector desde la consola, como hace el menú Amiibo de la ventana del juego. Con una carpeta de partidas guardadas, tus amiibo y el amiibo con el que empieza cada juego te siguen entre este Mac y tus iPhone y iPad; sin carpeta, se quedan en este Mac.

## Álbum

La ficha de un juego también muestra su **Álbum** en el Mac, como en el iPhone ([La ficha de un juego](/es/iphone/game-sheet/#álbum)): las capturas que el juego guardó desde su modo foto, que nxnative guarda en la carpeta Imágenes de este Mac, en `nxnative`, en una carpeta para cada juego. **Guardar en Fotos**, **Compartir** y **Mostrar en el Finder** para cada captura o para todas; **Eliminar** lleva una captura a la Papelera.

## Sistema

**Sistema**, en el dock de la consola, abre la página Sistema del iPhone con las secciones propias de este Mac:

- **Tu primer juego:** la guía, en los tres pasos de este Mac: el asistente de configuración, un juego compilado para este Mac y ese juego jugado.
- **Almacenamiento:** tus conexiones, las mismas que las de tus iPhone emparejados, y las carpetas de juegos y de partidas guardadas del Mac ([más abajo](#el-mismo-almacenamiento-que-tu-iphone)).
- **Abrir el Builder**, con sus ajustes.
- **Mientras funciona un juego:** **Pausar si el mando se desconecta** ([arriba](#jugar-en-el-mac)).
- **Archivos de tu consola:** las caras de los Mii y tus Mii, añadidos una vez desde tu consola como en el iPhone ([La página Sistema](/es/iphone/system/#los-archivos-de-tu-consola)), en la carpeta propia de nxnative en este Mac, que lee cada juego.
- **Este Mac:** su modelo, su chip y su macOS, y si su chip gráfico tiene lo que necesita nxnative.
- **Actualizaciones:** las de Cartouche para Mac, con **Buscar una actualización** e **Instalar las actualizaciones automáticamente**.
- **Mediciones de juego**, **Licencias** e **Informar de un problema**, como en el iPhone.

## El mismo almacenamiento que tu iPhone

Tus iPhone emparejados y el Mac mantienen las mismas conexiones a tu almacenamiento, contraseñas incluidas: una carpeta compartida, un bucket S3, un servidor FTP o SFTP o tu Google Drive añadidos en uno llegan al otro. La carpeta de juegos y la carpeta de partidas guardadas que eliges en cualquiera de ellos las conservan los dos.

![La página Almacenamiento de la consola en el Mac](../../../../assets/screens/es-mac-console-storage.webp)

Cuando la carpeta de juegos elegida en el iPhone está en una de tus conexiones, el Builder le envía cada juego que compila, uno a uno, para que tu iPhone los encuentre aunque el Mac esté en reposo.
