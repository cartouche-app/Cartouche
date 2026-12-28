---
title: Datenschutz
description: Was Cartouche sendet, wohin, und was es nie sendet.
sidebar:
  order: 1
---

## Deine Spiele, Spielstände und Accounts

Cartouche sendet deine Spiele und Spielstände nirgendwohin außer in den Speicher, den du selbst eingerichtet hast, mit deinem eigenen Konto. Passwörter bleiben im Schlüsselbund deines iPhones und gehen nur verschlüsselt an deinen gekoppelten Mac. Dein Apple Account geht nur an Apple, um Cartouche und deine Spiele zu signieren. Um Cartouche von deinem Mac aus zu erneuern, sendet Cartouche für Mac dein Passwort nur an Apple und behält nur die Sitzung, die Apple dafür gibt, lesbar nur für deinen Account auf dem Mac, nie das Passwort. Wenn er Cartouche darüber neu installiert, lädt er Cartouche nur aus seinen Versionen auf GitHub. Cartouche lädt kein Spiel außer denen, die Cartouche Cloud für den Account erstellt hat, mit dem du es verknüpft hast. Die Dateien deiner Konsole, ihre Mii-Köpfe und deine Miis, bleiben auf deinem iPhone oder deinem Mac, in jedem Spiel, das du dort spielst.

Die Bilder, die deine Spiele in ihrem Album sichern, bleiben auf deinem Gerät: Cartouche fügt eines nur dann zu Fotos hinzu, wenn du darum bittest, mit dem Zugriff, der nur zu deiner Mediathek hinzufügt, und liest sie nie.

## Spielmessungen

Nach jedem Spiel sendet Cartouche, was nxnative während des Spiels gemessen hat, und, während du es benutzt, seine eigenen Ereignisse, damit Spiele auf iPhone, iPad und Mac besser laufen:

- **Für jede Spielsitzung:** Bildrate, Frame- und Grafikzeiten, Ruckler, Shader-Vorbereitung, Arbeitsspeicher, Wärme und Energie, wie viele Mods eingeschaltet und wie viele Cheats angehakt waren, wie viele Bilder das Spiel in seinem Album gesichert hat, ob das Spiel die Mii-Köpfe deiner eigenen Konsole hatte und wie viele ihrer Miis es gelesen hat, und wie die Sitzung endete.
- **Über dein Gerät:** sein Modell, seine iOS- oder macOS-Version, seine Sprache und seinen Arbeitsspeicher, die Version von Cartouche und eine Zufallsnummer dieser Kopie von Cartouche.
- **Die eigenen Ereignisse von Cartouche:** Starts, Installationen, Updates, Erneuerungen und Anmeldungen, als Zählungen und Ergebnisse, und die Fehler, die es anzeigt, nach ihren Codes und dem Schritt, bei dem sie anhielten.
- **Auf dem Mac auch die des Builders:** die Werkzeuge, die er einrichtet, jedes Spiel, das er erstellt, mit seiner Nummer und wie lange das dauerte oder warum es scheiterte, den Platz, den er freigibt, wie viele iPhones gekoppelt sind, und seine Fehler, auf dieselbe Weise.

Nie deinen Apple Account, den Namen deines iPhones oder deines Macs, deine Dateien, die Adressen deines Speichers oder das Protokoll eines Spiels oder eines Builds.

Jedes Spiel sendet nxnative außerdem selbst die Liste der Shader, die es vorbereitet hat, mit Nummer und Version des Spiels, damit die erste Partie aller weniger ruckelt: Sie geht an den eigenen Eingang von nxnative, nie an Cartouche, und sagt nichts über dich oder dein Gerät. Schaltest du die Spielmessungen aus, ist auch sie aus.

Einmal am Tag vor einer Partie fragt Cartouche das Repository von nxnative auf GitHub nach der neuesten, aus den Listen aller erstellten Liste, allein mit der Nummer des Spiels, und legt sie neben die Spielstände des Spiels. GitHub sieht, nach der Liste welches Spiels gefragt wird, wie jede Website sieht, was man von ihr will. Schaltest du die Spielmessungen aus, ist auch das aus.

**System › Spielmessungen** zeigt, was wann gesendet wird, schaltet es aus, und **Löschen, was dieses iPhone gesendet hat** löscht jeden Bericht dieser Kopie von Cartouche. Auf dem Mac hat die Seite „System“ der Konsole dasselbe, und **Nutzungsmessungen senden** unter **Einstellungen › Allgemein** ist derselbe Schalter.

Berichte gehen an den eigenen Server des Projekts, der sie 25 Monate in der Europäischen Union aufbewahrt, mit dem Tag, an dem sie ankamen, nie mit der Uhrzeit oder der Adresse, von der sie kommen. Nichts davon wird veröffentlicht, wenn es nicht von mindestens drei iPhones oder Macs kommt: jede Woche die Zahlen der Spiele, auf ihren Infoseiten und für die Entwickler von nxnative und [nxnative-nobc](/de/start/requirements/#iphone-11-bis-15), damit sie sehen, welche Spiele wo gut laufen; zweimal am Tag die Liste der Versionen von nxnative, mit denen ein Spiel beim Start abstürzt, damit Cartouche für Mac und Cartouche Cloud nicht mit ihnen erstellen.

## Berichte und Protokolle

Ein Bericht oder Protokoll verlässt dein Gerät nur, wenn du es sendest, wie du es wählst. An Cartouche gesendet, geht es ohne Passwörter, Servernamen oder -adressen, Benutzernamen oder Apple Account. Danach liegt es im privaten Repository des Projekts auf GitHub, in den USA, das nur das Projekt liest.

## Spiele, die Cartouche nicht kennt

Für ein Spiel von dir, das Cartouche nicht kennt, etwa mit einem Fork von nxnative erstellt, fragt Cartouche den Server des Projekts nach Cover, Genre und Beschreibung, die von IGDB kommen. Es sendet den Namen des Spiels, wie deine Kopie ihn angibt oder wie du es umbenannt hast, und ob es für Switch oder Switch 2 ist, sonst nichts, ob die Spielmessungen ein- oder ausgeschaltet sind. Der Server bewahrt die Antwort von IGDB zu diesem Namen 30 Tage auf, nie, wer danach gefragt hat.

## Cartouche Cloud

Deine Kopie wird gelöscht, sobald das Spiel erstellt ist; das erstellte Spiel bleibt zwei Tage, nur für deinen Account. Deine Schlüssel verlassen deinen Computer nie. Seine eigene [Datenschutzseite](https://build.cartouche.cloud/privacy) hat die Details.

## Weitere Verbindungen

Cartouche fragt GitHub nach seinen neuen Versionen, auf dem iPhone den Server des Projekts, wenn GitHub nicht antwortet, und den Server von IGDB nach den Covern der Spiele. Auf dem Mac holt es auch nxnative von GitHub und die Werkzeuge des Mac von Homebrew und Apple, wie deren Installationsprogramme. Jeder sieht, wonach gefragt wird und welche Adresse fragt, wie jede Website, und nichts von deinen Accounts. Der Server des Projekts führt darüber kein Protokoll.

Um sich mit deinem Apple Account bei Apple anzumelden, und danach für jede Erneuerung und jedes Update, holt sich Cartouche, wie auch Cartouche für Mac und der Cartouche-Installer, von Servern, die Freiwillige betreiben und nicht das Projekt, was es braucht, um bei Apple als Mac aufzutreten. Sie sehen die Adresse, die fragt, und eine eigens dafür gezogene Zufallsnummer, nie deinen Apple Account, sein Passwort oder den Code, den Apple sendet.

## Der vollständige Text

Alles, was Cartouche sendet, wohin es geht und wie lange: [docs/privacy.md](https://github.com/cartouche-app/Cartouche/blob/main/docs/privacy.md) (auf Englisch).

Diese Dokumentation setzt kein Cookie, lädt nichts von einer anderen Website und misst nichts.
