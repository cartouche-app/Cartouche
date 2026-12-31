---
title: La página Sistema
description: La firma de Cartouche y cómo se renueva, la comprobación de tu instalación, la automatización nocturna, las actualizaciones, la memoria, los archivos de tu consola, las mediciones de juego, informar de un problema, otras apps y restablecer Cartouche.
sidebar:
  order: 7
---

**Sistema**, en el dock de la consola o con el botón <kbd>Menu</kbd> del mando, se abre sobre la consola. **OK**, o de nuevo <kbd>Menu</kbd>, la cierra.

![La página Sistema](../../../../assets/screens/es-iphone-system.webp)

## Puesta a punto y firma

**Puesta a punto** muestra los pasos de la puesta a punto de Cartouche, marcados una vez hechos. **Firma** dice cuándo caduca la firma de Cartouche y los días que quedan.

![La firma y su renovación automática](../../../../assets/screens/es-iphone-system-signature.webp)

Una cuenta de Apple gratuita firma apps por siete días. El SideStore integrado renueva Cartouche solo, a través de WireGuard, con el túnel que añadió su puesta a punto, o a través de LocalDevVPN, que Cartouche conecta, si ya está en el iPhone:

- cada vez que abres Cartouche en los 3 últimos días de su firma;
- cuando tocas **Renovar ahora**, sin salir de Cartouche;
- cada noche, con la automatización de Atajos de [más abajo](#renovarse-cada-noche).

Con **Avisos de caducidad** activado, Cartouche te avisa 24 horas y 6 horas antes de caducar. Una vez caducado, Cartouche ya no se abre: vuelve a instalarlo con el [Instalador de Cartouche](/es/installer/), sobre esta copia, lo que conserva tus juegos y tus partidas guardadas.

¿Sesión de Apple caducada? Cartouche vuelve a iniciar sesión solo, o te lo pide, con **Volver a iniciar sesión**.

## Comprobar mi instalación

**Comprobar mi instalación**, bajo **Puesta a punto**, repasa todo lo que Cartouche necesita en este iPhone, de su firma a sus actualizaciones: el archivo de emparejamiento, la cuenta de Apple, el túnel, la memoria ampliada, tus carpetas de juegos y el espacio libre. Lo que va mal aparece primero, con un botón que lo arregla, como **Abrir la puesta a punto**, **Configura WireGuard** u **Obtener el Instalador de Cartouche**. Desliza la página hacia abajo para volver a comprobar.

![Comprobar mi instalación, con el túnel de WireGuard por configurar](../../../../assets/screens/es-iphone-check.webp)

**Copiar el informe**, al final, dice cómo está cada cosa, nunca tu cuenta de Apple, una dirección ni un nombre: pégalo en tu mensaje cuando [pidas ayuda](/es/help/support/).

## Renovarse cada noche

Una automatización en Atajos renueva Cartouche cada noche, aunque siga cerrado. iOS no deja que ninguna app la cree por ti, así que la creas una vez:

1. En Atajos, abre **Automatización** y toca **+**.
2. Elige **Hora del día**: las 4:00 por ejemplo, una hora en la que el iPhone se carga y tiene conexión, todos los días. Elige **Ejecutar inmediatamente** y toca **Siguiente**.
3. Toca **Nueva automatización en blanco**. WireGuard no necesita ninguna acción: con el **Wi-Fi** activado en **Activación bajo demanda**, en el túnel de Cartouche, está conectado siempre que el iPhone esté en Wi-Fi. Con LocalDevVPN, añade primero la acción **Enable LocalDevVPN**: conecta LocalDevVPN sin abrirlo.
4. Luego añade **Refresh All Apps**, entre las acciones de Cartouche y no las de LiveContainer, y toca **OK**.
5. De vuelta en Cartouche, toca **He creado la automatización**.

![La automatización, como la muestra Atajos](../../../../assets/screens/es-iphone-nightly-renewal.webp)

Cartouche sigue cada ejecución: **Renovar cada noche**, en la página Sistema, dice si está por crear, creada, activa o si falló y por qué, y qué arreglar.

:::tip[Con Tailscale]
iOS mantiene una sola VPN a la vez: mientras Tailscale está activado, WireGuard está apagado y la automatización no puede renovar Cartouche. Deja Tailscale apagado por la noche. LocalDevVPN desactiva Tailscale al conectarse: con él, añade la acción **Connect** de Tailscale al final de la automatización, y se vuelve a activar sola.
:::

## Actualizaciones

Cartouche ofrece sus nuevas versiones sobre la consola, y las instala solo a través de WireGuard o LocalDevVPN, sin ordenador. Luego se cierra: vuelve a abrirlo. Tus juegos, sus partidas guardadas y los ajustes de Cartouche se quedan.

Si una actualización se detiene porque WireGuard o LocalDevVPN no estaba conectado, su tarjeta lo dice y lleva al túnel: conéctalo y Cartouche vuelve a empezar la actualización por sí solo.

Tras una actualización, Cartouche se abre en **Novedades**, en tu idioma. **Sistema › Actualizaciones** también tiene **Buscar una actualización**, y las **Novedades** de las últimas versiones.

![Novedades, tras una actualización](../../../../assets/screens/es-iphone-whats-new.webp)

## Memoria

Cartouche obtiene la **memoria ampliada**, incluso con una cuenta de Apple gratuita. **Memoria** muestra el límite que iOS da aquí a Cartouche, el que dio al último juego detrás de la consola, y si la memoria ampliada está activa. **Mientras funciona un juego** tiene **Mantener Cartouche abierto detrás del juego** ([Jugar](/es/iphone/playing/#un-juego-que-necesita-más-memoria)), **Pausar si el mando se desconecta** ([Jugar](/es/iphone/playing/#si-el-mando-se-desconecta)) y **Mantener el sonido de otras apps**, que deja tu música o tu pódcast sonando bajo el sonido del juego ([Jugar](/es/iphone/playing/#tu-música-o-tu-pódcast)).

## Los archivos de tu consola

Las caras de los Mii, y los Mii que creaste, vienen de tu propia consola: Cartouche no las tiene, y sin ellas los Mii de un juego no tienen cara. **Sistema › Archivos de tu consola** las añade una vez, y cada juego las encuentra en su próximo inicio:

- **Las caras de los Mii:** la carpeta de los datos del sistema `0100000000000802` (MiiModel), o `0400000000000849` en una Switch 2, tal como la extraen las herramientas de tu consola.
- **Tus Mii:** `MiiDatabase.dat`, en la partida guardada del servicio de los Mii, `8000000000000030`.

Toca **Añadir archivos** y elige la carpeta o el ZIP que copiaste, o `MiiDatabase.dat` solo. Cartouche dice lo que llegó, y lo que falta o por qué deja fuera un archivo, como los archivos cifrados `.nca` de tu consola. Se quedan en este iPhone, y Cartouche no los envía a ninguna parte. **Quitar estos archivos** los quita de cada juego en su próximo inicio. Un juego compilado antes del 13 de noviembre de 2026 no los lee: vuelve a compilarlo.

## Almacenamiento, compilaciones y Cartouche Cloud

- **[Almacenamiento](/es/iphone/storage/):** tu carpeta de juegos, tu carpeta de partidas guardadas y tus lugares.
- **Compilaciones en** tu Mac: con un Mac emparejado, todas sus compilaciones, manejadas desde el iPhone ([Tu iPhone y tu Mac](/es/mac/iphone/)).
- **[Cartouche Cloud](/es/cloud/iphone/):** vincula este iPhone a tu cuenta y sigue los juegos compilados para ti.

## Mediciones de juego

Después de cada juego, Cartouche envía lo que nxnative midió mientras funcionaba, como los fotogramas por segundo y la memoria, para que los juegos funcionen mejor en iPhone, iPad y Mac. Nunca tu cuenta de Apple, el nombre de tu iPhone, tus archivos, las direcciones de tu almacenamiento ni el registro del juego. **Sistema › Mediciones de juego** muestra lo que se envía, lo desactiva y borra lo que envió este iPhone. Mira [Privacidad](/es/about/privacy/).

## Informar de un problema

**Informar de un problema** muestra un informe completo de lo que falló, con el modelo de este iPhone, las versiones y los últimos pasos y errores de Cartouche, sin contraseñas, nombres ni direcciones de servidores, nombres de usuario ni cuenta de Apple. Nada sale del iPhone hasta que eliges cómo: **Enviar a Cartouche**, en privado, o por Mensajes, Mail o AirDrop a quien te ayuda. Mira [Obtener ayuda](/es/help/support/).

![Informar de un problema](../../../../assets/screens/es-iphone-report.webp)

## Otras apps instaladas

Una IPA que instalaste y que no es un juego de nxnative aparece aquí, no en la consola. Se abre en lugar de Cartouche, y se puede desinstalar desde aquí.

## Restablecer Cartouche

**Restablecer Cartouche** borra todo lo que pusiste en Cartouche, tus juegos y sus partidas guardadas aquí, tus ajustes y tu almacenamiento, cierra tu sesión de Apple y de Cartouche Cloud, y luego lo abre de nuevo como la primera vez, sin ordenador. Las partidas guardadas que no están en tu carpeta de partidas guardadas se nombran antes, con **Enviarlas ahora a la carpeta de partidas guardadas**. Lo que guarda tu almacenamiento, el certificado y el archivo de emparejamiento se quedan.

## Licencias

Cartouche es software libre, hecho con el software libre de otros. **Sistema › Licencias** muestra su licencia y lleva a su código fuente, y después enumera cada componente con el que está hecho: toca uno para leer su licencia y encontrar la página de su proyecto.

## Idioma

Cartouche habla español, inglés, francés o alemán: sigue el idioma de tu iPhone.
