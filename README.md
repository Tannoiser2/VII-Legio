# VII Legio

Versione digitale non ufficiale di **VII Legio** (International Team, 1982), il gioco di
Marco Donadoni illustrato da Silvio Cadelo: Ufficiali Comandanti della Repubblica Solare
esplorano una zona di galassia di cui non vedono la mappa, dichiarando le rotte a parole.

In questa versione **lo Spazio Computer è l'applicazione**: prepara il settore in segreto,
segue le rotte, segnala gli avvistamenti, dà le informazioni dei computer di bordo, legge la
Guida Incontri, tira i dadi sulle Tabelle Operazioni e assegna punti e promozioni. I giocatori
sono tutti Comandanti: non serve più una persona che faccia da arbitro.

## Stato

Fatto e verificato con partite automatiche:

- regole dello spazio interno (livello basico) e dello spazio esterno (livello avanzato):
  rotte su quattro livelli, radar e avvistamenti, sei livelli di informazione, atterraggi con i
  quattro atteggiamenti, combattimento (tabelle A, B, C), cattura, alleanza, intimidazione e
  venerazione, commercio, ricerca scientifica, Tot 100%, promozioni da Decurio a Fabius,
  ritorno di salvataggio, buco nero, reti, distorsioni, navi aliene, personalità del
  comandante, Ufficiali Specialisti, zone di atterraggio, radioattività, diserzioni;
- le 38 razze della Guida Incontri con le loro schede tecniche e le regole particolari;
- partita in solitario e a più comandanti sullo stesso dispositivo (ci si passa lo schermo);
- foglio di rotta personale: la mappa "stimata" che il comandante ricostruisce dalle rotte
  dichiarate, con trascinamento e pizzico a due dita anche su iPad.

Da fare:

- telefoni via QR code con la TV come schermo comune;
- partite online e salvataggi su Firebase;
- i tre settori già pronti e l'editor di settori;
- illustrazioni originali della Guida Incontri (da scansionare) e l'espansione Tablin.

## Come è fatto

- `motore/Settore.gd` — la Tabula Spatii: generazione del settore e geometria.
- `motore/Partita.gd` — tutte le regole e lo Spazio Computer automatico.
- `ui/` — interfaccia (Godot 4.7, costruita da codice); `ui/Carta.gd` è il foglio di rotta.
- `dati/regole.json` — tabelle, navi, scheda informazioni e Guida Incontri; si rigenera con
  `python3 tools/genera_dati.py [cartella dei testi della Guida]`.
- `docs/REGOLE_DELLA_CASA.md` — i punti in cui il regolamento lasciava decidere lo Spazio
  Computer umano e la scelta fatta qui.

## Verifiche

```
python3 tools/controlla_glifi.py                                   # niente quadratini nei testi
godot --headless --path . --import
godot --headless --path . -s tools/prova_partite.gd -- 40 250      # partite automatiche
tools/costruisci_web.sh godot                                      # versione web in build/web
```

## Pubblicazione

Solo su richiesta: Actions → Pubblica → Run workflow, oppure un commit con `[pubblica]` nel
messaggio.

## Fonti

Regolamenti, Tabelle Operazioni, Scheda Informazioni e testi della Guida Incontri dell'edizione
italiana 1982 (trascrizioni da La Tana dei Goblin); Scheda Informazioni Spazio Computer rev. 1.3
dei materiali stampabili gratuiti dell'edizione Studio Supernova 2026. Font: Archivo Black e
Poppins (licenza OFL).
