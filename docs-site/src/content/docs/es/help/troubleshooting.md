---
title: Solución de problemas
description: Qué hacer cuando Cartouche no puede renovarse, un juego no se instala o no se abre, tu almacenamiento no responde o tu Mac no compila.
sidebar:
  order: 1
---

Bajo cada error, Cartouche dice por qué y qué hacer, y **Copiar el informe** da a quien te ayuda lo que necesita. En el iPhone y el iPad, [**Sistema › Comprobar mi instalación**](/es/iphone/system/#comprobar-mi-instalación) repasa todo lo que Cartouche necesita y pone un botón bajo lo que va mal. Estos son los casos más comunes.

## Firma y renovación

**Cartouche ya no se abre.** Su firma caducó: una cuenta de Apple gratuita firma apps por siete días, y Cartouche no se abrió en sus 3 últimos días ni se renovó por la noche. Vuelve a instalarlo con el [Instalador de Cartouche](/es/installer/), sobre esta copia, con la misma cuenta de Apple: tus juegos y tus partidas guardadas se quedan. Luego crea la [automatización nocturna](/es/iphone/system/#renovarse-cada-noche).

**La pantalla de inicio dice «El certificado ya no funciona».** iOS ya no lo acepta, quizá tras una instalación desde otro ordenador. Vuelve a iniciar sesión con tu cuenta de Apple: Cartouche toma uno nuevo.

**La pantalla de inicio dice «Configura WireGuard».** Cartouche se renueva a través del túnel de WireGuard, que aún no ha visto funcionar en este iPhone. Toca esa línea: la página que abre dice si el túnel está conectado, y cómo añadir el túnel de Cartouche y activarlo en WireGuard. La línea desaparece en cuanto el túnel ha funcionado una vez.

**Apple dice que la sesión caducó.** Cartouche ya no puede renovarse ni actualizarse hasta que vuelvas a iniciar sesión: elige **Volver a iniciar sesión** en la página Sistema, con la misma cuenta de Apple. Tus juegos y tus partidas guardadas se quedan.

**Cartouche dice «No hay ningún ID de Apple conectado: Cartouche no puede renovarse».** Borraste Cartouche y volviste a instalarlo, o este es tu segundo iPhone o iPad: el llavero, que iCloud comparte entre ellos, conserva tu cuenta de Apple, pero Cartouche no tiene la sesión iniciada aquí. Entonces inicia sesión solo, una vez, cuando su túnel está activado, y Apple puede pedirte un código. Si no lo hace, inicia sesión en **Sistema › Puesta a punto**, con la misma cuenta de Apple: hasta entonces, Cartouche no puede renovarse ni actualizarse. Tus juegos siguen funcionando.

**Apple responde «Your account information was entered incorrectly» (-20970).** Comprueba la cuenta de Apple y la contraseña que escribiste. Si Cartouche es anterior a la 0.25.0 (**Versión**, en la página Sistema), no son el problema: desde el 25 de diciembre de 2026, Apple rechaza todo inicio de sesión de esas versiones, y sin iniciar sesión no pueden actualizarse. Vuelve a instalar Cartouche sobre esta copia con el [Instalador de Cartouche](/es/installer/) más reciente, con la misma cuenta de Apple: tus juegos y tus partidas guardadas se quedan.

**Apple pide una contraseña específica de la aplicación.** No crees ninguna: no funciona en Cartouche. Vuelve a iniciar sesión con la contraseña de tu cuenta de Apple: a menudo funciona al siguiente intento. Si Apple vuelve a pedirla, inténtalo de nuevo al día siguiente.

**Apple revocó el certificado.** Lo más probable es que otra app u otro ordenador tomara uno nuevo con la misma cuenta de Apple. Cartouche ya no puede renovarse con él: vuelve a instalar Cartouche sobre esta copia con el Instalador de Cartouche, con la misma cuenta de Apple.

**Falta una parte de la app.** Cartouche lo dice cuando inicia sesión, se renueva o se actualiza. Vuelve a instalarlo sobre esta copia con el Instalador de Cartouche, que la restituye. Si tu propio SideStore instaló Cartouche, toca mejor **Reinstalar desde SideStore**, y elige **Keep App Extensions (Use Main Profile)** cuando SideStore pregunte.

**Cartouche dice que su IPA para SideStore se instaló sin su grupo de apps.** Algunas apps de firma quitan el grupo de apps que necesita el inicio de sesión de Cartouche. Instala Cartouche con el [Instalador de Cartouche](/es/installer/) desde un ordenador, o, con tu app de firma, firma la IPA para tu propio certificado, `Cartouche-<version>-Own-Certificate.ipa`, de las versiones de Cartouche en GitHub.

**Falta el archivo de emparejamiento.** En el Instalador de Cartouche, **Volver a poner el archivo de emparejamiento en Cartouche**.

**AltStore instaló Cartouche.** AltStore no le da a Cartouche ni el archivo de emparejamiento ni su certificado. Vuelve a instalar Cartouche sobre esta copia con el [Instalador de Cartouche](/es/installer/), con la cuenta de Apple que usa AltStore: tus juegos y tus partidas guardadas se quedan.

**La renovación no salió bien.** Comprueba que WireGuard está conectado, con el túnel de Cartouche activado, o que LocalDevVPN puede conectarse si lo tienes, y luego **Renovar ahora** en la página Sistema, que dice por qué falló.

![Una renovación que falló, en la página Sistema](../../../../assets/screens/es-iphone-system-renewal-failed.webp)

**La automatización nocturna no se ejecuta.** **Renovar cada noche**, en la página Sistema, dice lo que vio. En Atajos, comprueba que la automatización sigue ahí, activada, en **Ejecutar inmediatamente**, a una hora en la que el iPhone se carga y tiene conexión, y que ejecuta **Refresh All Apps**, la de Cartouche y no la de LiveContainer. Con WireGuard, comprueba que el **Wi-Fi** está activado en **Activación bajo demanda**, en el túnel de Cartouche; con LocalDevVPN, que **Enable LocalDevVPN** va antes de **Refresh All Apps**.

## Juegos

**Un juego no se instala: no hay espacio suficiente.** Cartouche dice cuánto ocupa el juego y cuánto espacio queda libre. Libera espacio y vuelve a instalarlo.

**La instalación no terminó.** Cartouche se cerró antes de que se instalara el juego, y lo que se había copiado se borra. Vuelve a empezar la instalación, sin cerrar Cartouche en el selector de apps antes de que termine. Para interrumpir tú una instalación, toca **Detener** bajo el progreso.

**La IPA está dañada.** Termina antes de tiempo, o un archivo cambió desde que se creó, como cuando una copia se detiene antes del final. Vuelve a copiarla desde donde se compiló.

**Cartouche dice que el archivo es tu copia del juego, o que no es una IPA.** Cartouche instala un juego desde su IPA, que nxnative crea a partir de tu propia copia del juego. Toca **Cómo conseguir un juego** en el mensaje: tu Mac la compila con Cartouche o, sin Mac, lo hace Cartouche Cloud. Consulta [Tu primer juego](/es/start/first-game/). Un ZIP que contiene una IPA se descomprime primero: tócalo en Archivos y luego importa la IPA.

**El juego se compiló sin los archivos del juego.** Toca **Elegir el romfs.img** en el mensaje y elige en Archivos el `romfs.img` que nxnative escribió con esta IPA: la instalación sigue con él. O ponlo junto a su IPA en tu carpeta de juegos y luego instala el juego desde allí.

**Un juego se cerró inesperadamente.** Se detuvo por un error, suyo o de nxnative: ábrelo de nuevo. Si vuelve a pasar, recompílalo con el último nxnative, en Cartouche para Mac ([Cuando nxnative mejora tus juegos](/es/mac/builder/#cuando-nxnative-mejora-tus-juegos)) o en Cartouche Cloud ([Compilar un juego](/es/cloud/#compilar-un-juego)): a menudo eso lo arregla. Si se sigue cerrando, envía a quien te ayuda el informe, con **Copiar el informe** en el mensaje, y el registro del juego, con **Compartir el registro** en su ficha.

**El juego se cierra al abrirse desde su última compilación.** Puede que lo cierre el nxnative con el que se compiló. En cuanto las partidas de los jugadores de Cartouche lo muestran, Cartouche para Mac dice **Se cierra al iniciarse** en el juego: recompílalo allí y luego actualízalo en tu iPhone. Mira [Cuando nxnative mejora tus juegos](/es/mac/builder/#cuando-nxnative-mejora-tus-juegos).

**El juego se cierra al abrirse, en un iPhone 15 o anterior.** nxnative necesita un chip gráfico que lea texturas BC. Cartouche para Mac compila tus juegos con nxnative-nobc para un iPhone así una vez emparejados: mira [Compilar para cada uno de tus iPhone](/es/mac/builder/#compilar-para-cada-uno-de-tus-iphone). En Cartouche Cloud, vuelve a enviar el juego para un iPhone 11 a 15 ([Compilar un juego](/es/cloud/#compilar-un-juego)).

**iOS cerró el juego.** Cerca de su límite de memoria detrás de la consola, el juego se abre entonces en lugar de Cartouche, con toda la memoria de Cartouche. La ficha del juego dice si cabe en tu iPhone. Si no, tu progreso se conserva hasta su último guardado.

**Un juego no tiene botón de inicio.** En la pantalla, el botón se oculta tras unos segundos: toca donde estaba, abajo en el centro. Si no vuelve, guarda la partida, cierra Cartouche desde el selector de app y vuelve a abrirlo. Un juego que se abre en lugar de Cartouche también tiene ese botón, pero **Volver a Cartouche** cierra entonces el juego: mira [Un juego que necesita más memoria](/es/iphone/playing/#un-juego-que-necesita-más-memoria).

**El juego no está firmado.** Vuelve a firmarlo abriéndolo una vez más; si sigue fallando, vuelve a instalarlo desde su IPA.

## Almacenamiento

**Un lugar está sin conexión.** No responde desde donde está el iPhone. En casa, comprueba su dirección y que el iPhone está en tu Wi-Fi o tu VPN. Fuera, activa Tailscale. Tus juegos funcionan como siempre, y tus partidas guardadas esperan.

![Un lugar que no responde](../../../../assets/screens/es-iphone-home-offline.webp)

**Tailscale está desactivado.** WireGuard o LocalDevVPN lo desactivó al conectarse, ya que iOS mantiene una sola VPN a la vez: abre Tailscale para volver a activarlo. Con LocalDevVPN, añade su acción **Connect** a la automatización nocturna.

**Google Drive pide volver a iniciar sesión.** Mientras tu proyecto de Google Cloud está en pruebas, Google cierra la sesión tras 7 días: **Volver a iniciar sesión en Google** en la página Almacenamiento.

**Cartouche no encuentra tu Mac.** En el Mac, abre Cartouche, con **Compartir con Cartouche en el iPhone** activado. En el iPhone, permite Cartouche en **Ajustes › Privacidad y seguridad › Red local**. Usa la misma Wi-Fi, o conecta el iPhone al Mac.

**El Mac no encuentra su carpeta de juegos.** Está en un disco que ya no está conectado al Mac, o en un NAS que el Mac ha perdido. Vuelve a conectar el disco. Un NAS vuelve solo cuando tu iPhone le pide tus juegos al Mac; si no, comprueba que está encendido y haz clic en **Volver a conectar el NAS** en la **Biblioteca** del Builder. Si has movido la carpeta, elígela de nuevo en Cartouche en el Mac, en **Ajustes › Carpetas**. Mientras tanto, tu biblioteca conserva sus juegos.

## Cartouche para Mac

**macOS no puede comprobar la app.** Solo la primera vez: **Ajustes del Sistema › Privacidad y seguridad**, y luego **Abrir igualmente** junto a Cartouche.

**Una compilación falla.** El error bajo el juego en **Compilaciones** dice qué hacer: liberar espacio en un disco lleno, volver a copiar desde tu consola archivos del juego dañados, elegir unas `prod.keys` más recientes, añadir una actualización que falta en tus dumps o actualizar Xcode desde **Herramientas de este Mac**. Un juego cuya compilación falló se vuelve a probar cuando cambian nxnative, sus archivos o tus `prod.keys`; **Compilar de nuevo** lo prueba ahora.

## ¿Sigues atascado?

Mira [Obtener ayuda](/es/help/support/).
