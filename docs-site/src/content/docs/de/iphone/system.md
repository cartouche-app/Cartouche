---
title: Die Seite „System“
description: Die Signatur von Cartouche und wie sie sich erneuert, die Prüfung deiner Installation, die nächtliche Automation, Updates, Arbeitsspeicher, die Dateien deiner Konsole, Spielmessungen, ein Problem melden, andere Apps und Cartouche zurücksetzen.
sidebar:
  order: 7
---

**System**, im Dock der Konsole oder mit der Taste <kbd>Menu</kbd> des Controllers, öffnet sich über der Konsole. **Fertig**, oder wieder <kbd>Menu</kbd>, schließt es.

![Die Seite „System“](../../../../assets/screens/de-iphone-system.webp)

## Einrichtung und Signatur

**Einrichtung** zeigt die Einrichtungsschritte von Cartouche, abgehakt, sobald sie erledigt sind. **Signatur** sagt, wann die Signatur von Cartouche abläuft, und die verbleibenden Tage.

![Die Signatur und ihre automatische Erneuerung](../../../../assets/screens/de-iphone-system-signature.webp)

Ein kostenloser Apple Account signiert Apps für sieben Tage. Der integrierte SideStore erneuert Cartouche selbst, über WireGuard, mit dem Tunnel, den seine Einrichtung hinzugefügt hat, oder über LocalDevVPN, das Cartouche verbindet, wenn es schon auf dem iPhone ist:

- jedes Mal, wenn du Cartouche in den letzten 3 Tagen seiner Signatur öffnest;
- wenn du auf **Jetzt erneuern** tippst, ohne Cartouche zu verlassen;
- jede Nacht, mit der Kurzbefehle-Automation [weiter unten](#jede-nacht-erneuern).

Mit eingeschalteten **Ablaufhinweisen** warnt dich Cartouche 24 Stunden und 6 Stunden, bevor es abläuft. Ist es abgelaufen, öffnet sich Cartouche nicht mehr: Installiere es mit dem [Cartouche-Installer](/de/installer/) erneut, über diese Kopie, was deine Spiele und Spielstände behält.

Apple-Sitzung abgelaufen? Cartouche meldet sich selbst erneut an oder bittet dich darum, mit **Erneut anmelden**.

## Installation prüfen

**Installation prüfen**, unter **Einrichtung**, geht alles durch, was Cartouche auf diesem iPhone braucht, von seiner Signatur bis zu seinen Updates: die Kopplungsdatei, den Apple Account, den Tunnel, das erhöhte Speicherlimit, deine Spieleordner und den freien Speicher. Was nicht stimmt, steht zuerst, mit einer Taste, die es in Ordnung bringt, etwa **Einrichtung öffnen**, **WireGuard einrichten** oder **Cartouche-Installer holen**. Ziehe die Seite nach unten, um erneut zu prüfen.

![Installation prüfen, der Tunnel von WireGuard noch einzurichten](../../../../assets/screens/de-iphone-check.webp)

**Bericht kopieren**, ganz unten, sagt, wie es um jeden Punkt steht, nie deinen Apple Account, eine Adresse oder einen Namen: Füge ihn in deine Nachricht ein, wenn du [um Hilfe bittest](/de/help/support/).

## Jede Nacht erneuern

Eine Automation in Kurzbefehle erneuert Cartouche jede Nacht, auch wenn es geschlossen bleibt. iOS lässt keine App sie für dich erstellen, also erstellst du sie einmal:

1. Öffne in Kurzbefehle **Automation** und tippe auf **+**.
2. Wähle **Tageszeit**: zum Beispiel 4:00 Uhr, eine Zeit, zu der das iPhone lädt und online ist, täglich. Wähle **Sofort ausführen** und tippe auf **Weiter**.
3. Tippe auf **Neue leere Automation**. WireGuard braucht keine Aktion: Mit aktiviertem **WLAN** unter **Aktivierung auf Wunsch** im Tunnel von Cartouche ist es verbunden, sobald das iPhone im WLAN ist. Mit LocalDevVPN füge zuerst die Aktion **Enable LocalDevVPN** hinzu: Sie verbindet LocalDevVPN, ohne es zu öffnen.
4. Füge dann **Refresh All Apps** hinzu, aus den Aktionen von Cartouche und nicht von LiveContainer, und tippe auf **Fertig**.
5. Tippe zurück in Cartouche auf **Ich habe die Automation erstellt**.

![Die Automation, wie Kurzbefehle sie zeigt](../../../../assets/screens/de-iphone-nightly-renewal.webp)

Cartouche verfolgt jeden Lauf: **Jede Nacht erneuern** auf der Seite „System“ sagt, ob sie noch zu erstellen, erstellt, aktiv oder fehlgeschlagen ist und warum, und was zu beheben ist.

:::tip[Mit Tailscale]
iOS hält nur ein VPN gleichzeitig: Solange Tailscale eingeschaltet ist, ist WireGuard aus, und die Automation kann Cartouche nicht erneuern. Lass Tailscale nachts ausgeschaltet. LocalDevVPN schaltet Tailscale beim Verbinden aus: Mit ihm füge die Aktion **Connect** von Tailscale als letzte zur Automation hinzu, und es schaltet sich von selbst wieder ein.
:::

## Updates

Cartouche bietet seine neuen Versionen über der Konsole an und installiert sie selbst über WireGuard oder LocalDevVPN, ohne Computer. Danach schließt es sich: Öffne es wieder. Deine Spiele, ihre Spielstände und die Einstellungen von Cartouche bleiben.

Bricht ein Update ab, weil WireGuard oder LocalDevVPN nicht verbunden war, sagt es seine Karte und führt zum Tunnel: Verbinde ihn, und Cartouche startet das Update von selbst neu.

Nach einem Update öffnet sich Cartouche mit **Neuigkeiten**, in deiner Sprache. **System › Updates** hat auch **Nach Update suchen** und die **Neuigkeiten** der letzten Versionen.

![Neuigkeiten, nach einem Update](../../../../assets/screens/de-iphone-whats-new.webp)

## Arbeitsspeicher

Cartouche bekommt das **erhöhte Speicherlimit**, auch mit einem kostenlosen Apple Account. **Arbeitsspeicher** zeigt die Grenze, die iOS Cartouche hier gibt, die, die es dem letzten Spiel hinter der Konsole gab, und ob das erhöhte Speicherlimit aktiv ist. **Während ein Spiel läuft** enthält **Cartouche hinter dem Spiel geöffnet lassen** ([Spielen](/de/iphone/playing/#ein-spiel-das-mehr-arbeitsspeicher-braucht)), **Pausieren, wenn der Controller getrennt wird** ([Spielen](/de/iphone/playing/#wenn-der-controller-getrennt-wird)) und **Ton anderer Apps beibehalten**, das deine Musik oder deinen Podcast unter dem Ton des Spiels weiterlaufen lässt ([Spielen](/de/iphone/playing/#deine-musik-oder-dein-podcast)).

## Die Dateien deiner Konsole

Mii-Köpfe und die Miis, die du erstellt hast, kommen von deiner eigenen Konsole: Cartouche hat sie nicht, und ohne sie haben die Miis eines Spiels keinen Kopf. **System › Dateien deiner Konsole** fügt sie einmal hinzu, und jedes Spiel findet sie bei seinem nächsten Start:

- **Die Mii-Köpfe:** der Ordner der Systemdaten `0100000000000802` (MiiModel), auf einer Switch 2 `0400000000000849`, so wie die Werkzeuge deiner Konsole ihn herausholen.
- **Deine Miis:** `MiiDatabase.dat`, im Spielstand des Mii-Dienstes, `8000000000000030`.

Tippe auf **Dateien hinzufügen** und wähle den Ordner oder das ZIP, das du kopiert hast, oder `MiiDatabase.dat` allein. Cartouche sagt, was gekommen ist und was fehlt oder warum es eine Datei weglässt, etwa die verschlüsselten `.nca`-Dateien deiner Konsole. Sie bleiben auf diesem iPhone, und Cartouche schickt sie nirgendwohin. **Diese Dateien entfernen** nimmt sie jedem Spiel bei seinem nächsten Start wieder weg. Ein Spiel, das vor dem 13. November 2026 erstellt wurde, liest sie nicht: Erstelle es neu.

## Speicher, Builds und Cartouche Cloud

- **[Speicher](/de/iphone/storage/):** dein Spieleordner, dein Spielstandordner und deine Orte.
- **Builds auf** deinem Mac: Mit einem gekoppelten Mac alle seine Builds, vom iPhone aus gesteuert ([Dein iPhone und dein Mac](/de/mac/iphone/)).
- **[Cartouche Cloud](/de/cloud/iphone/):** Verknüpfe dieses iPhone mit deinem Account und verfolge die für dich erstellten Spiele.

## Spielmessungen

Nach jedem Spiel sendet Cartouche, was nxnative während des Spiels gemessen hat, etwa Bildrate und Arbeitsspeicher, damit Spiele auf iPhone, iPad und Mac besser laufen. Nie deinen Apple Account, den Namen deines iPhones, deine Dateien, die Adressen deines Speichers oder das Protokoll des Spiels. **System › Spielmessungen** zeigt, was gesendet wird, schaltet es aus und löscht, was dieses iPhone gesendet hat. Siehe [Datenschutz](/de/about/privacy/).

## Problem melden

**Problem melden** zeigt einen vollständigen Bericht über das, was schiefging, mit dem Modell dieses iPhones, den Versionen und den letzten Schritten und Fehlern von Cartouche, ohne Passwörter, Servernamen oder -adressen, Benutzernamen oder Apple Account. Nichts verlässt das iPhone, bevor du wählst, wie: **An Cartouche senden**, privat, oder per Nachrichten, Mail oder AirDrop an die Person, die dir hilft. Siehe [Hilfe bekommen](/de/help/support/).

![Problem melden](../../../../assets/screens/de-iphone-report.webp)

## Andere installierte Apps

Eine IPA, die du installiert hast und die kein Spiel von nxnative ist, erscheint hier, nicht auf der Konsole. Sie öffnet sich anstelle von Cartouche und kann hier deinstalliert werden.

## Cartouche zurücksetzen

**Cartouche zurücksetzen** löscht alles, was du in Cartouche abgelegt hast, deine Spiele und ihre Spielstände hier, deine Einstellungen und deinen Speicher, meldet dich bei Apple und bei Cartouche Cloud ab und startet es dann wieder wie beim ersten Öffnen, ohne Computer. Spielstände, die nicht in deinem Spielstandordner sind, werden vorher genannt, mit **Jetzt in den Spielstandordner senden**. Was dein Speicher enthält, das Zertifikat und die Kopplungsdatei bleiben.

## Lizenzen

Cartouche ist freie Software, gebaut mit der freien Software anderer. **System › Lizenzen** zeigt seine Lizenz und führt zu seinem Quellcode, dann listet es jede Komponente auf, aus der es besteht: Tippe auf eine, um ihre Lizenz zu lesen und die Seite ihres Projekts zu finden.

## Sprache

Cartouche spricht Deutsch, Englisch, Französisch oder Spanisch: Es folgt der Sprache deines iPhones.
