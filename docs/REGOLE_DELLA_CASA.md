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

## Verificato sulla ristampa Studio Supernova (2026)

Le schede tecniche di tutte le 38 razze sono state confrontate con le scansioni del volume
"Creature" della ristampa. Correzioni rispetto alla trascrizione amatoriale del 2005:

- **Pietra Rotsa (Nilbog):** "nn" vuol dire nessun punto e i Nilbog attaccano. Con 4: 5, 3, 3
  punti con 1, 2, 3 Equipaggi e attacco con 4 o 5; con 5: 10, 5, 5, 5 e attacco con 5 Equipaggi;
  con 6: 15, 10, 10, 10, 10.
- **Tarils:** livello tecnologico 8 (non 3). Le missioni restano intimidazione e ricerca
  scientifica, come sulla scheda.
- **Tulii:** presenze con 6 = 8 alieni (non 3).
- **Litofagus:** arrivi con 4, 5, 6 = 12 (non 2).
- **Radicales:** arrivi 1-2-3 nessuno, 4 uno, 5 due, 6 tre (prima nessun arrivo).
- **Hydra:** è velenosa (nota sulla scheda).

Restano come prima, confermati dalla ristampa: Psico solo alleanza (la ristampa stampa
"F. alleanza 24", evidente refuso: qui vale 4, come nell'originale); Hasta minimo 6 Equipaggi
(scheda allestimento originale); il regolamento della ristampa è identico a quello del 1982,
quindi anche il rischio di atterraggio resta come al punto 6.

## Settori pronti

I tre settori (Alderan, Balder Jones, Magna Pericula) vengono dai fogli Excel della Tana dei
Goblin: 40 x 26 caselle invece di 38 x 25, nessun buco nero. I rischi inventati dall'autore dei
fogli (fratture temporali, meteoriti, mine) non sono nel regolamento e sono stati tralasciati.

## Non ancora nel gioco

- Cooperazione fra comandanti (somma dei F.C., soccorso, ricompense in punti).
- Trasporto degli alieni catturati e casi particolari minori della Guida (per esempio la
  cattura di Subterranei dopo il primo attacco).
- Espansione Tablin (ora c'è il regolamento completo nella ristampa: nave Gladiator, droide
  multiuso, punti esperienza e politici, città sotterranee e una nuova Guida Incontri).
- Varianti della ristampa: modalità esplorativa automatizzata su mappa esagonale, tratti del gioco
  di ruolo, i giochi Quinto Contatto e Piccole Guerre.
