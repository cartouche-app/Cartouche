---
title: Fehlerbehebung
description: Was zu tun ist, wenn Cartouche sich nicht erneuern kann, ein Spiel sich nicht installiert oder nicht startet, dein Speicher nicht antwortet oder dein Mac nicht erstellt.
sidebar:
  order: 1
---

Unter jedem Fehler sagt Cartouche, warum und was zu tun ist, und **Bericht kopieren** gibt der Person, die dir hilft, was sie braucht. Auf iPhone und iPad geht [**System › Installation prüfen**](/de/iphone/system/#installation-prüfen) alles durch, was Cartouche braucht, und zeigt eine Taste unter dem, was nicht stimmt. Hier die häufigsten Fälle.

## Signatur und Erneuerung

**Cartouche öffnet sich nicht mehr.** Seine Signatur ist abgelaufen: Ein kostenloser Apple Account signiert Apps für sieben Tage, und Cartouche wurde in seinen letzten 3 Tagen weder geöffnet noch nachts erneuert. Installiere es mit dem [Cartouche-Installer](/de/installer/) erneut, über diese Kopie, mit demselben Apple Account: Deine Spiele und Spielstände bleiben. Erstelle dann die [nächtliche Automation](/de/iphone/system/#jede-nacht-erneuern).

**Der Home-Bildschirm sagt „Das Zertifikat funktioniert nicht mehr“.** iOS akzeptiert es nicht mehr, vielleicht nach einer Installation von einem anderen Computer. Melde dich erneut mit deinem Apple Account an: Cartouche holt sich ein neues.

**Der Home-Bildschirm sagt „WireGuard einrichten“.** Cartouche erneuert sich über den Tunnel von WireGuard, den es auf diesem iPhone noch nie in Betrieb gesehen hat. Tippe auf diese Zeile: Die Seite, die sie öffnet, sagt, ob der Tunnel verbunden ist und wie du den Tunnel von Cartouche hinzufügst und in WireGuard einschaltest. Die Zeile verschwindet, sobald der Tunnel einmal funktioniert hat.

**Apple sagt, die Sitzung sei abgelaufen.** Cartouche kann sich nicht mehr erneuern oder aktualisieren, bis du dich erneut anmeldest: Wähle **Erneut anmelden** auf der Seite „System“, mit demselben Apple Account. Deine Spiele und Spielstände bleiben.

**Cartouche sagt „Keine Apple-ID ist angemeldet: Cartouche kann sich nicht erneuern“.** Du hast Cartouche gelöscht und neu installiert, oder das ist dein zweites iPhone oder iPad: Der Schlüsselbund, den iCloud zwischen ihnen teilt, enthält noch deinen Apple Account, aber Cartouche ist hier nicht angemeldet. Es meldet sich dann einmal von selbst an, sobald sein Tunnel an ist, und Apple fragt dich vielleicht nach einem Code. Geschieht das nicht, melde dich unter **System › Einrichtung** an, mit demselben Apple Account: Bis dahin kann Cartouche sich weder erneuern noch aktualisieren. Deine Spiele laufen weiter.

**Apple antwortet „Your account information was entered incorrectly“ (-20970).** Prüfe den Apple Account und das Passwort, die du eingegeben hast. Ist Cartouche älter als 0.25.0 (**Version**, auf der Seite „System“), liegt es nicht daran: Seit dem 25. Dezember 2026 lehnt Apple jede Anmeldung dieser Versionen ab, und ohne Anmeldung können sie sich nicht aktualisieren. Installiere Cartouche mit dem neuesten [Cartouche-Installer](/de/installer/) erneut über diese Kopie, mit demselben Apple Account: Deine Spiele und Spielstände bleiben.

**Apple verlangt ein anwendungsspezifisches Passwort.** Erstelle keines: Es funktioniert in Cartouche nicht. Melde dich erneut mit dem Passwort deines Apple Accounts an: Oft klappt es beim nächsten Versuch. Verlangt Apple wieder eines, versuche es am nächsten Tag noch einmal.

**Apple hat das Zertifikat widerrufen.** Höchstwahrscheinlich hat eine andere App oder ein anderer Computer mit demselben Apple Account ein neues geholt. Cartouche kann sich damit nicht mehr erneuern: Installiere Cartouche mit dem Cartouche-Installer erneut über diese Kopie, mit demselben Apple Account.

**Ein Teil der App fehlt.** Cartouche sagt es, wenn es sich anmeldet, erneuert oder aktualisiert. Installiere es mit dem Cartouche-Installer erneut über diese Kopie, der ihn wieder einsetzt. Hat dein eigener SideStore Cartouche installiert, tippe stattdessen auf **Erneut aus SideStore installieren** und wähle **Keep App Extensions (Use Main Profile)**, wenn SideStore fragt.

**Cartouche sagt, seine IPA für SideStore wurde ohne ihre App-Gruppe installiert.** Manche Signier-Apps lassen die App-Gruppe weg, die die Anmeldung von Cartouche braucht. Installiere Cartouche stattdessen mit dem [Cartouche-Installer](/de/installer/) auf einem Computer, oder signiere mit deiner Signier-App die IPA für dein eigenes Zertifikat, `Cartouche-<version>-Own-Certificate.ipa`, aus den Versionen von Cartouche auf GitHub.

**Die Kopplungsdatei fehlt.** Im Cartouche-Installer **Kopplungsdatei erneut in Cartouche ablegen**.

**AltStore hat Cartouche installiert.** AltStore gibt Cartouche weder die Kopplungsdatei noch sein Zertifikat. Installiere Cartouche mit dem [Cartouche-Installer](/de/installer/) erneut über diese Kopie, mit dem Apple Account, den AltStore verwendet: Deine Spiele und Spielstände bleiben.

**Die Erneuerung hat nicht geklappt.** Prüfe, dass WireGuard verbunden ist, mit eingeschaltetem Tunnel von Cartouche, oder dass LocalDevVPN sich verbinden kann, wenn du es hast, dann **Jetzt erneuern** auf der Seite „System“, die sagt, warum es fehlschlug.

![Eine fehlgeschlagene Erneuerung, auf der Seite „System“](../../../../assets/screens/de-iphone-system-renewal-failed.webp)

**Die nächtliche Automation läuft nicht.** **Jede Nacht erneuern** auf der Seite „System“ sagt, was es gesehen hat. Prüfe in Kurzbefehle, dass die Automation noch da ist, eingeschaltet, auf **Sofort ausführen**, zu einer Zeit, zu der das iPhone lädt und online ist, und dass sie **Refresh All Apps** ausführt, die von Cartouche und nicht die von LiveContainer. Mit WireGuard prüfe, dass **WLAN** unter **Aktivierung auf Wunsch** im Tunnel von Cartouche aktiviert ist; mit LocalDevVPN, dass **Enable LocalDevVPN** vor **Refresh All Apps** kommt.

## Spiele

**Ein Spiel installiert sich nicht: nicht genug Platz.** Cartouche sagt, wie viel das Spiel belegt und wie viel frei ist. Gib Platz frei und installiere es dann erneut.

**Die Installation wurde nicht abgeschlossen.** Cartouche wurde geschlossen, bevor das Spiel installiert war, und was davon schon kopiert war, wird gelöscht. Starte die Installation erneut, ohne Cartouche im App-Umschalter zu schließen, bevor sie fertig ist. Willst du eine Installation selbst abbrechen, tippe unter dem Fortschritt auf **Stoppen**.

**Die IPA ist beschädigt.** Sie endet zu früh, oder eine Datei hat sich geändert, seit sie erstellt wurde, etwa wenn eine Kopie vor dem Ende abbricht. Kopiere sie erneut von dort, wo sie erstellt wurde.

**Cartouche sagt, die Datei ist deine Kopie des Spiels oder keine IPA.** Cartouche installiert ein Spiel aus seiner IPA, die nxnative aus deiner eigenen Kopie des Spiels erstellt. Tippe in der Meldung auf **Wie bekomme ich ein Spiel**: Dein Mac erstellt sie mit Cartouche oder, ohne Mac, Cartouche Cloud. Siehe [Dein erstes Spiel](/de/start/first-game/). Ein ZIP, das eine IPA enthält, entpackst du zuerst: Tippe es in „Dateien“ an und importiere dann die IPA.

**Das Spiel wurde ohne seine Spieldateien erstellt.** Tippe in der Meldung auf **romfs.img auswählen** und wähle in „Dateien“ die `romfs.img` aus, die nxnative mit dieser IPA geschrieben hat: Die Installation geht mit ihr weiter. Oder lege sie neben seine IPA in deinen Spieleordner und installiere das Spiel dann von dort.

**Ein Spiel ist abgestürzt.** Es wurde durch einen Fehler beendet, seinen eigenen oder einen von nxnative: Starte es noch einmal. Passiert es wieder, erstelle es mit dem neuesten nxnative neu, in Cartouche für Mac ([Wenn nxnative deine Spiele verbessert](/de/mac/builder/#wenn-nxnative-deine-spiele-verbessert)) oder mit Cartouche Cloud ([Ein Spiel erstellen](/de/cloud/#ein-spiel-erstellen)): Das behebt es oft. Stürzt es weiter ab, schicke der Person, die dir hilft, den Bericht, mit **Bericht kopieren** in der Meldung, und das Protokoll des Spiels, mit **Protokoll teilen** auf seiner Infoseite.

**Das Spiel schließt sich seit seinem letzten Build beim Start.** Vielleicht lässt es das nxnative abstürzen, mit dem es erstellt wurde. Sobald die Spielsitzungen der Cartouche-Spieler es zeigen, sagt Cartouche für Mac beim Spiel **Stürzt beim Start ab**: Erstelle es dort neu und aktualisiere es dann auf deinem iPhone. Siehe [Wenn nxnative deine Spiele verbessert](/de/mac/builder/#wenn-nxnative-deine-spiele-verbessert).

**Das Spiel schließt sich beim Start, auf einem iPhone 15 oder älter.** nxnative braucht einen Grafikchip, der BC-Texturen liest. Cartouche für Mac erstellt deine Spiele für ein solches iPhone mit nxnative-nobc, sobald sie gekoppelt sind: siehe [Für jedes deiner iPhones erstellen](/de/mac/builder/#für-jedes-deiner-iphones-erstellen). Bei Cartouche Cloud sende das Spiel erneut für ein iPhone 11 bis 15 ([Ein Spiel erstellen](/de/cloud/#ein-spiel-erstellen)).

**iOS hat das Spiel geschlossen.** Nahe an seiner Speichergrenze hinter der Konsole startet das Spiel dann anstelle von Cartouche, mit dem ganzen Arbeitsspeicher von Cartouche. Die Infoseite des Spiels sagt, ob es zu deinem iPhone passt. Sonst bleibt dein Fortschritt bis zum letzten Speichern erhalten.

**Ein Spiel hat keine Home-Taste.** Auf dem Bildschirm verschwindet die Taste nach ein paar Sekunden: Tippe auf die Stelle, an der sie war, unten in der Mitte. Kommt sie nicht zurück, speichere deinen Spielstand, schließe dann Cartouche im App-Umschalter und öffne es erneut. Ein Spiel, das anstelle von Cartouche startet, hat die Taste auch, aber **Zurück zu Cartouche** schließt dann das Spiel: siehe [Ein Spiel, das mehr Arbeitsspeicher braucht](/de/iphone/playing/#ein-spiel-das-mehr-arbeitsspeicher-braucht).

**Das Spiel ist nicht signiert.** Signiere es erneut, indem du es noch einmal startest; schlägt es weiter fehl, installiere es erneut aus seiner IPA.

## Speicher

**Ein Ort ist offline.** Er antwortet nicht von dort, wo das iPhone ist. Prüfe zu Hause seine Adresse und dass das iPhone in deinem WLAN oder deinem VPN ist. Unterwegs schalte Tailscale ein. Deine Spiele laufen wie immer, und deine Spielstände warten.

![Ein Ort, der nicht antwortet](../../../../assets/screens/de-iphone-home-offline.webp)

**Tailscale ist aus.** WireGuard oder LocalDevVPN hat es beim Verbinden ausgeschaltet, da iOS nur ein VPN gleichzeitig hält: Öffne Tailscale, um es wieder einzuschalten. Mit LocalDevVPN füge seine Aktion **Connect** zur nächtlichen Automation hinzu.

**Google Drive fragt nach einer erneuten Anmeldung.** Solange dein Google-Cloud-Projekt im Test ist, beendet Google die Anmeldung nach 7 Tagen: **Erneut bei Google anmelden** auf der Seite „Speicher“.

**Cartouche findet deinen Mac nicht.** Öffne auf dem Mac Cartouche, mit eingeschaltetem **Mit Cartouche auf dem iPhone teilen**. Erlaube Cartouche auf dem iPhone unter **Einstellungen › Datenschutz & Sicherheit › Lokales Netzwerk**. Sei im selben WLAN oder schließ das iPhone an den Mac an.

**Der Mac findet seinen Spieleordner nicht.** Er liegt auf einem Laufwerk, das nicht mehr an den Mac angeschlossen ist, oder auf einem NAS, das der Mac verloren hat. Schließ das Laufwerk wieder an. Ein NAS kommt von selbst zurück, wenn dein iPhone den Mac nach deinen Spielen fragt; wenn nicht, prüfe, ob es eingeschaltet ist, und klicke dann in der **Bibliothek** des Builders auf **NAS erneut verbinden**. Hast du den Ordner verschoben, wähle ihn in Cartouche auf dem Mac erneut aus, unter **Einstellungen › Ordner**. Deine Bibliothek behält ihre Spiele so lange.

## Cartouche für Mac

**macOS kann die App nicht prüfen.** Nur beim ersten Mal: **Systemeinstellungen › Datenschutz & Sicherheit**, dann **Dennoch öffnen** neben Cartouche.

**Ein Build schlägt fehl.** Der Fehler unter dem Spiel in **Builds** sagt, was zu tun ist: Platz auf einer vollen Festplatte freigeben, beschädigte Spieldateien erneut von deiner Konsole kopieren, neuere `prod.keys` wählen, ein Update hinzufügen, das in deinen Dumps fehlt, oder Xcode über **Werkzeuge dieses Mac** aktualisieren. Ein Spiel, dessen Build fehlgeschlagen ist, wird erneut versucht, wenn sich nxnative, seine Dateien oder deine `prod.keys` ändern; **Erneut erstellen** versucht es jetzt.

## Immer noch nicht weiter?

Siehe [Hilfe bekommen](/de/help/support/).
