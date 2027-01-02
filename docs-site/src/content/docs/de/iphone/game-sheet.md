---
title: Die Infoseite eines Spiels
description: Was dir die Infoseite eines Spiels sagt, wie sie dein iPhone prüft, und alles, was du damit mit deinem Spiel tun kannst.
sidebar:
  order: 2
---

Jedes Spiel hat eine Infoseite: **Details** auf dem Home-Bildschirm oder <kbd>X</kbd> auf einem Controller. Sie sagt, ob das Spiel auf deinem iPhone oder iPad läuft, und sammelt alles, was du damit tun kannst.

![Die Infoseite eines Spiels](../../../../assets/screens/de-iphone-sheet-mine.webp)

## Oben

- **Spielen** und **Spieleinstellungen** für dein eigenes Spiel; **Fortsetzen**, **Spieleinstellungen** und **Beenden**, während es [hinter der Konsole pausiert](/de/iphone/playing/).
- **Installieren** aus deinem Spieleordner für ein Spiel, das dort liegt und noch nicht installiert ist, oder **Meine Kopie importieren** für ein Spiel, das du nicht hast.
- **Aktualisieren** aus deinem Spieleordner, wenn er einen neueren Build hat, mit dem installierten und dem neueren Build.
- Unter **Spielen** sagt eine Zeile bei einem Spiel, das [mehr Arbeitsspeicher braucht, als es hinter der Konsole hat](/de/iphone/playing/#ein-spiel-das-mehr-arbeitsspeicher-braucht) oder dessen [**Mikrofon**](/de/iphone/game-settings/#mikrofon) eingeschaltet ist, dass es anstelle von Cartouche startet und dass die Rückkehr zu Cartouche es schließt.

## Was sie dir sagt

- **Die Beschreibung**, deine oder die von IGDB. Das iPhone übersetzt sie in die Sprache von Cartouche, mit **Original anzeigen** daneben.
- **Spielzeit und Größe:** wie lange du gespielt hast, wie oft und wann zuletzt; der Platz, den das Spiel und seine Daten auf diesem iPhone belegen, und die Größe seiner IPA in deinem Spieleordner.
- **Was das Spiel braucht** gegenüber dem, was dieses iPhone hat: Arbeitsspeicher, iOS-Version und Grafikchip. Ist alles da, wird es zu einer Zeile, *Dieses iPhone hat, was es braucht*.
- **Ergebnisse der Tester**, die deines Modells zuerst: wie das Spiel dort läuft, nach den Messungen anderer Spieler. Ihre Notizen werden auch übersetzt.
- **Technische Details:** die empfohlenen Einstellungen, was nxnative über das Spiel sagt, und der installierte Build.

Auf einem iPhone, dessen Grafikchip keine BC-Texturen liest (iPhone 15 und älter), läuft ein Spiel, sobald es dafür erstellt ist, mit nxnative-nobc ([iPhone 11 bis 15](/de/start/requirements/#iphone-11-bis-15)). Die Infoseite eines Spiels, von dem du keine Kopie hast, sagt, wie dieser Build dort laufen würde und wer ihn erstellt. Eine so erstellte Kopie sagt *Texturen vom Build dieses Spiels für diese GPU umgewandelt*; jede andere stoppt vor ihrem ersten Bild, und ihre Infoseite sagt es.

## Was du tun kannst

- **[Spieleinstellungen](/de/iphone/game-settings/):** Bildrate, Renderskalierung, Handheld oder Dock, Sprache des Spiels und mehr.
- **[Spielstände](/de/iphone/saves/):** wo sie aufbewahrt werden, eine ältere Kopie zurückspielen oder einen Spielstand von deiner Konsole holen.
- **[Mods](#mods):** Dateien, die Texturen, Texte, Musik oder Level des Spiels ändern, eingeschaltet in der Reihenfolge, die du wählst.
- **[Cheats](#cheats):** die Cheat-Datei von Atmosphère für das Spiel, mit den Cheats angehakt, die du willst.
- **[Amiibo](#amiibo):** eines deiner Amiibo, aus den `.bin`-Dateien deiner eigenen Figuren, beim Start auf dem Lesegerät des Spiels, oder während es läuft.
- **[Album](#album):** die Bilder, die das Spiel aus seinem Fotomodus gesichert hat, zum Behalten in Fotos oder zum Teilen.
- **Infos des Spiels bearbeiten:** Gib deinem Spiel einen eigenen Namen, eine Plattform, ein Genre, eine Beschreibung und ein Cover, aus Fotos oder „Dateien“. Sie bleiben auf diesem iPhone. **Zu den Infos von Cartouche zurück** macht sie rückgängig. Ein Spiel außerhalb der Liste von nxnative, etwa mit einem Fork erstellt, findet sein Cover und sein Genre auf IGDB über seinen Namen.
- **Siri und Home-Bildschirm:** was du Siri sagst, *„Spiele Stardew Valley in Cartouche“*, wie du dem Spiel mit der Kurzbefehle-Aktion **Spiel starten** ein eigenes Symbol auf dem Home-Bildschirm gibst, und wie es startet, sobald sich dein Controller verbindet.
- **Protokoll teilen:** das Protokoll des Spiels, für die Person, die dir hilft, per Nachrichten, Mail oder AirDrop, oder **An Cartouche senden**, das vorher deine Pfade, Adressen und Namen entfernt. Um es an Cartouche zu senden, tippe auf das, was nicht stimmt: **Absturz**, **Einfrieren oder endloses Laden**, **Bild**, **Ton**, **Zu langsam** oder **Alles in Ordnung**. Passt nichts davon, schreib es auf. Du siehst, was gesendet wird, bevor es gesendet wird.
- **Builds auf** deinem Mac: Mit einem gekoppelten Mac, wie weit der Build des Spiels dort ist, und eine Taste, um ihn zu starten oder zu stoppen. Siehe [Dein iPhone und dein Mac](/de/mac/iphone/).
- **Nach … kopieren** in deinen Spieleordner und **Deinstallieren**, das fragt, ob seine Spielstände bleiben.

<div class="screens">

![Infos des Spiels bearbeiten](../../../../assets/screens/de-iphone-game-info.webp)

![Siri und Home-Bildschirm](../../../../assets/screens/de-iphone-game-shortcuts.webp)

![Das Protokoll eines Spiels, bereit zum Teilen](../../../../assets/screens/de-iphone-gamelog.webp)

</div>

## Mods

Ein Mod ändert Texturen, Texte, Musik oder Level eines Spiels: Das Spiel liest seine Dateien statt der eigenen. **Mods** auf der Infoseite sagt, wie viele aktiv sind. **Mod hinzufügen** holt einen aus Dateien, als Ordner oder als ZIP, so wie Mods weitergegeben werden: Cartouche behält seinen `romfs`-Ordner, wo immer er darin liegt. Enthält deine Auswahl mehrere Mods, kommen alle, ausgeschaltet.

- Schalte jeden Mod ein oder aus. Ändern zwei dieselbe Datei, gewinnt der weiter oben: **Nach oben** und **Nach unten** legen die Reihenfolge fest. Bis zu 16 können gleichzeitig aktiv sein.
- Änderungen gelten ab dem nächsten Start des Spiels. Beende das Spiel vorher, wenn es hinter der Konsole pausiert.
- Ein Mod, der mit einer anderen Version des Spiels hinzugefügt wurde, sagt es: Ein Mod für eine Version funktioniert vielleicht nicht mit einer anderen.
- Ein Mod, der auch den Code des Spiels ändert, mit einem `exefs`-Ordner, kann auf einem iPhone oder iPad nicht funktionieren: iOS führt nur Code aus, der mit dem Spiel signiert ist. Cartouche sagt es und lässt ihn weg. Cartouche auf dem Mac nimmt ihn an ([Die Konsole auf dem Mac](/de/mac/console/)); einer, der über deinen Spielstand-Ordner von deinem Mac kommt, bleibt hier aus.
- Mit einem Spielstand-Ordner, gewählt unter **System › Speicher**, folgen dir deine Mods auf deine anderen iPhones, iPads und Macs, in derselben Reihenfolge, jeder an oder aus wie hier: Sie gehen mit den Spielständen des Spiels und kommen, wenn du das Spiel installierst und bevor du spielst. Ein hier gelöschter Mod verschwindet auch von deinen anderen Geräten. Ohne Ordner bleiben sie auf diesem iPhone. **Löschen** entfernt einen Mod und seine Dateien.

Cartouche lädt keinen Mod herunter: Du bringst deine eigenen mit.

## Cheats

Ein Cheat ändert Werte im Speicher des Spiels, während es läuft: Leben, Geld, Gegenstände. Cartouche liest die Cheat-Dateien von Atmosphère, die Textdateien, die für eine Switch geteilt werden, jede nach dem Build des Spiels benannt, für den sie gemacht ist, etwa `0123456789ABCDEF.txt`. **Cheats** auf der Infoseite sagt, wie viele angehakt sind. **Cheats hinzufügen** holt die Datei des Spiels aus Dateien, als `.txt`, oder einen Ordner oder ein ZIP, das sie enthält, an seiner Wurzel oder unter `atmosphere/contents/<title ID>/cheats/`, wie auf der microSD-Karte einer Switch.

- Hake die Cheats an, die du willst. Der Master-Code einer Datei ist immer an: Die anderen Cheats brauchen ihn vielleicht. Eine Datei mit Abschnitten zeigt die Cheats jedes Abschnitts unter seinem Namen.
- Eine Datei, die `scripts/cheat_anchor.py` von nxnative für die installierte Version gemacht hat, sagt mehr, in der `<build>.meta.tsv`, die es daneben schreibt und die **Cheats hinzufügen** mit der `.txt` holt: die Notiz eines Cheats, unter seinem Namen; ein An-und-aus-Paar, als ein Cheat zum Anhaken; ein Wert, den du unter seinem Cheat eintippst, innerhalb seiner Grenzen, ab dem nächsten Start des Spiels, oder der der Datei, wenn du ihn leer lässt; und ein Cheat, der einmal wirkt, während das Spiel läuft, über das Cheats-Fenster von nxnative auf einem Mac, den ein iPhone nicht anwenden kann. Die Cheats, die es für diese Version weggelassen hat, stehen unter **Nicht in dieser Version**.
- Angehakte Cheats gelten ab dem nächsten Start des Spiels. Beende das Spiel vorher, wenn es hinter der Konsole pausiert. Ein Cheat kann ein Spiel seltsam reagieren lassen: Dann nimm seinen Haken weg, oder **Alle Haken entfernen**.
- Eine Cheat-Datei ist für eine Version des Spiels gemacht: Die Infoseite listet die Cheats der installierten Version und hält die Dateien anderer Versionen getrennt, die nur mit ihrer funktionieren. Eine `.txt`, deren Name ihre Version nicht sagt, gilt für die installierte Version. Hat die installierte Version keine, macht Cartouche auf deinem Mac sie aus der Datei einer anderen Version, mit `cheat_anchor.py` von nxnative, das auf einem iPhone nicht laufen kann, und sie kommt über deinen Spielstand-Ordner hierher ([Die Konsole auf dem Mac](/de/mac/console/#cheats)).
- Auf einem iPhone oder iPad funktionieren nur Cheats, die die Daten des Spiels ändern: Einer, der seinen Code ändert, bleibt aus, denn iOS führt nur Code aus, der mit dem Spiel signiert ist. Ein Cheat mit einem Befehl, den nxnative nicht ausführt, oder einer Zeile, die kein Code ist, bleibt auch aus und sagt, warum.
- Mit einem Spielstand-Ordner folgen dir deine Cheats auf deine anderen Geräte, angehakt wie hier. Ein Cheat, der den Code des Spiels ändert und auf deinem Mac angehakt ist, bleibt auf diesem iPhone aus und für deinen Mac angehakt. Ohne Spielstand-Ordner bleiben sie auf diesem iPhone. **Diese Cheats löschen** entfernt die Datei, hier und auf deinen anderen Geräten.

Cartouche lädt keinen Cheat herunter: Du bringst deine eigenen mit.

## Amiibo

Ein Amiibo ist eine Figur, die ein Spiel liest, um etwas freizuschalten: ein Kostüm, einen Gegenstand, eine Figur. Cartouche liest die `.bin`-Dateien, die aus deinen eigenen Figuren ausgelesen wurden, die Kopie des Chips der Figur, 520 bis 572 Byte. **Amiibo** auf der Infoseite sagt, mit welchem das Spiel startet. **Amiibo hinzufügen** holt eine oder mehrere Dateien aus Dateien, oder einen Ordner davon: Du fügst sie einmal hinzu, und jedes Spiel kann eines wählen.

- Wähle das Amiibo, mit dem das Spiel startet, oder **Kein Amiibo**. Das Spiel findet es, wenn es nach seinem Start zum ersten Mal eines sucht, einmal pro Sitzung, wie eine auf den Controller gelegte und wieder abgenommene Figur.
- Die Wahl gilt ab dem nächsten Start des Spiels. Während das Spiel hinter der Konsole pausiert, legt **Auflegen** sofort ein Amiibo auf sein Lesegerät, für den Moment, in dem das Spiel danach fragt; lege es jedes Mal erneut auf, wenn das Spiel fragt. **Vom Lesegerät nehmen** leert es. Ein Spiel, das gestartet wurde, bevor du dein erstes Amiibo hinzugefügt hast, muss dafür neu gestartet werden.
- Was die Figur selbst speichert, kommt nicht mit: ihr Spitzname, ihr Mii und ihr Fortschritt. Das Spiel sieht sie neu und behält, was es für sie speichert, auf diesem iPhone.
- Eine Datei, die nicht die eines Amiibo ist oder nicht seine Größe hat, bleibt draußen, und Cartouche sagt, warum.
- Ein Spiel, das vor dem 30. November 2026 erstellt wurde, liest keine Amiibo: Erstelle es neu.
- Mit einem Spielstand-Ordner, gewählt unter **System › Speicher**, folgen dir deine Amiibo auf deine anderen iPhones, iPads und Macs, ebenso das Amiibo, mit dem jedes Spiel startet: Sie kommen, wenn du ein Spiel installierst und bevor du spielst. Ein hier entferntes Amiibo verschwindet auch von deinen anderen Geräten, und zwei Amiibo mit demselben Namen, auf zwei Geräten hinzugefügt, bleiben beide, eines mit einer Nummer nach seinem Namen. Ohne Spielstand-Ordner bleiben sie auf diesem iPhone. **Entfernen** löscht eines, für alle deine Spiele.

Cartouche gibt keine Amiibo-Datei heraus: Du bringst deine eigenen mit.

## Album

Ein Spiel mit Fotomodus oder eigener Kamera sichert seine Bilder in seinem Album, wie auf einer Konsole. Ab seinem ersten Bild zeigt die Infoseite die neuesten in einer Reihe; **Album** öffnet sie alle, die neuesten zuerst, und ein Bild groß, das nächste ein Wischen entfernt.

- **In Fotos sichern** behält ein Bild in deiner Mediathek, mit dem Datum, an dem das Spiel es gesichert hat; **Alle in Fotos sichern** behält sie alle. Beim ersten Mal fragt iOS, ob Cartouche zu Fotos hinzufügen darf: Es fügt nur Bilder hinzu und liest deine Mediathek nie.
- **Teilen** schickt ein Bild per Nachrichten, Mail oder AirDrop oder an eine andere App; **Alle teilen** schickt sie alle.
- **Löschen** entfernt ein Bild von diesem iPhone, nach einer Rückfrage. Eine in Fotos gesicherte Kopie bleibt dort.
- Die Bilder liegen bei den Spielständen des Spiels auf diesem iPhone und werden mit ihnen gelöscht: Sichere sie in Fotos, um sie zu behalten.

Ein Spiel, das mit einem nxnative von vor dem 23. November 2026 gebaut wurde, sichert kein Bild: **Sichern** in seinem Fotomodus schlägt fehl. Baue es mit einem neueren nxnative neu, um sie zu sichern.

## Spiele außerhalb der Liste von nxnative

Ein Spiel, für das Cartouche keine Infoseite hat, erscheint trotzdem, als *Noch keine Infoseite*, und startet: Cartouche kann nur nicht prüfen, was es braucht. Sein Cover kommt von IGDB über seine Title-ID oder seinen Namen.
