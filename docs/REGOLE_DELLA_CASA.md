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

- Schermo delle Tabelle Operazioni della ristampa (Landscape 2, 2026): Tabella O, pianeta H, massa 3
  (la prima edizione diceva 4); Tabella I, colonna personalità 2: righe 5 e 6 valgono +3 e +4.
  Il gioco ora segue lo schermo della ristampa, che è anche la grafica delle tabelle mostrate.

## Settori pronti

I tre settori (Alderan, Balder Jones, Magna Pericula) vengono dai fogli Excel della Tana dei
Goblin: 40 x 26 caselle invece di 38 x 25, nessun buco nero. I rischi inventati dall'autore dei
fogli (fratture temporali, meteoriti, mine) non sono nel regolamento e sono stati tralasciati.

## Non ancora nel gioco

- Cooperazione fra comandanti (somma dei F.C., soccorso, ricompense in punti).
- Trasporto degli alieni catturati e casi particolari minori della Guida (per esempio la
  cattura di Subterranei dopo il primo attacco).
- C.A.A. Tablin con i telefoni: per ora si gioca su un solo schermo.
- Varianti della ristampa: modalità esplorativa automatizzata su mappa esagonale, tratti del gioco
  di ruolo, i giochi Quinto Contatto e Piccole Guerre.

## Tablin, parte speciale: "Ai confini dei Tablin" (opzione del menu)

Dal regolamento C.A.A. Tablin, parte speciale, con la II Scheda Informazioni della ristampa
(Studio Supernova, Rev. 1.3) e la II Guida Incontri (24 razze, pagine 112-139).

- Al primo avvistamento di ogni pianeta lo Spazio Computer tira un dado: dispari = II Guida
  Incontri, pari = I; poi su quel pianeta si usa sempre la stessa scheda.
- Dalla II scheda si usano solo le notizie omogenee con la I: niente Tablin (Duel, Nummos, Fagan),
  solo missioni convenzionali. Duello, diplomazia, corruzione e informazioni restano al gioco C.A.A.
- Danni da atterraggio moltiplicati e punti divisi per il livello della nave (livello 0 = 1).
  [CASA] i punti divisi si arrotondano per eccesso; anche i 2 punti di scoperta si dividono.
- Spazi delle navi: Frombola 10, Gladium 12, Spatha 14, Hasta 16.
- [CASA] Gli elettronici non hanno il 5. livello (natura): attivati = aggressivi, disattivati = pacifici.
- Depositi (1) e (3): come Minerali di OZ e Piante Secor, 1 o 3 punti con la raccolta.
- Centri studi elettronici A1, B2, C3: ricerca tecnologica elettronica con (10) sulla tabella della
  II Guida; senza Droide non ci sono programmi elettronici da aggiungere. Disattivati: 1 solo punto.
  I punti negativi si perdono subito.
- Caratteristiche delle razze applicate: Alas e Krets Bork attaccano sempre per primi (Bork sempre
  ostili); Mag ostili riducono a 1 ogni difesa legionaria; Lucrii, Dalmon Kontrol e Insulae hanno un
  F.C. di difesa diverso da quello di attacco; Kontrol attacca solo le navi (F.C. 5 contro Equipaggi);
  Insulae: danni x6; Storrii F.C. 15 o 25 (pari/dispari); Fenic Nores con tutte le caratteristiche
  casuali (10); Fenic Edites raddoppiano gli utili mercantili; Ecques: nessun punto di alleanza con
  personalità 4 o 5; Krets Koron: perdite e danni annullati al decollo con esito pari; Nonons contro
  scudi attivati 5-6 distruggono uno scudo, altrimenti F.C. 5 o 3; Folii, Ecques, Punii Mesos e Balts
  non attaccano le navi; Punii Afor mercantili = pacifici.
- [CASA] Non applicate: la tabella "rottura" delle pietre dei Morions, il blocco degli U.C. maschi
  (Celtes) o femmine (Dalmon Reus): il gioco non conosce il sesso dei comandanti.
- [CASA] Le tavole della II Guida non hanno il legionario di riferimento: le proporzioni nel
  diorama sono stimate dai testi (Storrii giganti, Punii Mesos e Fenic Sures piccoli).

## C.A.A. Tablin: Cohors Ausiliaria Astralis (opzione del menu "Gioco")

Dal regolamento C.A.A. Tablin (pagine 93-102 della ristampa), dalla scheda nave Gladiator e dalle
tabelle di pagina 139.

- Gioco avanzato nello spazio Tablin, a tempo: 15 mosse se non se ne sceglie un altro numero.
  Vince chi ha più punti politici; a parità l'esperienza. Chi è in debito di punti missione
  vede azzerato il punteggio vittoria. Non ci sono gradi né promozioni.
- Gladiator: settore di comando corazzato (U.C. e Droide), settore motori con un J.NA
  indistruttibile (5 parsec), 6 container scelti dall'elenco della scheda (al massimo 3 J.NA in
  tutto). Niente Equipaggi, niente vecchi Mater, niente Ufficiali Specialisti.
- Costi in punti missione dalla scheda nave; per il Mater II vale il regolamento (2 punti, la
  scheda dice 1). La prima dotazione è gratuita; poi si paga ogni pezzo nuovo o da riparare, e
  3 punti per ogni intervento sul Droide. [CASA] Dopo un ritorno di emergenza si tengono punti
  missione, esperienza e politici, ma Gladiator e Droide vanno ricomprati.
- Danni: un esito (6) per danno indica il container colpito. Due container già danneggiati colpiti
  nello stesso turno distruggono la nave. Il container lasciato vuoto da un missile lanciato non
  conta come danneggiato. Scudi SOK 6 l'uno (scafo 2), Laser ZIP 11 7 l'uno.
- Droide: 10 spazi; i colpi (le perdite della tabella B) cadono sugli spazi con un esito (10);
  due colpi su parti già danneggiate nello stesso turno lo fanno esplodere. F.C. in attacco:
  braccia laser 1, braccia lanciamissili 2 (una volta, si ricaricano a bordo), Modulo Laser di
  sbarco 5, Modulo Lanciamissili 5+5 (una volta); difesa 1 (sintopelle) + 3 per braccio scudo +
  5 col Modulo Lanciamissili + 1 col Modulo Laser. [CASA] Il Droide usa da solo i moduli di sbarco
  imbarcati e la personalità dell'U.C. si somma come per gli Equipaggi.
- Programmi BIO, BOT, GEO valgono un punto scienziato ciascuno per gli animali, i vegetali e i
  minerali; EL si somma al dado della ricerca elettronica; ogni Traduttore +1 al fattore alleanza
  (massimo 4); ogni Psico Proiettore +1 all'esito dei punti venerazione; il programma meccanico
  ripara un container a fine turno con un (6) pari o inferiore al numero di MEC. Al massimo
  quattro programmi o traduttori per tipo.
- Missili di bordo: Furor Ignis 25 (disintegra: niente punti), Preciso Optima 10+10. [CASA] Si
  lanciano con il fuoco di bordo, insieme ai laser, contro i bersagli scelti.
- Duplicatore Imago: con un danno, dispari = colpita l'immagine; niente scudi né Droide a terra.
- Computer Mater II: tante informazioni quante se ne vogliono; se un (6) è inferiore al numero
  di richieste del turno, D.N.S. e computer in tilt fino al turno dopo.
- Capto 9: come il Princeps PSI per reti e distorsioni, e in più ferma la rotta un parsec prima
  di una Frattura Temporale; fonde con 1, 2 o 3 (6) e il container resta vuoto.
- Iperspazio (Iperpropulsore): rotta illimitata, niente rischi né avvistamenti lungo il tragitto;
  un punto errore ogni 10 parsec; se il (10), letto 0-9, è inferiore ai punti errore si esce in un
  parsec qualsiasi della rotta. Uscire su un pianeta, su un rischio o fuori dalla Tabula Spatii
  distrugge la nave. [CASA] Lo Spazio Computer sceglie il parsec a caso tra quelli liberi.
- Rischi Tablin: Fratture Temporali (riportano al punto di partenza della rotta; se era un
  pianeta, gli alieni sono ostili e la nave li attende a scudi attivati), Fasce di Meteoriti
  (adiacenti: rotta fino a 5 parsec nessun danno, fino a 10 due, oltre quattro), Mine Elettroniche
  (sparse: nel tragitto successivo nessun avvistamento), Mine Nucleari (un (6) di danni, a catena
  sulle mine adiacenti, poi spariscono). [CASA] Il Buco Nero resta su tutti i livelli; su ogni
  livello lo Spazio Computer aggiunge altri due tipi a caso tra reti, distorsioni e i quattro
  rischi Tablin, almeno a 2 parsec dai pianeti.
- Niente navi aliene. Un Guardiano Orbitale (F.C. = (10)) attacca all'atterraggio e al decollo,
  combattimento contemporaneo sulle tabelle M e N; distrutto all'atterraggio, al decollo non torna.
  Il M.C.A. raddoppia il fuoco contro guardiani e alieni elettronici. Niente rischi di atterraggio
  né radioattività. Si usa solo la II Scheda Informazioni e la II Guida Incontri.
- Punti esperienza: uno per ogni pianeta in cui si è svolta una missione, riuscita o no, al decollo.
- Nuove missioni: richiesta di informazioni (dopo alleanza, commercio o ricerca con almeno un
  punto: il pianeta più vicino entro 10 parsec, senza la rotta); duello (alternativo a ogni altra
  missione; alieno = valore duello + (10), Droide = braccia + personalità + (6); 3 di differenza
  colpisce e dimezza, 4 uccide; [CASA] l'alieno rifiuta con 1 su (6) e il Droide si arrende al
  primo colpo; il valore duello variabile si tira con un (6)).
- Città sotterranee: dopo una missione convenzionale riuscita su un pianeta con vita BIO, l'U.C. a
  piedi (attacco 3, difesa 4) cerca il passaggio: (6) pari o inferiore all'esperienza. Tutta la
  visita avviene nello stesso turno; il turno dopo si riparte. [CASA] La razza: con (6) 1 città
  abbandonata (1 punto politico), 2-3 Duel, 4-5 Nummos, 6 Fagan. [CASA] I quartieri si pescano
  da un mazzo: villaggio 2 taverne, 2 insulae, 2 guarnigioni; piccola città 2-2-2 e un palazzo;
  grande città 3-3-3 e due palazzi.
- Taverna (6 + esperienza, personalità): punti politici; i Fagan raddoppiano a Toroks. Insulae
  (autoproclamazione): esperienza in più solo su quel pianeta, i negativi sono ferite; vietata coi
  Nummos. Guarnigione: attaccano per primi; si combatte finché sono tutti eliminati o si fugge.
  Palazzo: diplomazia (colonna = valore diplomatico: Duel 4, Nummos 3, Fagan (6)), corruzione
  (colonna = (6) dello S.C.; i Duel sono incorruttibili), duello con la guardia (solo Duel,
  valore 10, punti politici). Dopo il palazzo le attività finiscono.
- [CASA] Esiti negativi di taverna e palazzo: si perdono altrettanti punti politici (mai sotto
  zero) e la visita finisce. Ogni ferita toglie 1 agli esiti successivi su quel pianeta; con 4
  ferite l'U.C. sviene e il Droide lo riporta a bordo, dove il centro medico lo cura. I Nummos non
  hanno F.C.: la loro guarnigione vale 5 a soldato.
- [CASA] Tabella corruzione/diplomazia: alcune caselle stampate hanno perso il segno ("-4/2" si
  legge -4/-2; alla riga 4 il "+2/+1" fra -1 e -2 si legge -2/+1).
