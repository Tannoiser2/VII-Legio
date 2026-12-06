# Regole della casa e punti da confermare

Il regolamento del 1982 dice di sé che è "volutamente discorsivo": molte decisioni erano
lasciate allo Spazio Computer umano. Qui sotto ci sono le scelte fatte nel motore, ciascuna
marcata nel codice con `[CASA]`. Sono tutte in `motore/Partita.gd` e si cambiano in poche righe.

## Scelte fatte

1. **Punti mai sotto zero per il livello della nave.** Ai punti ottenuti si sottrae il livello
   della nave; con una Hasta (livello 3) un avvistamento da 2 punti darebbe -1. Qui il minimo è 0.
2. **Il livello della nave si sottrae una volta per pianeta**, al decollo, sul totale dei punti
   della visita (non a ogni singola missione).
3. **Chi viene attaccato dagli alieni.** Se la Guida Incontri non lo dice: gli Equipaggi se
   sono sbarcati, altrimenti la nave. Gli alieni attaccano in gruppo, sommando i fattori, contro
   tutti gli Equipaggi a terra (o contro la nave).
4. **Attacco della Legio contro più alieni.** Come nell'esempio del regolamento: un solo tiro,
   F.C. della Legio contro la somma dei F.C. degli alieni scelti; "F" elimina metà del gruppo
   (con un solo alieno lo ferisce e ne dimezza il F.C.), "U" lo elimina tutto.
5. **Secondo "Ferito" sullo stesso alieno = eliminato**, come il doppio "R" contro le navi aliene.
6. **Rischio di atterraggio (tabella O).** I due regolamenti dicono cose diverse; qui vale la
   lettura dello Spazio Computer: danni solo se il dado è uguale alla massa del pianeta, in
   numero pari alla massa. (Lettura U.C.: danni con dado minore o uguale alla massa.)
7. **Zona di atterraggio "a scelta"** (8, 9, 0 sulla tabella P): il comandante la dichiara
   insieme alla rotta di atterraggio.
8. **Distorsione Nullius verso Alto o Basso:** si cambia livello solo con un esito di 4 o più
   (4 parsec = un livello).
9. **Nave aliena:** entra dal parsec del lato sorteggiato più vicino a una nave della Legio.
10. **Risposte D.N.S. all'atterraggio:** lo Spazio Computer ritira finché il dato esce.
11. **Sphaerae:** in difesa valgono 1 punto ciascuna (la Guida dà solo il F.C. in attacco).
12. **Intimidazione:** il F.C. della Legio si confronta con la somma dei F.C. di tutti gli
    alieni presenti.
13. **Pianeti con Non Sapiens più minerali di OZ o piante Secor:** i punti in più (2 o 4) si
    aggiungono al decollo se almeno una missione è riuscita.
14. **Medico:** rimette in piedi un uomo per turno di volo negli Equipaggi ridotti ma non
    azzerati.
15. **Scudi con Equipaggi a terra:** considerati disattivati (la nave vale 2 in difesa) finché
    c'è qualcuno fuori.

## Da verificare sull'originale

- **Tabella della pietra Rotsa (Nilbog):** nella trascrizione i simboli si sono persi. Qui: con
  1, 2 o 3 i Nilbog si arrabbiano e attaccano; con 4, 5, 6 i punti della tabella.
- **Tarils:** il testo parla di commercio ma la scheda tecnica elenca solo intimidazione e
  ricerca scientifica; qui vale la scheda.
- **Psico:** il testo li dice interessati agli scambi, la scheda elenca solo l'alleanza; qui
  vale la scheda.
- **Hasta:** la scheda originale dice minimo 6 Equipaggi, quella della nuova edizione 5; qui 6.
- **Cronos:** "F.C. in attacco pari a quello legionario moltiplicato per un dado" è reso come
  attacco alla pari con perdite e danni moltiplicati per un dado.
- **Testi della Guida Incontri:** vengono da una trascrizione amatoriale del 2005 e vanno
  confrontati con il volume originale.

## Non ancora nel gioco

- Cooperazione fra comandanti (somma dei F.C., soccorso, ricompense in punti).
- Trasporto degli alieni catturati e casi particolari minori della Guida (per esempio la
  cattura di Subterranei dopo il primo attacco).
- Espansione Tablin.
