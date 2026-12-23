# Tacho PiP für iPhone (ab iOS 16)

Zeigt dein GPS-Tempo als kleines Fenster über Apple Karten.

## Aufs iPhone bringen (mit Mac)

1. Xcode aus dem Mac App Store installieren und `TachoPiP.xcodeproj` öffnen.
2. Links oben das Projekt anklicken, dann Target „TachoPiP“ > „Signing & Capabilities“. Bei „Team“ deine Apple-ID wählen.
3. iPhone per Kabel verbinden, oben als Ziel auswählen und auf den Start-Pfeil klicken.
4. Falls das iPhone es verlangt: Einstellungen > Datenschutz & Sicherheit > Entwicklermodus einschalten.
5. Falls die App nicht startet: Einstellungen > Allgemein > VPN & Geräteverwaltung, dort deiner Apple-ID vertrauen.

Meldet Xcode, dass die Bundle-ID vergeben ist, ändere `de.tachopip.karten` in einen eigenen Namen.
Mit kostenloser Apple-ID läuft die App 7 Tage, danach Schritt 3 wiederholen.

## Ohne Mac

`.github/workflows/build.yml` baut die App auf GitHub und legt eine unsignierte `TachoPiP.ipa` ab.
Die muss vor der Installation noch mit deiner Apple-ID signiert werden.

## Benutzen

Genauen Standort erlauben, „Mit Apple Karten starten“ tippen, Fenster an eine freie Stelle schieben.
Schließt du das Fenster, stoppt auch das GPS.
