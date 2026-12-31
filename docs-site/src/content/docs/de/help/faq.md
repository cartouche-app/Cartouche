---
title: Fragen
description: Die Fragen, die zu Cartouche, Cartouche für Mac und Cartouche Cloud gestellt werden.
sidebar:
  order: 2
---

## Ist Cartouche kostenlos?

Ja. Es ist freie Software unter der AGPL-3.0 und funktioniert mit einem kostenlosen Apple Account. Nur Cartouche Cloud, das deine Spiele erstellt, wenn du keinen Mac hast, ist kostenpflichtig, pro erfolgreichem Build.

## Brauche ich einen Computer?

Nicht mit SideStore: [Füge ihm die Quelle von Cartouche hinzu](/de/start/sidestore/). Sonst einmal, um Cartouche von einem Mac oder Windows-PC aus zu installieren. Danach erneuert und aktualisiert es sich vom iPhone oder iPad aus. Zum Erstellen deiner Spiele braucht es einen Mac mit Apple silicon, mit Cartouche für Mac, oder einen Computer und Cartouche Cloud.

## Welche Spiele laufen?

Die, die nxnative nativ ausführt. In Cartouche listet **Alle Spiele** jedes Spiel mit einem Profil in nxnative, und seine Infoseite sagt, ob es auf deinem iPhone oder iPad läuft; der Filter **Auf Mac** zeigt die, die nxnative auf dem Mac ausführt.

## Kommt Cartouche mit diesen Spielen?

Nein. Cartouche stellt kein Spiel, keinen Schlüssel und keine Firmware bereit: Du erstellst deine eigenen aus deinen eigenen Kopien. Es zeigt ihre offiziellen Cover, die von IGDB kommen. Siehe [Keine Spiele enthalten](/de/about/legal/).

## Wie erstelle ich meine Spiele?

Mit [Cartouche für Mac](/de/mac/install/), auf einem Mac mit Apple silicon: Zeig ihm den Ordner deiner Kopien und deinen Spieleordner, und es installiert, was es braucht, erstellt jedes Spiel mit nxnative und erstellt es neu, wenn nxnative es verbessert. Ohne Mac erstellt [Cartouche Cloud](/de/cloud/) sie für dich.

## Kann ich Updates und DLCs eines Spiels hinzufügen?

Ja. Mit Cartouche für Mac legst du sie mit dem Spiel in deinen Dump-Ordner: Der Builder erstellt sie mit ihm und erstellt das Spiel neu, wenn du ein neues hinzufügst. Mit Cartouche Cloud sendest du sie mit dem Basisspiel. Siehe [Updates und DLCs](/de/mac/builder/#updates-und-dlcs) auf dem Mac und [bei Cartouche Cloud](/de/cloud/#updates-und-dlcs).

## Funktioniert Cartouche auf dem iPad und auf einem Mac?

Auf einem iPad mit M1-Chip oder neuer ist es dieselbe App wie auf dem iPhone ([Auf dem iPad](/de/iphone/ipad/)). Auf einem Mac mit Apple silicon erstellt Cartouche für Mac jedes deiner Spiele auch für den Mac und spielt es dort, mit denselben Spielständen und denselben Verbindungen wie dein iPhone und iPad.

## Zählen meine Spiele zu den drei Apps eines kostenlosen Accounts?

Nein. Deine Spiele laufen in Cartouche, der einzigen App von dir, die sie brauchen.

## Kann ich auf meinem Fernseher spielen?

Ja: Verbinde das iPhone per Kabel mit dem Fernseher oder spiegle seinen Bildschirm per AirPlay. Der Fernseher zeigt nur das Spiel, und die Steuerung bleibt auf dem iPhone. Es gibt keine Version für Apple TV.

## Kann ich mit anderen spielen?

Ja, in einem Spiel mit lokalem Mehrspielermodus: jeder Spieler auf seinem eigenen iPhone, iPad oder Mac, im selben WLAN, mit eingeschaltetem **Spielen im lokalen Netzwerk** in den Spieleinstellungen ([so geht es](/de/iphone/playing/#mit-anderen-im-selben-wlan)). Nicht über das Internet.

## Welche Controller funktionieren?

Die Controller, die iOS unterstützt, per Bluetooth oder Kabel: Jeder Bildschirm von Cartouche und deine Spiele nehmen sie an. Touch funktioniert auch überall.

## Kann ich mein eigenes Signaturzertifikat verwenden?

Ja, von einem Computer aus, mit dem Cartouche-Installer: siehe [Dein eigenes Zertifikat](/de/installer/own-certificate/). Eine Kopie von Cartouche, die von einer anderen App auf dem iPhone signiert wurde, startet kein Spiel, außer der aus der Quelle von Cartouche für SideStore.

## Was behält Cartouche Cloud von meinen Spielen?

Deine Kopie, während sie erstellt wird: Sie wird gelöscht, sobald das Spiel erstellt ist, und spätestens zwei Tage nach dem Senden. Das erstellte Spiel bleibt zwei Tage, nur für deinen Account. Deine Schlüssel erreichen es nie. Siehe [Cartouche Cloud](/de/cloud/#was-es-aufbewahrt).

## Sendet Cartouche Daten?

Messungen deiner Spielsitzungen, etwa Bildrate und Arbeitsspeicher, und auf dem Mac seiner Builds, damit Spiele besser laufen; nie deine Dateien, Spielstände oder Accounts. Du kannst sie unter **System › Spielmessungen** ausschalten, auf dem iPhone wie auf dem Mac. Siehe [Datenschutz](/de/about/privacy/).

## Wie entferne ich Cartouche?

**Von einem iPhone oder iPad** löschst du es wie jede andere App. Seine Spiele gehen mit und auch ihre Spielstände, außer denen in deinem Spielstandordner. Öffne vorher [**System › Cartouche zurücksetzen**](/de/iphone/system/#cartouche-zurücksetzen): Es nennt die Spielstände, die nicht darin sind, und kann sie dorthin senden. Danach löscht es deine Spiele und mit ihnen, was iOS von einer gelöschten App behält: deine Apple-ID und die Passwörter deines Speichers. Um Cartouche zu reparieren oder zu aktualisieren, lösche es nicht: Installiere es mit demselben Apple Account über die vorhandene App, und deine Spiele und Spielstände bleiben.

**Von einem Mac:** Schalte in den Einstellungen **Fälliges jede Nacht erstellen** aus, beende Cartouche und lege es in den Papierkorb. Wähle dann im Finder **Gehe zu › Gehe zum Ordner**, gib `~/Library/Application Support/Cartouche Builder` ein und lege auch diesen Ordner in den Papierkorb: Er enthält nxnative, die Build-Ordner deiner Spiele, die den meisten Platz brauchen, und die Passwörter deines Speichers. Hast du nie einen Spielstandordner gewählt, enthält sein Ordner `Saves` deine Spielstände: Lege ihn vorher an einen anderen Ort. Deine Dumps, dein Spieleordner und die Apps der Spiele auf diesem Mac bleiben.

## Welche Sprachen spricht Cartouche?

Deutsch, Englisch, Französisch und Spanisch: Cartouche folgt der Sprache deines iPhones, iPads oder Mac, wie der Installer. Diese Dokumentation auch.
