---
title: Preguntas
description: Las preguntas que se hacen sobre Cartouche, Cartouche para Mac y Cartouche Cloud.
sidebar:
  order: 2
---

## ¿Cartouche es gratis?

Sí. Es software libre bajo la AGPL-3.0, y funciona con una cuenta de Apple gratuita. Solo Cartouche Cloud, que compila tus juegos si no tienes Mac, es de pago, por cada compilación que sale bien.

## ¿Necesito un ordenador?

No con SideStore: [añádele la fuente de Cartouche](/es/start/sidestore/). Si no, una vez, para instalar Cartouche desde un Mac o un PC con Windows. Después se renueva y se actualiza desde el iPhone o el iPad. Para compilar tus juegos hace falta un Mac con Apple silicon, con Cartouche para Mac, o un ordenador y Cartouche Cloud.

## ¿Qué juegos funcionan?

Los que nxnative ejecuta de forma nativa. En Cartouche, **Todos los juegos** lista cada juego que tiene un perfil en nxnative, y su ficha dice si funciona en tu iPhone o iPad; el filtro **En Mac** muestra los que nxnative ejecuta en el Mac.

## ¿Cartouche viene con estos juegos?

No. Cartouche no proporciona ningún juego, ninguna clave ni ningún firmware: compilas los tuyos a partir de tus propias copias. Muestra sus portadas oficiales, que vienen de IGDB. Mira [Ningún juego incluido](/es/about/legal/).

## ¿Cómo compilo mis juegos?

Con [Cartouche para Mac](/es/mac/install/), en un Mac con Apple silicon: muéstrale la carpeta de tus copias y tu carpeta de juegos, e instala lo que necesita, compila cada juego con nxnative y lo vuelve a compilar cuando nxnative lo mejora. Sin Mac, [Cartouche Cloud](/es/cloud/) los compila por ti.

## ¿Puedo añadir las actualizaciones y los DLC de un juego?

Sí. Con Cartouche para Mac, ponlos con el juego en tu carpeta de dumps: el Builder los compila con él, y vuelve a compilar el juego cuando añades uno nuevo. Con Cartouche Cloud, envíalos con el juego base. Mira [Actualizaciones y DLC](/es/mac/builder/#actualizaciones-y-dlc) en el Mac, y [en Cartouche Cloud](/es/cloud/#actualizaciones-y-dlc).

## ¿Cartouche funciona en iPad y en Mac?

En un iPad con chip M1 o posterior, es la misma app que en el iPhone ([En iPad](/es/iphone/ipad/)). En un Mac con Apple silicon, Cartouche para Mac compila cada uno de tus juegos también para el Mac y lo juega allí, con las mismas partidas guardadas y las mismas conexiones que tu iPhone y tu iPad.

## ¿Mis juegos cuentan en las tres apps de una cuenta gratuita?

No. Tus juegos funcionan dentro de Cartouche, que es la única app tuya que necesitan.

## ¿Puedo jugar en la tele?

Sí: conecta el iPhone a la tele con un cable, o duplica su pantalla con AirPlay. La tele muestra solo el juego, y los controles se quedan en el iPhone. No hay versión para Apple TV.

## ¿Puedo jugar con otros?

Sí, en un juego con modo multijugador local: cada jugador en su iPhone, iPad o Mac, en la misma Wi-Fi, con **Juego en red local** activado en los ajustes del juego ([cómo se hace](/es/iphone/playing/#con-otros-en-la-misma-wi-fi)). No por Internet.

## ¿Qué mandos funcionan?

Los mandos que admite iOS, por Bluetooth o por cable: cada pantalla de Cartouche, y tus juegos, los aceptan. La pantalla táctil también funciona en todas partes.

## ¿Puedo usar mi propio certificado de firma?

Sí, desde un ordenador, con el Instalador de Cartouche: mira [Tu propio certificado](/es/installer/own-certificate/). Una copia de Cartouche firmada por otra app en el iPhone no abre ningún juego, salvo la de la fuente de Cartouche para SideStore.

## ¿Qué guarda Cartouche Cloud de mis juegos?

Tu copia, mientras se compila: se borra en cuanto el juego está compilado, y como muy tarde dos días después de enviarla. El juego compilado se queda dos días, solo para tu cuenta. Tus claves nunca le llegan. Mira [Cartouche Cloud](/es/cloud/#lo-que-conserva).

## ¿Cartouche envía datos?

Mediciones de tus sesiones de juego, como los fotogramas por segundo y la memoria, y, en el Mac, de sus compilaciones, para que los juegos funcionen mejor; nunca tus archivos, tus partidas guardadas ni tus cuentas. Puedes desactivarlas en **Sistema › Mediciones de juego**, en el iPhone como en el Mac. Mira [Privacidad](/es/about/privacy/).

## ¿Cómo elimino Cartouche?

**De un iPhone o un iPad**, bórralo como cualquier app. Sus juegos se van con él, y también sus partidas guardadas, salvo las de tu carpeta de partidas guardadas. Abre antes [**Sistema › Restablecer Cartouche**](/es/iphone/system/#restablecer-cartouche): nombra las partidas guardadas que no están en ella y puede enviarlas allí. Después borra tus juegos y, con ellos, lo que iOS conserva de una app borrada: tu ID de Apple y las contraseñas de tu almacenamiento. Para reparar o actualizar Cartouche, no lo borres: instálalo de nuevo encima, con la misma cuenta de Apple, y tus juegos y tus partidas guardadas se quedan.

**De un Mac**, desactiva **Compilar lo pendiente cada noche** en los ajustes, sal de Cartouche y ponlo en la papelera. Luego, en el Finder, elige **Ir › Ir a la carpeta**, escribe `~/Library/Application Support/Cartouche Builder` y pon también esa carpeta en la papelera: contiene nxnative, las carpetas de compilación de tus juegos, que son lo que más ocupa, y las contraseñas de tu almacenamiento. Si nunca elegiste una carpeta de partidas guardadas, su carpeta `Saves` contiene tus partidas: ponla antes en otro sitio. Tus dumps, tu carpeta de juegos y las apps de los juegos en este Mac se quedan.

## ¿Qué idiomas habla Cartouche?

Español, inglés, francés y alemán: Cartouche sigue el idioma de tu iPhone, iPad o Mac, igual que el Instalador. Esta documentación también.
