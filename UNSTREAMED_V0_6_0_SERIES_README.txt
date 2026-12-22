UNSTREAMED v0.6.0 – SERIEN + SERIENFORTSCHRITT

NEU: SERIEN IN DER SAMMLUNG
- Serien werden über die offizielle TMDB-TV-Suche gefunden.
- Seriencover können ebenfalls mit der bestehenden ML-Kit-Covererkennung gescannt werden.
- Nach Auswahl der Serie wird die konkrete physische Box registriert.
- Format auswählbar: 4K UHD, Blu-ray, DVD, Steelbook, Mediabook, Boxset …
- Freier Editionsname, z. B. „Die komplette Serie 1–8“ oder „15th Anniversary Edition“.
- EAN bleibt optional.
- Enthaltene Staffeln werden einzeln ausgewählt.
- „Komplette Serie“ markiert alle regulären Staffeln.
- Zustand, Kaufpreis, Standort, Notizen, Favorit und persönliche Bewertung werden unterstützt.
- Serien erscheinen zusammen mit Filmen in der Sammlung und haben eine eigene Detailseite.

WICHTIG ZU KONKRETEN KAUFBOXEN
TMDB liefert Serien, Staffeln und Folgen, aber keine verlässliche Datenbank konkreter deutscher UHD-/Blu-ray-Veröffentlichungen.
Deshalb wird die Serie automatisch erkannt, die tatsächliche physische Box aber lokal in Unstreamed registriert.
So kann z. B. „Game of Thrones – komplette Serie – Staffel 1–8 – 4K UHD“ exakt in deiner Sammlung stehen, ohne auf eine dubiose oder kostenpflichtige Produkt-API angewiesen zu sein.

NEU: TAB „FORTSCHRITT“
- Neuer vierter Bereich in der Bottom Navigation: Fortschritt.
- Alle Serien deiner Sammlung erscheinen automatisch.
- Fortschritt wird als „Weiter mit Sx · Ey“ gespeichert.
- Staffel und Folge können manuell ausgewählt werden.
- Episodennamen und Staffeldaten werden über TMDB geladen.
- Button „Diese Folge gesehen · weiter“ springt automatisch zur nächsten Folge bzw. nächsten Staffel.
- Serien können als abgeschlossen markiert werden.
- Fortschrittsbalken zeigt gesehene Folgen / Gesamtfolgen.

DATENBANK
- Schema v6.
- Bestehende Film-Daten bleiben erhalten.
- Neue Collection-Felder:
  content_type, number_of_seasons, number_of_episodes, owned_seasons, series_status.
- Neue Tabelle series_progress.
- Backup-Format v4 enthält jetzt auch Serienfortschritt.
- Alte Backups bleiben lesbar.

Version: 0.6.0+18
