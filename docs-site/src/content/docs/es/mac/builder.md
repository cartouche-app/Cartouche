---
title: Compilar tus juegos
description: La biblioteca del Builder, compilar y volver a compilar tus juegos cuando nxnative los mejora, la cola, la tanda nocturna y para qué iPhone se compilan los juegos.
sidebar:
  order: 2
---

**Builder**, arriba en la ventana o <kbd>⌘</kbd><kbd>2</kbd>, muestra el Builder. Compila cada uno de tus juegos con nxnative en una IPA para el iPhone y el iPad, y en una app para este Mac, los pone en tu carpeta de juegos y los vuelve a compilar cuando nxnative los mejora.

![La biblioteca del Builder](../../../../assets/screens/es-mac-library.webp)

## La biblioteca

**Biblioteca** muestra tus juegos con sus portadas: los de tu carpeta de dumps, y aquellos cuya IPA está sola en tu carpeta de juegos. Cada uno dice si está al día, si toca recompilarlo y por qué, si se compiló por la noche, si falló y qué falló, o si se cierra al iniciarse. Fíltralos por **Todos**, **Por recompilar**, **Al día** o **Por revisar**.

La ficha de un juego muestra lo que nxnative cambió para él desde su compilación, su IPA y su app para este Mac, **Compilar**, **Recompilar** o **Compilar de nuevo**, si se sigue, y para qué se compila.

![La ficha de un juego en el Builder](../../../../assets/screens/es-mac-game.webp)

## Compilar

Abre un juego y elige **Compilar**. La primera compilación de un juego grande lleva horas; las siguientes reutilizan su carpeta de compilación y llevan minutos. **Compilaciones** muestra la tanda en curso, juego a juego y paso a paso, su cola, y las tandas anteriores con sus informes.

![La tanda en curso, y su cola](../../../../assets/screens/es-mac-builds.webp)

- Un juego pedido mientras compila una tanda, con **Añadir a la cola**, espera su turno al final de la tanda.
- **Detener este juego** detiene solo el juego que se compila; **Detener todo** detiene la tanda y vacía su cola.
- Una notificación avisa cuando termina una tanda.

## Actualizaciones y DLC

Pon la actualización y los DLC de un juego con él en tu carpeta de dumps: el Builder los compila con el juego, la actualización más reciente y cada DLC.

- **Los paquetes** (`.nsp`, `.xci`, `.nsz`, `.xcz`) pueden estar junto al juego, en una carpeta propia, como `Zelda/Update/`, o en cualquier otro sitio de la carpeta de dumps: el Builder reconoce su juego por su ID de título. Necesitan `prod.keys`, elegido en el asistente de configuración o en los ajustes.
- **Un dump** los guarda en `updates/<version>/` y `dlc/`.
- **El `.nup` de un juego de Switch 2** lleva los que contiene. Su actualización y sus DLC también pueden estar en archivos `.nup` propios, junto al del juego o en cualquier otro sitio de la carpeta de dumps: el Builder hace con todos un solo juego. Una actualización que solo lleva los archivos modificados necesita también la versión de la que parte.
- **Un `.nup` sin sus DLC** los toma como imágenes: pon la imagen de cada DLC, `1.img`, `2.img`… según su número, en una carpeta llamada `aoc` junto al `.nup`, en la carpeta del juego. nxnative hace una imagen así de cada DLC con el que compila un juego, en la carpeta `aoc` de la carpeta de compilación del juego. Un `.nup` que lleva sus propios DLC conserva esos.
- **Una actualización o un DLC nuevo** en la carpeta de dumps hace que el juego se vuelva a compilar. Cartouche en el iPhone ofrece entonces la actualización en la ficha del juego, conservando las partidas guardadas.

## Cuando nxnative mejora tus juegos

nxnative recibe decenas de cambios al día. El Builder lee lo que cambió desde la compilación de cada juego, y solo vuelve a compilar un juego cuando gana algo:

| Un juego se vuelve a compilar cuando | |
| --- | --- |
| nunca se compiló, o su IPA salió de la carpeta de juegos | |
| su carpeta tiene archivos nuevos | una nueva actualización, un DLC o un dump |
| un cambio de nxnative está hecho para él | su perfil, o una corrección que lo nombra |
| cambió el código compartido de nxnative | cada semana por defecto; o enseguida, o nunca, en los ajustes |
| el nxnative con el que se compiló hace que se cierre al iniciarse | en cuanto otro nxnative lo hace funcionar |
| cambió Xcode | |

¿**nxnative mejoró** algunos de tus juegos? **Recompilar todo** los compila. Cartouche en el iPhone ofrece entonces cada actualización en la ficha del juego, conservando las partidas guardadas.

¿**Se cierra al iniciarse**? Un cambio de nxnative puede romper un juego que aun así se compila sin errores, y las partidas de los jugadores de Cartouche dicen cuál. **Recompilar**, o la compilación de la noche, vuelve a hacer entonces el juego con un nxnative que lo hace funcionar. La ficha del juego dice si nxnative lo ha corregido, y con qué se compila hasta entonces.

Un juego cuya compilación falló espera a que cambien nxnative, sus archivos o tus `prod.keys` en lugar de volver a fallar cada noche; **Compilar de nuevo** lo compila enseguida.

## Cada noche

**Compilar lo pendiente cada noche**, en los ajustes, compila lo que nxnative mejoró a la hora que elijas, incluso con la app cerrada. El Mac se mantiene activo mientras compila, y una notificación dice cómo fue. Un recurso compartido de tu NAS que no está montado se vuelve a montar solo.

## Compilado para el iPhone y el Mac

Cada juego se compila para el iPhone y el iPad, y también para este Mac, salvo que desactives uno de los dos en **Compilar para**, para todos los juegos en **Ajustes › Compilaciones**, o para un juego en su ficha. Mira [Jugar en el Mac](/es/mac/console/#jugar-en-el-mac).

## Compilar para cada uno de tus iPhone

El iPhone 15, el iPhone 15 Plus y los modelos anteriores tienen un chip gráfico que no lee texturas comprimidas en BC, que nxnative necesita. **Ajustes › Compilaciones › Compilar para** dice para quién son los juegos: tus iPhone emparejados, por defecto, o un modelo que elijas. Cuando uno de ellos no lee texturas BC, el Builder compila cada juego con [nxnative-nobc](https://github.com/mianmuhammadse/nxnative-nobc), una bifurcación distinta de nxnative de mianmuhammadse que convierte esas texturas; si no, con nxnative. El ajuste dice con cuál y por qué.

## Poco espacio en el Mac

Cada juego conserva una carpeta de compilación que acelera su siguiente compilación. El Builder evita que el disco se llene: quita los archivos que extrae en cuanto termina una compilación, quita las carpetas de compilación usadas hace más tiempo cuando el disco se queda corto, y dice antes de una compilación cuánto espacio falta. **Almacenamiento** muestra lo que conserva el Builder, con **Liberar**.

## Cuando una compilación no sale

El error bajo un juego en **Compilaciones** dice qué hacer cuando puedes actuar: un disco lleno, archivos del juego dañados que volver a copiar desde tu consola, unas `prod.keys` más antiguas que el juego, una actualización o el juego base que falta en tus dumps, o un Xcode que actualizar. Cuando el problema son tus claves, **Elegir prod.keys…**, en la ficha del juego o al final de la tanda, toma otras, y los juegos que detenían se vuelven a intentar en la próxima compilación. El NUP de un juego de Switch 2 se lee entero en segundo plano antes de compilarse: si está dañado, la biblioteca dice **Archivo dañado**, y el juego no se compila hasta que lo vuelvas a copiar o vuelvas a hacer su NUP. Cuando un juego está en varios archivos `.nup`, su ficha dice cuál. Cuando el último cambio de nxnative rompe la compilación de un juego, el Builder lo compila con un cambio anterior que funcionaba, por sí solo.

## Lo que nunca hace

Nunca descarga, comparte ni sube un juego, una clave ni una IPA a ningún sitio salvo tu propio almacenamiento: compila los juegos que posees a partir de tus propios archivos, en tu Mac, en tu propia carpeta de juegos.
