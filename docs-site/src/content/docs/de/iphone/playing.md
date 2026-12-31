---
title: Spielen
description: Wie ein Spiel hinter der Konsole von Cartouche läuft, die Home-Taste, Spielen auf einem Fernseher oder mit anderen, deine Musik oder dein Podcast, hochkant oder quer, Siri, und das Installieren und Aktualisieren deiner Spiele.
sidebar:
  order: 4
---

## Das Spiel wartet hinter der Konsole

**Spielen** startet das Spiel im Vollbild, mit eingeschaltetem Spielmodus: das Meiste aus Prozessor und Grafikchip des iPhones, und deine Controller mit der geringsten Latenz.

Die **Home**-Taste, unten auf dem Bildschirm des Spiels oder am Controller, holt die Konsole zurück, ohne das Spiel zu beenden. Das Spiel bleibt pausiert, wo du es gelassen hast:

- **Fortsetzen**, oder wieder die Home-Taste des Controllers, kehrt dorthin zurück;
- **Beenden** beendet es, sobald du es bestätigt hast: Der Fortschritt seit dem letzten Speichern des Spiels geht verloren;
- **Spielen** bei einem anderen Spiel fragt vorher, da nur ein Spiel gleichzeitig läuft.

![Ein Spiel, hinter der Konsole pausiert](../../../../assets/screens/de-iphone-home-paused.webp)

Einige Spiele schreiben deinen Spielstand erst, wenn sie sich schließen. Beendest du eines davon, gibt Cartouche ihm die Zeit dafür: Sein Bildschirm kommt zurück und sagt höchstens 15 Sekunden lang **Das Spiel speichert, bevor es sich schließt**. Nach 5 Sekunden beendet **Jetzt beenden** es, ohne zu warten. Dafür muss das Spiel seit dem 22. Dezember 2026 erstellt worden sein.

Die Home-Taste auf dem Bildschirm verschwindet nach ein paar Sekunden: Tippe auf die Stelle, an der sie war, unten in der Mitte, um sie zurückzuholen.

Ab iOS 27 kann iOS die Home-Taste des Controllers für Apples Spiele-App behalten, die sich dann über dem Spiel öffnet: Drücke stattdessen beide Sticks des Controllers gleichzeitig hinein und halte sie eine Sekunde. Eine Zeile erinnert beim Start des Spiels daran.

## Wenn der Controller getrennt wird

Wird der letzte Controller während eines Spiels getrennt, weil sein Akku leer ist oder seine Bluetooth-Verbindung abbricht, pausiert das Spiel 3 Sekunden später und die Konsole kommt zurück, die sagt, dass der Controller getrennt wurde. Verbinde ihn wieder, und das Spiel kommt von selbst zurück. **Fortsetzen** kehrt ohne Controller zum Spiel zurück, mit der Touch-Steuerung.

- Ein Spiel, das du nur auf dem Bildschirm spielst, ohne Controller, pausiert nie für einen.
- Ein Controller, der innerhalb der 3 Sekunden zurückkommt, pausiert nichts.
- **System › Während ein Spiel läuft › Pausieren, wenn der Controller getrennt wird** schaltet es aus.
- Ein Spiel, das an Cartouches Stelle startet, pausiert genauso, mit einem Bildschirm von Cartouche über dem Spiel statt der Konsole, der sagt, warum, und **Fortsetzen** anbietet. Wurde der Controller getrennt, während das iPhone gesperrt oder eine andere App geöffnet war, pausiert das Spiel 3 Sekunden, nachdem du zu ihm zurückkehrst.

## Ein Spiel, das mehr Arbeitsspeicher braucht

Ein Spiel, das mehr Arbeitsspeicher braucht, als es hinter der Konsole hat, startet stattdessen anstelle von Cartouche, mit dem ganzen Arbeitsspeicher von Cartouche: Seine Infoseite sagt es, unter **Spielen**. Die Konsole schließt sich, solange es läuft. Ein Spiel, dessen [**Mikrofon**](/de/iphone/game-settings/#mikrofon) eingeschaltet ist, startet auch dort: Hinter der Konsole lässt iOS kein Spiel dich hören.

Seine **Home**-Taste funktioniert auch dort, ebenso die des Controllers und beide Sticks, wenn du sie eine Sekunde lang hineindrückst. Das Spiel pausiert unter einem Bildschirm von Cartouche, der dir die Wahl lässt:

- **Fortsetzen**, oder wieder die Home-Taste des Controllers, kehrt zum Spiel zurück;
- **Zurück zu Cartouche** schließt das Spiel und öffnet dann Cartouche. Speichere vorher deinen Spielstand: Der Fortschritt seit dem letzten Speichern des Spiels geht verloren. Ein Spiel, das beim Schließen speichert, hat auch hier seine 15 Sekunden.

Stürzt ein Spiel dort ab oder geht ihm der Speicherplatz auf deinem iPhone aus, schließt sich Cartouche mit ihm. Cartouche sagt dir, warum, wenn du es wieder öffnest.

Wenn iOS ein Spiel nahe an seiner Speichergrenze hinter der Konsole schließt, sagt Cartouche es, und das Spiel startet von da an anstelle von Cartouche. Seine Infoseite hat dann **Erneut hinter Cartouche versuchen**, wenn es dort passen kann. **System › Während ein Spiel läuft › Cartouche hinter dem Spiel geöffnet lassen** schaltet die Konsole hinter dem Spiel für alle Spiele aus.

## Auf einem Fernseher

Verbinde das iPhone per Kabel mit einem Fernseher oder spiegle seinen Bildschirm per AirPlay auf ein Apple TV oder einen Fernseher mit AirPlay. Der Fernseher zeigt nur das Spiel, wie eine Konsole in ihrem Dock, und die Steuerung bleibt auf dem iPhone. Mit dem Fernseher bleibt das Spiel quer.

Es gibt keine Version für Apple TV: Das iPhone führt das Spiel aus und sendet es an den Fernseher.

## Mit anderen im selben WLAN

In einem Spiel mit lokalem Mehrspielermodus können mehrere iPhones, iPads und Macs zusammen spielen, jeder Spieler auf seinem eigenen Gerät:

1. Installiere auf jedem Gerät dasselbe Spiel mit demselben Update und verbinde alle mit demselben WLAN. Ein Gastnetz trennt seine Geräte oft voneinander.
2. Schalte auf jedem in den [Spieleinstellungen](/de/iphone/game-settings/) **Spielen im lokalen Netzwerk** ein, im Abschnitt **Steuerung**. iOS fragt, ob Cartouche Geräte in deinem lokalen Netzwerk finden darf, außer du hast schon geantwortet: Erlaube es.
3. Starte das Spiel auf jedem und öffne seinen eigenen Mehrspielermodus, den es lokale drahtlose Kommunikation oder LAN-Spiel nennen kann: Ein Spieler erstellt den Raum, die anderen treten ihm bei.

Wenn die anderen nicht erscheinen, erlaube Cartouche auf jedem iPhone und iPad unter **Einstellungen › Datenschutz & Sicherheit › Lokales Netzwerk**. Auf einem Mac fragt macOS beim ersten Mal für das Spiel selbst: Erlaube es auch dort. nxnative hat **Spielen im lokalen Netzwerk** seit dem 2. Dezember 2026 und hat es seitdem verbessert: Ein Spiel, dem es fehlt oder das die anderen nicht findet, kann neu gebaut besser laufen.

Das Spielen im lokalen Netzwerk geht innerhalb eines WLANs, nicht über das Internet, und nicht jedes Spiel kann es.

## Deine Musik oder dein Podcast

Ein Spiel hält beim Start die Musik oder den Podcast einer anderen App an. Damit sie unter dem Ton des Spiels weiterlaufen, schalte **System › Während ein Spiel läuft › Ton anderer Apps beibehalten** ein: Das gilt ab dem nächsten Start des Spiels. Das Spiel ist im Stummmodus weiterhin zu hören, wie bisher; ein Anruf oder Siri unterbricht beides, wie den Ton jeder App.

## Hochkant oder quer

Halte das iPhone oder das iPad hochkant, und ein seit dem 4. November 2026 erstelltes Spiel dreht sich mit, sein Bild über der Steuerung. Ein früher erstelltes Spiel wird quer gespielt: Auf dem iPhone bleibt es quer, und ein hochkant gehaltenes iPad bittet Cartouche dich zu drehen. **Ausrichtung**, in den [Spieleinstellungen](/de/iphone/game-settings/), hält ein Spiel quer oder hochkant.

## Siri und der Home-Bildschirm

Sag Siri *„Spiele Stardew Valley in Cartouche“* oder nutze **Spiel starten**, die Aktion von Cartouche in Kurzbefehle: Das Spiel startet, wie **Spielen** es startet. Ein Kurzbefehl davon auf dem Home-Bildschirm gibt dem Spiel ein eigenes Symbol. Die Infoseite jedes Spiels zeigt unter **Siri und Home-Bildschirm**, wie.

Dieselbe Seite zeigt, wie das Spiel startet, sobald sich dein Controller verbindet: eine Automation in Kurzbefehle, die der Controller als Bluetooth-Gerät auslöst und die **Spiel starten** ausführt. Jedes Mal, wenn sich der Controller verbindet und das iPhone entsperrt ist, öffnet sich Cartouche und startet das Spiel, auch aus einer anderen App. Joy-Con 2 und Pro Controller 2, die sich erst im Spiel koppeln, lösen sie nicht aus.

## Ein Spiel installieren und aktualisieren

Ein Spiel in deinem Spieleordner wird von seiner Infoseite oder vom Home-Bildschirm aus installiert, mit **Von … installieren** mit diesem Ort. Der Bildschirm zeigt, wie es kommt, per Kabel, über Tailscale oder per WLAN, und wie schnell, mit einem Tipp, wenn es schneller ginge.

![Ein Spiel wird aus dem Spieleordner installiert](../../../../assets/screens/de-iphone-installing.webp)

- Du kannst Cartouche währenddessen verlassen: Der Sperrbildschirm und die Dynamic Island zeigen in einer Live-Aktivität, wie weit es ist.
- **Stoppen**, unter dem Fortschritt, bricht es ab: Was schon kopiert ist, wird gelöscht, und ein Spiel, das du schon hattest, bleibt, wie es war.
- Eine abgebrochene Verbindung macht dort weiter, wo sie aufgehört hat, sobald das Netz zurück ist.
- Ein neuerer Build eines Spiels in deinem Spieleordner erscheint als **Aktualisieren**: Das Update behält deine Spielstände.
- Ein Spiel, das ohne seine Spieldateien erstellt wurde, wird mit der `romfs.img` neben seiner IPA im Spieleordner installiert.

Wenn etwas eine Installation oder einen Start stoppt, sagt Cartouche, warum und was zu tun ist, und **Bericht kopieren** unter dem Fehler gibt der Person, die dir hilft, was sie braucht. Siehe [Fehlerbehebung](/de/help/troubleshooting/).
