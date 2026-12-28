---
title: Privacidad
description: Lo que envía Cartouche, adónde, y lo que nunca envía.
sidebar:
  order: 1
---

## Tus juegos, partidas guardadas y cuentas

Cartouche no envía tus juegos ni tus partidas guardadas a ningún sitio salvo al almacenamiento que configuras tú mismo, con tu propia cuenta. Las contraseñas se quedan en el llavero de tu iPhone, y solo van a tu Mac emparejado, cifradas. Tu cuenta de Apple solo va a Apple, para firmar Cartouche y tus juegos. Para renovar Cartouche desde tu Mac, Cartouche para Mac envía tu contraseña solo a Apple, y guarda solo la sesión que Apple da a cambio, legible solo por tu cuenta del Mac, nunca la contraseña. Cuando reinstala Cartouche encima de sí mismo, descarga Cartouche solo desde sus versiones en GitHub. Cartouche no descarga ningún juego salvo los que Cartouche Cloud compiló para la cuenta a la que lo vinculaste. Los archivos de tu consola, sus caras de los Mii y tus Mii, se quedan en tu iPhone o tu Mac, en cada juego que juegas allí.

Las capturas que tus juegos guardan en su álbum se quedan en tu dispositivo: Cartouche solo añade una a Fotos cuando se lo pides, con el acceso que solo añade a tu fototeca, y nunca la lee.

## Mediciones de juego

Después de cada juego, Cartouche envía lo que nxnative midió mientras funcionaba, y, mientras lo usas, sus propios eventos, para que los juegos funcionen mejor en iPhone, iPad y Mac:

- **Por cada sesión de juego:** fotogramas por segundo, tiempos de fotograma y de gráficos, tirones, preparación de shaders, memoria, temperatura y energía, cuántos mods estaban activados y cuántos trucos marcados, cuántas capturas guardó el juego en su álbum, si el juego tenía las caras de los Mii de tu propia consola y cuántos de sus Mii leyó, y cómo terminó la sesión.
- **Sobre tu dispositivo:** su modelo, su versión de iOS o de macOS, su idioma y su memoria, la versión de Cartouche, y un número aleatorio de esta copia de Cartouche.
- **Los propios eventos de Cartouche:** inicios, instalaciones, actualizaciones, renovaciones e inicios de sesión, como recuentos y resultados, y los errores que muestra, por sus códigos y el paso en que se detuvieron.
- **En el Mac, también los del Builder:** las herramientas que instala, cada juego que compila, por su número, con lo que tardó o por qué falló, el espacio que libera, cuántos iPhone están emparejados, y sus errores, dichos del mismo modo.

Nunca tu cuenta de Apple, el nombre de tu iPhone o de tu Mac, tus archivos, las direcciones de tu almacenamiento, ni el registro de un juego o de una compilación.

Cada juego también envía por sí mismo a nxnative la lista de los shaders que preparó, con el número y la versión del juego, para que la primera partida de todos tenga menos tirones: va al buzón de nxnative, nunca a Cartouche, y no dice nada de ti ni de tu dispositivo. Desactivar las mediciones de juego también la detiene.

Una vez al día antes de una partida, Cartouche pide al repositorio de nxnative en GitHub la lista más reciente hecha con las de todos, solo por el número del juego, y la pone junto a las partidas guardadas del juego. GitHub ve de qué juego se pide la lista, como cualquier sitio ve lo que se le pide. Desactivar las mediciones de juego también la detiene.

**Sistema › Mediciones de juego** muestra lo que se envía y cuándo, lo desactiva, y **Borrar lo que envió este iPhone** elimina todos los informes de esta copia de Cartouche. En el Mac, la página Sistema de la consola tiene lo mismo, y **Enviar mediciones de uso**, en **Ajustes › General**, es el mismo interruptor.

Los informes van al servidor del proyecto, que los guarda 25 meses en la Unión Europea, con el día en que llegaron, nunca la hora ni la dirección de la que vienen. Nada de lo que dicen se publica si no viene de al menos tres iPhone o Mac: cada semana, las cifras de los juegos, en sus fichas y para los desarrolladores de nxnative y de [nxnative-nobc](/es/start/requirements/#iphone-11-a-15), para que vean qué juegos funcionan bien y dónde; dos veces al día, la lista de las versiones de nxnative con las que un juego se cierra al abrirse, para que Cartouche para Mac y Cartouche Cloud no compilen con ellas.

## Informes y registros

Un informe o un registro solo sale de tu dispositivo cuando lo envías, como tú elijas. Enviado a Cartouche, va sin contraseñas, nombres ni direcciones de servidores, nombres de usuario ni cuenta de Apple. El proyecto lo guarda después en su repositorio privado en GitHub, en Estados Unidos, que solo él lee.

## Los juegos que Cartouche no conoce

Para un juego tuyo que Cartouche no conoce, compilado con una bifurcación de nxnative por ejemplo, Cartouche pide al servidor del proyecto su portada, su género y su descripción, que vienen de IGDB. Envía el nombre del juego, como lo da tu copia o como lo renombraste, y si es para Switch o Switch 2, nada más, estén activadas o no las mediciones de juego. El servidor guarda 30 días la respuesta de IGDB para ese nombre, nunca quién la pidió.

## Cartouche Cloud

Tu copia se borra en cuanto el juego está compilado; el juego compilado se queda dos días, solo para tu cuenta. Tus claves nunca salen de tu ordenador. Su propia [página de privacidad](https://build.cartouche.cloud/privacy) tiene el detalle.

## Las demás conexiones

Cartouche pide sus nuevas versiones a GitHub, o, en el iPhone, al servidor del proyecto cuando GitHub no responde, y las portadas de los juegos al servidor de IGDB. En el Mac, también toma nxnative de GitHub, y las herramientas del Mac de Homebrew y Apple, como sus instaladores. Cada uno ve lo que se le pide y la dirección que lo pide, como cualquier sitio, y nada de tus cuentas. El servidor del proyecto no guarda ningún registro de ello.

Para iniciar sesión en Apple con tu cuenta de Apple, y después en cada renovación o actualización, Cartouche, como Cartouche para Mac y el Instalador de Cartouche, también pide a servidores que mantienen voluntarios, no el proyecto, lo que necesita para presentarse ante Apple como un Mac. Ven la dirección que lo pide y un número elegido al azar para ello, nunca tu cuenta de Apple, su contraseña ni el código que envía Apple.

## El texto completo

Todo lo que envía Cartouche, adónde va y durante cuánto tiempo: [docs/privacy.md](https://github.com/cartouche-app/Cartouche/blob/main/docs/privacy.md) (en inglés).

Esta documentación no pone ninguna cookie, no carga nada de otro sitio y no mide nada.
