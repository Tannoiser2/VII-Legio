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
- tavolo con i telefoni: la TV (o il computer di chi ospita) mostra solo le comunicazioni
  pubbliche e un QR code; ogni comandante entra dal telefono, anche da lontano, e lì ha plancia,
  foglio di rotta e diario personali. I dati segreti viaggiano velati con una chiave per telefono;
- salvataggio automatico su Firebase (e nel browser) dopo ogni azione, con ripresa della partita:
  i telefoni rientrano da soli nella stessa stanza;
- tre settori già pronti e un editor di settori (pianeti, base, reti, distorsioni, buco nero),
  con salvataggio, file scaricabile e partita sul settore disegnato;
- foglio di rotta personale: la mappa "stimata" che il comandante ricostruisce dalle rotte
  dichiarate, con trascinamento e pizzico a due dita anche su iPad e telefono;
- Guida Incontri illustrata: le 40 tavole di Silvio Cadelo (dalle scansioni della ristampa)
  sfogliabili dal menu, accanto al pianeta su cui si è atterrati, sulla TV come "ultimo incontro"
  e sul telefono; le sagome delle quattro navi nell'allestimento e sulla TV;
- serie di illustrazioni a scelta dal menu (vedi sotto: Originale, Reborn a colori, ...);
- pannello di sinistra a sei viste: ROTTA (foglio di rotta 2D), 3D (lo spazio con i livelli uno
  sopra l'altro e i pianeti che ruotano, modelli di Triplanetary), NAVE (plancia con gli Equipaggi
  e gli impianti, con le tavole tecniche della Guida Incontri), SBARCO (diorama 3D del pianeta con
  il suolo e il cielo del suo tipo, la zona di atterraggio, la nave, gli Equipaggi come stendee del
  legionario del regolamento e gli alieni come stendee scontornati, nelle proporzioni delle tavole;
  si toccano gli Equipaggi per sceglierli), SCHEDA (la scheda informazioni dello Spazio Computer
  con il percorso delle informazioni ricevute e i dadi) e TABELLE (le Tabelle Operazioni con riga,
  colonna e risultato del tiro evidenziati; si aprono da sole dopo ogni tiro);
- sulla TV anche l'ultimo tiro sulle Tabelle Operazioni e la scheda dell'ultimo pianeta;
- nella Guida Incontri anche la parte 00, l'equipaggiamento della Legio (testi letti con l'OCR).

Tablin:

- "Ai confini dei Tablin": la parte speciale, con la II Guida Incontri nel gioco base;
- "C.A.A. Tablin": il gioco della Cohors Ausiliaria Astralis, con il Gladiator a container, il
  Droide Multiuso Veles, rischi spaziali Tablin, iperspazio, guardiani orbitali, duelli, punti
  esperienza e politici e le città sotterranee (per ora su un solo schermo).

Da fare: C.A.A. con i telefoni; varianti della ristampa.

Strumenti per la grafica: `tools/ritaglia_sagome.py` (sagome scontornate e, con `--scale`,
le proporzioni creatura/legionario in `dati/scala.json`), `tools/ritaglia_tecnica.py` (tavole
tecniche, sagome delle navi e testi della parte 00 dalla scansione della Guida Incontri).

## Illustrazioni: Originale e Reborn

Le immagini stanno in `grafica/<serie>/<categoria>/<nome>.webp` (categorie `creature`, `navi`,
`pianeti`, `altro`). La serie `originale` è ritagliata dalle scansioni con
`python3 tools/ritaglia_creature.py <cartella delle pagine>`. Una serie nuova si aggiunge con

    python3 tools/importa_grafica.py <cartella con le immagini> reborn

che riconosce i file dal nome (`Hydra.png`, `liana nigra.jpg`, `3-15.png`, `spatha.png`,
`pianeta_G.png`, `copertina.png`...), li riduce, li converte in webp e rigenera
`grafica/indice.json`; segnala i file che non riconosce. La serie si sceglie dal menu
("Illustrazioni: ...") e vale anche per i telefoni; un'immagine che manca nella serie scelta viene
presa dall'originale, quindi la Reborn si può completare un po' alla volta.

## Come è fatto

- `motore/Settore.gd` — la Tabula Spatii: generazione del settore e geometria.
- `motore/Partita.gd` — tutte le regole e lo Spazio Computer automatico.
- `motore/Viste.gd` — quello che lo Spazio Computer comunica alla TV e a ogni telefono.
- `ui/` — interfaccia (Godot 4.7, costruita da codice); `ui/Carta.gd` è il foglio di rotta,
  `ui/Editor.gd` l'editor di settori, `ui/Rete.gd` il ponte verso la pagina web.
- `web/` — pagina di avvio, ponte con Firebase (`js/ponte.js`, `js/rete.js`) e terminale del
  telefono (`telefono.html`, `js/telefono.js`). Radice Firebase: `viilegio` (stanze in
  `viilegio/rooms`, salvataggi in `viilegio/salvataggi/<uid>`). Per provare senza Firebase,
  in un solo browser: `?rete=locale` sia sulla TV sia sui telefoni.
- `dati/settori/` — i settori pronti; si rigenerano con `python3 tools/importa_settori.py <cartella xls>`.
- `dati/regole.json` — tabelle, navi, scheda informazioni e Guida Incontri; si rigenera con
  `python3 tools/genera_dati.py [cartella dei testi della Guida]`.
- `ui/Grafica.gd` — le serie di illustrazioni, con il ripiego sull'originale.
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
Poppins (licenza OFL). Schede tecniche delle creature verificate sulle scansioni della ristampa
Studio Supernova 2026; settori pronti dai fogli spaziali della Tana dei Goblin.
