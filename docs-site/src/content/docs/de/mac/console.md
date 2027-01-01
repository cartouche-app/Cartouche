---
title: Die Konsole auf dem Mac
description: Die Konsole von Cartouche auf dem Mac, deine Spiele dort mit deinen neuesten Spielständen spielen, und derselbe Speicher wie auf deinem iPhone.
sidebar:
  order: 3
---

**Console**, oben im Fenster oder <kbd>⌘</kbd><kbd>1</kbd>, zeigt die Konsole von Cartouche, wie auf dem iPhone: deine für diesen Mac erstellten Spiele mit ihren Covern, das Spiel im Fokus mit **Spielen** und seine Infoseite daneben.

![Die Konsole von Cartouche auf dem Mac](../../../../assets/screens/de-mac-console.webp)

## Auf dem Mac spielen

**Spielen** startet das Spiel sofort, im Vollbild, mit dem Fenster von Cartouche dahinter, mit deinen neuesten Spielständen. <kbd>⌃</kbd><kbd>⌘</kbd><kbd>F</kbd> setzt es in ein Fenster. Wenn das Spiel endet, kommt Cartouche wieder nach vorn.

- **Einstellungen des Spiels** öffnet die Einstellungen des Spiels auf seiner Infoseite, wie auf dem iPhone, mit den eigenen des Mac: Anzeigemodus, Vollbild oder Fenster, und Controller.
- **Bewegung** in diesen Einstellungen sagt, wem das Spiel folgt, wenn du [mit Bewegung zielst oder kippst](/de/iphone/game-settings/#bewegung): **Automatisch**, deinem Controller, wenn er ein Gyroskop hat, **Der rechte Stick**, für einen ohne Gyroskop, oder **Aus**. Während du spielst, wechselt <kbd>⇧</kbd><kbd>⌘</kbd><kbd>G</kbd> im Fenster des Spiels den rechten Stick von der Kamera zur Bewegung und zurück.
- Das Spiel spricht die Sprache deines Mac, wenn es sie hat, bis du eine wählst.
- Ein Spiel, das dein NAS aufbewahrt und das noch nicht auf diesem Mac ist, erscheint auch: **Vom NAS installieren** installiert es, dann startet **Spielen** es. **Stoppen**, auf ihrer Karte, bricht eine Installation ab: Was schon kopiert ist, wird gelöscht, und die Version, die du schon auf diesem Mac hattest, bleibt spielbar. Das Menü neben **Meine Bibliothek** wählt **Alle**, **Installiert** (auf diesem Mac) oder **Nicht installiert**, wie auf dem iPhone.
- **Von diesem Mac entfernen** legt seine App in den Papierkorb; das Spiel bleibt in deinem Spieleordner.
- Wird der letzte Controller während eines Spiels getrennt, pausiert das Spiel 3 Sekunden später und Cartouche kommt wieder nach vorn und sagt es. Ein wieder verbundener Controller setzt das Spiel fort, wie **Fortsetzen** oder das Spiel, das du über das Dock nach vorn holst. **System › Während ein Spiel läuft** schaltet es aus.

Die Infoseite sagt auch, wie lange du das Spiel auf diesem Mac gespielt hast und ob es hier läuft.

## Deine Spielstände auf dem Mac

Der Mac hält die Spielstände der dort gespielten Spiele mit deinem Spielstandordner synchron, wie das iPhone: Die neueste Kopie kommt, bevor ein Spiel startet, und die Spielstände des Mac gehen ein paar Sekunden nach dem Speichern des Spiels. Wenn sich beide Seiten geändert haben, gewinnen die zuletzt geschriebenen Spielstände, und die anderen werden als Kopie behalten. Alle Profile des Spiels gehen mit, jedes mit dem Platz, den das Spiel ihm gemacht hat, und die Shader, die es vorbereitet hat, kommen wieder, wie auf dem iPhone. Die Infoseite zeigt sie, mit **Jetzt mit … synchronisieren** und **Kopie zurückspielen**, und holt einen Spielstand von deiner Konsole wie auf dem iPhone. **Kopie zurückspielen** zeigt unter **Auf diesem Mac** auch die Kopien, die jedes Spiel bei seinem Start von seinen Spielständen macht, um zum Start einer Sitzung zurückzukehren ([Deine Spielstände](/de/iphone/saves/)).

Ist dein Spielstandordner seit drei Tagen nicht mehr da, etwa weil dein NAS aus ist, sagt es die Startseite der Konsole und öffnet die Seite „Speicher“, die sagt, warum. Die Spielstände gehen, sobald er wieder da ist.

Die Kopie eines Spiels auf diesem Mac, das dein NAS aufbewahrt, bleibt aus Time Machine heraus: Sie kommt wieder vom NAS. Die Spielstände des Spiels kommen weiterhin hinein.

Ohne einen von dir gewählten Spielstandordner bewahrt Cartouche für Mac die Spielstände in seinem eigenen Ordner auf, nur auf diesem Mac: Nach deinem ersten Spiel schlägt dir die Startseite der Konsole vor, einen zu wählen, in iCloud Drive oder auf deinem NAS, und sein × entfernt den Vorschlag für immer.

## Mods

Die Infoseite eines Spiels hat **Mods** auch auf dem Mac, wie auf dem iPhone ([Die Infoseite eines Spiels](/de/iphone/game-sheet/#mods)): Füge einen Mod aus einem Ordner oder einem ZIP auf diesem Mac hinzu, schalte ihn ein oder aus und lege die Reihenfolge fest. Ein Mod, der auch den Code des Spiels ändert, mit einem `exefs`-Ordner voller Module, funktioniert auf dem Mac: Cartouche bereitet seinen Code beim Hinzufügen mit nxnative für den Build des Spiels auf diesem Mac vor, und erneut vor dem Start des Spiels, wenn es neu erstellt wurde. Unter dem Mod sagt die Infoseite, ob sein Code vorbereitet ist; konnte nxnative ihn nicht vorbereiten, bleibt der Mod außerhalb des Spiels, und die Infoseite sagt warum, mit **Erneut vorbereiten** und **Bericht kopieren**. Dafür muss der Builder nxnative eingerichtet haben. Ein Mod, der den eigenen Code des Spiels ersetzt, sein `main`, funktioniert nicht. Mit einem Spielstand-Ordner auf einer deiner Verbindungen folgen sie dir auf deine iPhones und iPads, in derselben Reihenfolge und jeder an oder aus wie hier, und ihre kommen hierher.

## Cheats

Die Infoseite eines Spiels hat **Cheats** auch auf dem Mac, wie auf dem iPhone ([Die Infoseite eines Spiels](/de/iphone/game-sheet/#cheats)): Füge die Cheat-Datei des Spiels von diesem Mac hinzu, als `.txt`, als Ordner oder als ZIP, und hake die Cheats an, die du willst. Auf dem Mac funktioniert auch ein Cheat, der den Code des Spiels ändert. Mit einem Spielstand-Ordner auf einer deiner Verbindungen folgen sie dir auf deine iPhones und iPads, angehakt wie hier: Ein Cheat, der den Code des Spiels ändert, bleibt dort aus und hier angehakt. Ein Cheat, der einmal wirkt, aus einer Datei, die `cheat_anchor.py` von nxnative gemacht hat, wirkt, während das Spiel läuft: Wähle in der Menüleiste des Spiels **Cheats › Show Cheats Window** (⇧⌘C), dann **Apply**.

Eine Cheat-Datei ist für eine Version des Spiels gemacht: Aus einer anderen Version neu erstellt, behält das Spiel seine Cheats unter **Andere Versionen des Spiels**, die nxnative nicht ausführt. Auf der Seite einer Version, die keine hat, lässt **Aus der Datei von Version … machen** `cheat_anchor.py` von nxnative diese Datei für die installierte Version machen, mit dem Code des Spiels beider Versionen, den Cartouche unter den Dateien des Spiels in deinem Dump-Ordner findet: sein Dump, sein ZIP oder sein NSP oder XCI mit deinem `prod.keys`. Das kann ein paar Minuten dauern. Deine Haken und die Werte, die du eingetippt hast, gehen mit, und ein Cheat, dessen Stelle in dieser Version nicht gefunden wird, steht unter **Nicht in dieser Version**. Mit einem Spielstand-Ordner folgt dir die neue Datei auf deine iPhones und iPads, die sie nicht machen können.

## Amiibo

Die Infoseite eines Spiels hat **Amiibo** auch auf dem Mac, wie auf dem iPhone ([Die Infoseite eines Spiels](/de/iphone/game-sheet/#amiibo)): Füge die `.bin`-Dateien deiner eigenen Figuren von diesem Mac hinzu und wähle das, das das Spiel beim Start auf seinem Lesegerät findet, oder lege, während es läuft, eines von der Konsole aus auf sein Lesegerät, wie es das Amiibo-Menü des Spielfensters tut. Mit einem Spielstand-Ordner folgen dir deine Amiibo und das Amiibo, mit dem jedes Spiel startet, zwischen diesem Mac und deinen iPhones und iPads; ohne Ordner bleiben sie auf diesem Mac.

## Album

Die Infoseite eines Spiels zeigt sein **Album** auch auf dem Mac, wie auf dem iPhone ([Die Infoseite eines Spiels](/de/iphone/game-sheet/#album)): die Bilder, die das Spiel aus seinem Fotomodus gesichert hat und die nxnative im Ordner Bilder dieses Mac aufbewahrt, unter `nxnative`, in einem Ordner für jedes Spiel. **In Fotos sichern**, **Teilen** und **Im Finder zeigen** für jedes Bild oder für alle; **Löschen** legt ein Bild in den Papierkorb.

## System

**System** im Dock der Konsole öffnet die Seite „System“ des iPhones mit den eigenen Abschnitten dieses Mac:

- **Dein erstes Spiel:** die Anleitung, in den drei Schritten dieses Mac: der Einrichtungsassistent, ein für diesen Mac erstelltes Spiel und dieses Spiel gespielt.
- **Speicher:** deine Verbindungen, dieselben wie die deiner gekoppelten iPhones, und die Spiele- und Spielstandordner des Mac ([weiter unten](#derselbe-speicher-wie-auf-deinem-iphone)).
- **Builder öffnen**, mit seinen Einstellungen.
- **Während ein Spiel läuft:** **Pausieren, wenn der Controller getrennt wird** ([oben](#auf-dem-mac-spielen)).
- **Dateien deiner Konsole:** die Mii-Köpfe und deine Miis, einmal von deiner Konsole hinzugefügt wie auf dem iPhone ([Die Seite „System“](/de/iphone/system/#die-dateien-deiner-konsole)), im eigenen Ordner von nxnative auf diesem Mac, den jedes Spiel liest.
- **Dieser Mac:** sein Modell, sein Chip und sein macOS, und ob sein Grafikchip hat, was nxnative braucht.
- **Updates:** die von Cartouche für Mac, mit **Nach Update suchen** und **Updates selbst installieren**.
- **Spielmessungen**, **Lizenzen** und **Problem melden**, wie auf dem iPhone.

## Derselbe Speicher wie auf deinem iPhone

Deine gekoppelten iPhones und der Mac behalten dieselben Verbindungen zu deinem Speicher, Passwörter eingeschlossen: Ein freigegebener Ordner, ein S3-Bucket, ein FTP- oder SFTP-Server oder dein Google Drive, auf einem hinzugefügt, kommt beim anderen an. Den Spieleordner und den Spielstandordner, die du auf einem davon wählst, behalten beide.

![Die Seite „Speicher“ der Konsole auf dem Mac](../../../../assets/screens/de-mac-console-storage.webp)

Wenn der auf dem iPhone gewählte Spieleordner auf einer deiner Verbindungen liegt, sendet der Builder ihm jedes Spiel, das er erstellt, eines nach dem anderen, damit dein iPhone sie findet, auch wenn der Mac schläft.
