// Il terminale del comandante: entra nella stanza, allestisce la nave, dichiara le rotte, agisce sui pianeti.
// Le regole girano sul tavolo (lo Spazio Computer): qui arrivano lo stato pubblico e, velati, i dati di
// questo comandante; i comandi partono come "acts" (s = posto, k = tipo, v = JSON).
import { creaRete, RADICE, svela } from './rete.js';

const q = new URLSearchParams(location.search);
const app = document.getElementById('app');
let rete = null;
let uid = '';
let codice = (q.get('s') || '').toUpperCase();
let slot = -1;
let nome = '';
let posti = {};
let S = null;            // stato pubblico
let V = null;            // la mia vista privata
let tab = 'plancia';
let ultimoErrore = 0;
let avviso = '';
let pagina = 0;
// rotta in preparazione
let seg = [];
let nParsec = 5;
let atterra = false;
let atteggiamento = 0;
let zona = 0;
let decollo = false;
// allestimento e pianeta
let cfg = null;
let nSbarco = -1;
let kBersagli = 0;

const DIREZIONI = { N: [0, -1], NE: [1, -1], E: [1, 0], SE: [1, 1], S: [0, 1], SO: [-1, 1], O: [-1, 0], NO: [-1, -1] };
const NOMI_DIR = { N: 'Nord', NE: 'Nord-Est', E: 'Est', SE: 'Sud-Est', S: 'Sud', SO: 'Sud-Ovest', O: 'Ovest', NO: 'Nord-Ovest', ALTO: 'Alto', BASSO: 'Basso' };
const ATTEGGIAMENTI = ['A - scudi attivati, senza fuoco', 'B - scudi attivati, fuoco Laser', 'C - sbarco di Equipaggi, senza fuoco', 'D - sbarco di Equipaggi che fanno fuoco'];
const ZONE = ['deserto', 'piramide', 'villaggio', 'palude', 'foresta', 'acqua', 'ghiaccio'];
const SPECIALISTI = [['', 'Nessuno'], ['psi', 'Princeps PSI'], ['robur', 'Princeps Robur'], ['geologo', 'Geologo'], ['botanico', 'Botanico'], ['biologo', 'Biologo'], ['sociologo', 'Sociologo'], ['medico', 'Medico']];

function esc(s) { return String(s ?? '').replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c])); }
function atto(k, v) {
  if (!rete || slot < 0) return Promise.resolve();
  return rete.push(`${RADICE}/${codice}/acts`, { s: slot, k, v: JSON.stringify(v ?? '') });
}

// ------------------------------------------------------------------ ingresso
function schermataCodice(msg) {
  app.innerHTML = `<div class="ingresso"><img src="img/icona.png" alt=""><h1>VII LEGIO</h1>
    <p>Scrivi il codice del tavolo (lo vedi sullo schermo del tavolo).</p>
    <input id="cod" maxlength="4" autocomplete="off" style="text-transform:uppercase" value="${esc(codice)}">
    <button class="grande" id="vai">ENTRA</button><div class="avviso">${esc(msg || '')}</div></div>`;
  document.getElementById('vai').onclick = () => {
    codice = document.getElementById('cod').value.trim().toUpperCase();
    if (codice.length === 4) { history.replaceState(null, '', '?s=' + codice + (q.get('rete') ? '&rete=' + q.get('rete') : '')); collega(); }
  };
}

function schermataNome(msg) {
  const salvato = localStorage.getItem('viilegio_nome') || '';
  app.innerHTML = `<div class="ingresso"><img src="img/icona.png" alt=""><h1>VII LEGIO</h1>
    <p>Tavolo <b>${esc(codice)}</b>. Come si chiama il tuo Ufficiale Comandante?</p>
    <input id="nome" maxlength="14" autocomplete="off" value="${esc(nome || salvato)}">
    <button class="grande" id="vai">PRENDI IL COMANDO</button><div class="avviso">${esc(msg || '')}</div></div>`;
  document.getElementById('vai').onclick = () => {
    nome = document.getElementById('nome').value.trim().slice(0, 14);
    if (!nome) return;
    localStorage.setItem('viilegio_nome', nome);
    siediti();
  };
}

async function siediti() {
  const attuali = (await rete.get(`${RADICE}/${codice}/seats`)) || {};
  for (let i = 0; i < 8; i++) {
    if (attuali[i]?.uid === uid) { slot = i; await rete.set(`${RADICE}/${codice}/seats/${i}`, { uid, name: nome }); disegna(); return; }
  }
  if (S && S.fase !== 'attesa') { schermataNome('La partita è già cominciata senza di te.'); return; }
  for (let i = 0; i < 8; i++) {
    if (attuali[i]) continue;
    try {
      await rete.set(`${RADICE}/${codice}/seats/${i}`, { uid, name: nome });
      slot = i;
      rete.set(`${RADICE}/${codice}/members/${uid}`, true).catch(() => {});
      disegna();
      return;
    } catch (e) { /* posto appena preso: provo il successivo */ }
  }
  schermataNome('Il tavolo è al completo.');
}

// ------------------------------------------------------------------ disegno generale
function mioG() {
  if (!S || !S.pub) return -1;
  const i = (S.pub.g || []).findIndex((p) => p.s === slot);
  return i;
}

function disegna() {
  if (!codice) { schermataCodice(); return; }
  if (!S) { app.innerHTML = '<div class="ingresso"><h1>VII LEGIO</h1><p>Collegamento al tavolo...</p></div>'; return; }
  if (slot < 0) { schermataNome(); return; }
  if (S.fase === 'attesa') { sala(); return; }
  const g = mioG();
  if (g < 0) { app.innerHTML = `<div class="ingresso"><h1>VII LEGIO</h1><p>Questa partita è cominciata senza di te: puoi seguirla sullo schermo del tavolo.</p></div>`; return; }
  if (S.provaV) V = S.provaV;
  else { try { V = S.seg && S.seg[slot] ? JSON.parse(svela(S.seg[slot], uid + ':' + codice)) : null; } catch (e) { V = null; } }
  if (!V) { app.innerHTML = '<div class="ingresso"><p>Attendo i dati dello Spazio Computer...</p></div>'; return; }
  if (V.eid && V.eid !== ultimoErrore) { ultimoErrore = V.eid; avviso = V.err || ''; }
  // la rotta in preparazione resta finche' lo Spazio Computer non l'ha accettata
  if (V.mosso || V.fatto) { seg = []; atterra = false; decollo = false; }
  const pub = S.pub;
  const chi = pub.g[pub.turno];
  let h = `<div class="testata"><span class="titolo">VII LEGIO</span>
    <span class="chi">${esc(V.grado)} ${esc(V.nome)} ${V.punti}/${V.promo}</span>
    ${pub.finita ? '<span class="attesa">FINE</span>' : V.turno ? '<span class="turno">TOCCA A TE</span>' : `<span class="attesa">tocca a ${esc(chi ? chi.n : '')}</span>`}</div>
    <div class="corpo">`;
  if (tab === 'plancia') h += plancia();
  else if (tab === 'rotta') h += '<div class="pannello"><div class="carta" id="carta"><canvas id="tela"></canvas></div><div class="riga"><button data-k="liv" data-v="-1">Sopra</button><button data-k="liv" data-v="1">Sotto</button><button data-k="centra">Centra</button></div></div>';
  else h += diarioHtml();
  h += `</div><div class="linguette">
    <button data-k="tab" data-v="plancia" class="${tab === 'plancia' ? 'att' : ''}">PLANCIA</button>
    <button data-k="tab" data-v="rotta" class="${tab === 'rotta' ? 'att' : ''}">ROTTA</button>
    <button data-k="tab" data-v="diario" class="${tab === 'diario' ? 'att' : ''}">DIARIO</button></div>`;
  app.innerHTML = h;
  if (tab === 'rotta') carta.monta(document.getElementById('carta'), document.getElementById('tela'));
  if (tab === 'diario') riempiDiario();
}

function sala() {
  const elenco = Object.keys(posti).sort((a, b) => a - b).map((k) => `<div>${esc(posti[k]?.name)}${Number(k) === slot ? ' (tu)' : ''}</div>`).join('');
  const primo = Math.min(...Object.keys(posti).map(Number));
  app.innerHTML = `<div class="ingresso"><h1>VII LEGIO</h1>
    <div class="box"><h2>Ufficiali Comandanti a bordo</h2>${elenco}</div>
    <div class="box"><p>Sei dentro, ${esc(nome)}. Quando ci siete tutti, la partita parte dal tavolo${primo === slot ? ' o da qui' : ''}.</p></div>
    ${primo === slot ? '<button class="grande" data-k="via">INIZIA L\'ESPLORAZIONE</button>' : ''}</div>`;
}

// ------------------------------------------------------------------ plancia
function plancia() {
  let h = '<div class="pannello">';
  if (S.pub.finita) {
    const v = S.pub.g[S.pub.vinc];
    h += `<div class="box"><h2>PARTITA FINITA</h2><p>Vince ${esc(v ? v.n : '')}. Nel diario ora ci sono anche i messaggi segreti.</p></div></div>`;
    return h;
  }
  if (!V.turno) {
    h += `<div class="box"><h2>IN ATTESA</h2><p>Tocca a ${esc(S.pub.g[S.pub.turno]?.n || '')}. Quando sarà il tuo turno il telefono te lo dirà.</p></div>${riassuntoNave()}</div>`;
    return h;
  }
  if (V.stato === 'base' && V.allestire) h += allestimento();
  else if (V.stato === 'agganciato') h += agganciato();
  else if (V.stato === 'pianeta') h += pianeta();
  else h += volo();
  h += `<div class="avviso">${esc(avviso)}</div></div>`;
  return h;
}

function riassuntoNave() {
  if (!V.nave || !V.nave.e) return `<div class="box tenue">Nave tipo ${esc(V.scafo.nome)} da allestire.</div>`;
  const n = V.nave;
  const uomini = n.e.reduce((a, b) => a + b, 0);
  return `<div class="box"><h3>${esc(V.scafo.nome.toUpperCase())}</h3><p>${uomini} uomini in ${n.e.length} Equipaggi, scudi ${n.scudi}, Laser ${n.laser}, radar ${n.radar}, computer ${n.computer}, serbatoi ${n.serbatoi}${n.tot ? ', Tot 100% ' + n.tot : ''}.</p></div>`;
}

function contatore(nome, chiave, val, min, max) {
  return `<div class="contatore"><span class="nome">${esc(nome)}</span><button data-k="cfg" data-c="${chiave}" data-v="-1" ${val <= min ? 'disabled' : ''}>-</button><span class="val">${val}</span><button data-k="cfg" data-c="${chiave}" data-v="1" ${val >= max ? 'disabled' : ''}>+</button></div>`;
}

function allestimento() {
  const s = V.scafo;
  if (!cfg) cfg = { e: s.min_e, scudi: 1, laser: 1, radar: 2, computer: 1, serbatoi: 2, tot: 0, zip3: 0, ho12: 0, sil4: 0, pers: V.pers || 0, us: 0, us_val: 1 };
  const usati = cfg.e + cfg.scudi + cfg.laser + cfg.radar + cfg.computer + cfg.serbatoi + cfg.tot + cfg.zip3 + cfg.ho12 + cfg.sil4;
  let h = `<h2>ALLESTIMENTO ${esc(s.nome.toUpperCase())}</h2><p class="${usati > s.spazi ? 'rosso' : ''}">Spazi ${usati} su ${s.spazi}. Minimo ${s.min_e} Equipaggi, max ${s.max_radar} radar, max ${s.max_serb} serbatoi da ${s.spinta} parsec.</p><div class="griglia">`;
  h += contatore('Equipaggi', 'e', cfg.e, 0, 30) + contatore('Scudi', 'scudi', cfg.scudi, 0, 30) + contatore('Laser', 'laser', cfg.laser, 0, 30)
    + contatore('Radar', 'radar', cfg.radar, 0, 3) + contatore('Computer', 'computer', cfg.computer, 0, 30) + contatore('Serbatoi', 'serbatoi', cfg.serbatoi, 0, 5)
    + contatore('Modulo ZIP 3', 'zip3', cfg.zip3, 0, 30) + contatore('Modulo HO 12', 'ho12', cfg.ho12, 0, 30) + contatore('Modulo SIL 4', 'sil4', cfg.sil4, 0, 30);
  if (s.tot) h += contatore('Tot 100%', 'tot', cfg.tot, 0, 5);
  if (V.esterno && !V.pers_scelta) h += contatore('Personalità 0-5', 'pers', cfg.pers, 0, 5);
  h += '</div>';
  if (V.esterno) {
    h += `<div class="riga"><select data-k="us">${SPECIALISTI.map(([k, n], i) => `<option value="${i}" ${cfg.us === i ? 'selected' : ''}>Specialista: ${esc(n)}</option>`).join('')}</select>
      ${cfg.us >= 3 && cfg.us <= 6 ? contatore('Valore', 'us_val', cfg.us_val, 1, 4) : ''}</div>`;
  }
  h += '<button class="grande" data-k="allestisci">CONFERMA ALLESTIMENTO</button>';
  return h;
}

function cfgMotore() {
  const moduli = [];
  for (const a of ['zip3', 'ho12', 'sil4']) for (let i = 0; i < cfg[a]; i++) moduli.push(a);
  const out = { e: cfg.e, scudi: cfg.scudi, laser: cfg.laser, radar: cfg.radar, computer: cfg.computer, serbatoi: cfg.serbatoi, tot: cfg.tot, moduli, pers: cfg.pers };
  if (cfg.us > 0) out.us = { tipo: SPECIALISTI[cfg.us][0], val: cfg.us_val };
  return out;
}

function testoRotta() { return seg.length ? seg.map((s) => `${s.n} ${NOMI_DIR[s.dir]}`).join(' + ') : 'nessuna'; }
function costo() { return seg.reduce((a, s) => a + s.n * (s.dir === 'ALTO' || s.dir === 'BASSO' ? 4 : 1), 0); }

function costruttore() {
  const c = costo();
  const b = ['NO', 'N', 'NE', 'O', '', 'E', 'SO', 'S', 'SE'].map((d) => d ? `<button data-k="dir" data-v="${d}">${d}</button>` : `<div class="centro">${nParsec}</div>`).join('');
  let h = `<div class="riga" style="align-items:flex-start"><div class="bussola" style="flex:none">${b}</div>
    <div style="display:flex;flex-direction:column;gap:4px">${`<div class="contatore"><span class="nome">Parsec per tratto</span><button data-k="np" data-v="-1">-</button><span class="val">${nParsec}</span><button data-k="np" data-v="1">+</button></div>`}
    <div class="riga"><button data-k="dir" data-v="ALTO">ALTO</button><button data-k="dir" data-v="BASSO">BASSO</button></div>
    <div class="riga"><button data-k="togli">Togli</button><button data-k="azzera">Azzera</button></div></div></div>
    <div class="rotta ${c > V.parsec ? 'rosso' : ''}">Rotta: ${esc(testoRotta())} (${c} parsec su ${V.parsec})</div>
    <button data-k="atterra" class="${atterra ? 'si' : ''}">${atterra ? 'Rotta di atterraggio: SI' : 'Rotta di atterraggio: no'}</button>`;
  if (atterra) {
    h += `<select data-k="att">${ATTEGGIAMENTI.map((a, i) => `<option value="${i}" ${i === atteggiamento ? 'selected' : ''}>${esc(a)}</option>`).join('')}</select>`;
    if (V.esterno) h += `<select data-k="zona">${ZONE.map((z, i) => `<option value="${i}" ${i === zona ? 'selected' : ''}>Zona a scelta: ${z}</option>`).join('')}</select>`;
  }
  return h;
}

function atteggiamentoScelto() {
  const completi = [];
  (V.nave.e || []).forEach((u, i) => { if (u >= 3) completi.push(i); });
  const az = [{ tipo: 'attendi', scudi: true }, { tipo: 'fuoco', con: 'nave', k: 0, scudi: true },
    { tipo: 'sbarca', equipaggi: completi }, { tipo: 'fuoco', con: 'equipaggi', equipaggi: completi, k: 0 }][atteggiamento];
  az.zona = ZONE[zona];
  return az;
}

function volo() {
  let h = `<h2>${V.stato === 'base' ? 'AL PIANETA BASE' : 'IN VOLO'}</h2>`;
  if (!V.mosso && !V.fatto) h += costruttore();
  const info = (V.visti || []).filter((p) => !p.completo && !p.base).slice(0, 4);
  if (info.length) {
    h += `<div class="riga"><span class="tenue" style="flex:none">Computer ${V.info_usate}/${V.nave.computer}</span>${info.map((p) => `<button data-k="info" data-v="${p.pid}" ${V.info_usate >= V.nave.computer ? 'disabled' : ''}>Info ${p.pid + 1}</button>`).join('')}</div>`;
  }
  if (V.nave.tot > 0 && !V.mosso && !V.fatto) {
    const bers = (V.visti || []).filter((p) => !p.base).slice(0, 3);
    if (bers.length) h += `<div class="riga">${bers.map((p) => `<button data-k="tot" data-v="${p.pid}">Tot 100% su ${p.pid + 1}</button>`).join('')}</div>`;
  }
  h += '<div class="riga">';
  if (!V.mosso && !V.fatto) h += '<button data-k="rotta">ESEGUI LA ROTTA</button>';
  h += '<button data-k="fine">FINE TURNO</button>';
  if (V.stato !== 'base') h += '<button data-k="salv">Salvataggio</button>';
  return h + '</div>';
}

function agganciato() {
  const a = V.alieno || {};
  let h = `<h2 class="rosso">AGGANCIATO: NAVE ${esc((a.nome || '').toUpperCase())}</h2><p>Attacco ${a.att}, difesa ${a.dif}. Ti sganci con 5 o 6.</p>`;
  if (!V.fatto) h += '<div class="riga"><button data-k="aggancio" data-v="0">Fuoco Laser</button><button data-k="aggancio" data-v="1">Fuoco e sganciamento</button></div>';
  return h + '<div class="riga"><button data-k="fine">FINE TURNO</button><button data-k="salv">Salvataggio</button></div>';
}

// Illustrazione della serie scelta sul tavolo; se in quella serie manca, quella originale.
function illustrazione(cat, id) {
  if (!id) return '';
  const serie = String((S && S.pub && S.pub.gr) || 'originale').replace(/[^a-z0-9_-]/gi, '');
  const id2 = String(id).replace(/[^a-z0-9_-]/gi, '');
  const orig = `grafica/originale/${cat}/${id2}.webp`;
  return `<img class="illustrazione" alt="" src="grafica/${serie}/${cat}/${id2}.webp" onerror="this.onerror=null;this.src='${orig}'">`;
}

function pianeta() {
  const P = V.pianeta;
  let h = `<h2>PIANETA ${P.id + 1}</h2>`;
  const img = illustrazione('creature', P.cid);
  h += img ? `<div class="incontro">${img}<p>${esc(P.testo)} A terra ${P.a_terra} uomini. Punti da riportare ${P.punti}.</p></div>`
    : `<p style="font-size:14px">${esc(P.testo)} A terra ${P.a_terra} uomini. Punti da riportare ${P.punti}.</p>`;
  if (V.fatto) return h + '<div class="riga"><button data-k="fine">FINE TURNO</button><button data-k="salv">Salvataggio</button></div>';
  if (decollo) {
    return h + costruttore() + '<div class="riga"><button data-k="decolla">ESEGUI IL DECOLLO</button><button data-k="nodecollo">Annulla</button></div>';
  }
  if (nSbarco < 0 || nSbarco > P.completi.length) nSbarco = P.completi.length;
  h += `<div class="contatori">${`<div class="contatore"><span class="nome">Equipaggi da sbarcare</span><button data-k="ns" data-v="-1">-</button><span class="val">${nSbarco}</span><button data-k="ns" data-v="1">+</button></div>`}
    ${`<div class="contatore"><span class="nome">Bersagli (0 tutti)</span><button data-k="kb" data-v="-1">-</button><span class="val">${kBersagli}</span><button data-k="kb" data-v="1">+</button></div>`}</div>
    <div class="griglia azioni">${P.azioni.map((a, i) => `<button data-k="az" data-v="${i}" ${a.motivo ? 'disabled' : ''}>${esc(a.n)}</button>`).join('')}</div>
    <div class="riga"><button data-k="sidecollo">DECOLLO</button><button data-k="fine">FINE TURNO</button><button data-k="salv">Salvataggio</button></div>`;
  return h;
}

// ------------------------------------------------------------------ diario
function diarioHtml() {
  return '<div class="pannello"><div class="diario" id="diario"></div><div class="riga"><button data-k="pag" data-v="1">Precedenti</button><button data-k="pag" data-v="0">Ultimi</button></div></div>';
}
function riempiDiario() {
  const box = document.getElementById('diario');
  const voci = V.diario || [];
  pagina = Math.max(0, Math.min(pagina, voci.length - 1));
  const fine = voci.length - pagina;
  box.innerHTML = '';
  // riempie dal messaggio piu' recente all'indietro finche' c'e' posto
  for (let i = fine - 1; i >= 0; i--) {
    const d = document.createElement('div');
    d.innerHTML = `<b>M${voci[i].m}</b>${esc(voci[i].t)}`;
    box.insertBefore(d, box.firstChild);
    if (box.scrollHeight > box.clientHeight) { if (box.children.length > 1) box.removeChild(d); break; }
  }
  diarioMostrati = Math.max(1, box.children.length);
}
let diarioMostrati = 1;

// ------------------------------------------------------------------ foglio di rotta
// la mappa "stimata": ricostruita dalle rotte dichiarate e dagli avvistamenti, come sulla carta
function stima() {
  let pos = [0, 0, 0];
  const tratte = [];
  const pianeti = {};
  const bordi = {};
  for (const voce of V.foglio || []) {
    if (voce.reset) { pos = [0, 0, 0]; continue; }
    const limite = voce.noti >= 0 ? voce.noti : 1e9;
    let fatti = 0;
    const aParsec = { 0: pos.slice() };
    const punti = [pos.slice()];
    let fermo = false;
    for (const s of voce.seg) {
      for (let i = 0; i < s.n; i++) {
        const c = s.dir === 'ALTO' || s.dir === 'BASSO' ? 4 : 1;
        if (fatti + c > limite) { fermo = true; break; }
        if (s.dir === 'ALTO') pos[2] -= 1;
        else if (s.dir === 'BASSO') pos[2] += 1;
        else { pos[0] += DIREZIONI[s.dir][0]; pos[1] += DIREZIONI[s.dir][1]; }
        fatti += c;
        aParsec[fatti] = pos.slice();
        punti.push(pos.slice());
      }
      if (fermo) break;
    }
    tratte.push(punti);
    for (const a of voce.avv || []) {
      const da = aParsec[a.i] || pos;
      pianeti[a.pid] = [da[0] + a.dx, da[1] + a.dy, da[2]];
    }
    if (voce.att !== undefined && pianeti[voce.att]) pos = pianeti[voce.att].slice();
    if (voce.limite) {  // bordo della zona da esplorare toccato
      if (voce.limite.dx) bordi['x' + (voce.limite.dx > 0 ? '+' : '-')] = pos[0] + 0.5 * voce.limite.dx;
      if (voce.limite.dy) bordi['y' + (voce.limite.dy > 0 ? '+' : '-')] = pos[1] + 0.5 * voce.limite.dy;
    }
  }
  return { pos, tratte, pianeti, bordi };
}

const carta = {
  scala: 22, cx: 0, cy: 0, liv: 0, centrata: false, tocchi: new Map(),
  monta(div, tela) {
    this.div = div; this.tela = tela;
    const st = stima();
    if (!this.centrata) { this.cx = st.pos[0]; this.cy = st.pos[1]; this.liv = st.pos[2]; this.centrata = true; }
    tela.onpointerdown = (e) => { tela.setPointerCapture(e.pointerId); this.tocchi.set(e.pointerId, [e.clientX, e.clientY]); };
    tela.onpointermove = (e) => {
      if (!this.tocchi.has(e.pointerId)) return;
      const prima = this.tocchi.get(e.pointerId);
      if (this.tocchi.size >= 2) {
        const altro = [...this.tocchi.entries()].find(([k]) => k !== e.pointerId)[1];
        const d0 = Math.hypot(prima[0] - altro[0], prima[1] - altro[1]);
        const d1 = Math.hypot(e.clientX - altro[0], e.clientY - altro[1]);
        if (d0 > 1) this.scala = Math.max(6, Math.min(50, this.scala * d1 / d0));
      } else {
        this.cx -= (e.clientX - prima[0]) / this.scala;
        this.cy -= (e.clientY - prima[1]) / this.scala;
      }
      this.tocchi.set(e.pointerId, [e.clientX, e.clientY]);
      this.disegna();
    };
    const fine = (e) => this.tocchi.delete(e.pointerId);
    tela.onpointerup = fine; tela.onpointercancel = fine;
    tela.onwheel = (e) => { e.preventDefault(); this.scala = Math.max(6, Math.min(50, this.scala * (e.deltaY < 0 ? 1.12 : 1 / 1.12))); this.disegna(); };
    this.disegna();
  },
  disegna() {
    const t = this.tela; if (!t) return;
    const r = this.div.getBoundingClientRect();
    const dpr = window.devicePixelRatio || 1;
    t.width = r.width * dpr; t.height = r.height * dpr;
    const c = t.getContext('2d');
    c.setTransform(dpr, 0, 0, dpr, 0, 0);
    c.fillStyle = '#131316'; c.fillRect(0, 0, r.width, r.height);
    const sc = (x, y) => [r.width / 2 + (x - this.cx) * this.scala, r.height / 2 + (y - this.cy) * this.scala];
    // griglia
    const mx = r.width / 2 / this.scala + 1; const my = r.height / 2 / this.scala + 1;
    if (this.scala >= 8) {
      for (let x = Math.floor(this.cx - mx); x <= this.cx + mx; x++) {
        c.strokeStyle = x % 5 === 0 ? 'rgba(255,255,255,.10)' : 'rgba(255,255,255,.04)';
        const [a] = sc(x - 0.5, 0); c.beginPath(); c.moveTo(a, 0); c.lineTo(a, r.height); c.stroke();
      }
      for (let y = Math.floor(this.cy - my); y <= this.cy + my; y++) {
        c.strokeStyle = y % 5 === 0 ? 'rgba(255,255,255,.10)' : 'rgba(255,255,255,.04)';
        const [, b] = sc(0, y - 0.5); c.beginPath(); c.moveTo(0, b); c.lineTo(r.width, b); c.stroke();
      }
    }
    const st = stima();
    for (const kk in st.bordi) {  // lati rossi della zona da esplorare
      const v = st.bordi[kk];
      c.strokeStyle = '#e0452f'; c.lineWidth = 3; c.beginPath();
      if (kk[0] === 'x') { const [a] = sc(v, 0); c.moveTo(a, 0); c.lineTo(a, r.height); }
      else { const [, b] = sc(0, v); c.moveTo(0, b); c.lineTo(r.width, b); }
      c.stroke();
    }
    for (const p of st.tratte) {
      for (let i = 1; i < p.length; i++) {
        if (p[i][2] !== p[i - 1][2]) continue;
        const qui = p[i][2] === this.liv;
        c.strokeStyle = qui ? '#f2c21a' : 'rgba(255,255,255,.13)'; c.lineWidth = qui ? 2 : 1;
        const a = sc(p[i - 1][0], p[i - 1][1]); const b = sc(p[i][0], p[i][1]);
        c.beginPath(); c.moveTo(a[0], a[1]); c.lineTo(b[0], b[1]); c.stroke();
      }
    }
    c.font = '13px Testo, sans-serif';
    if (this.liv === 0) {
      const b = sc(0, 0); c.strokeStyle = '#f2c21a'; c.lineWidth = 2; c.strokeRect(b[0] - 9, b[1] - 9, 18, 18);
      c.fillStyle = '#f2c21a'; c.fillText('B', b[0] - 4, b[1] + 5);
    }
    for (const [pid, p] of Object.entries(st.pianeti)) {
      if (p[2] !== this.liv) continue;
      const n = (V.noti || {})[pid] || {};
      if (n.b) continue;
      const s = sc(p[0], p[1]);
      const col = n.n ? '#7d7d82' : '#e9e6df';
      c.fillStyle = col; c.beginPath(); c.arc(s[0], s[1], 7, 0, 7); c.fill();
      c.fillStyle = '#131316'; c.beginPath(); c.arc(s[0], s[1], 4.5, 0, 7); c.fill();
      c.fillStyle = col; c.fillText(`${Number(pid) + 1}${n.t ? ' ' + n.t : ''}${n.n ? ' noto' : ''}`, s[0] + 10, s[1] + 5);
    }
    if (st.pos[2] === this.liv) {
      const n = sc(st.pos[0], st.pos[1]);
      c.fillStyle = '#fff'; c.beginPath(); c.moveTo(n[0], n[1] - 10); c.lineTo(n[0] + 8, n[1] + 8); c.lineTo(n[0] - 8, n[1] + 8); c.fill();
    }
    c.fillStyle = 'rgba(255,255,255,.55)';
    c.fillText(this.liv === 0 ? 'Livello della base' : `Livello stimato ${this.liv > 0 ? '-' : '+'}${Math.abs(this.liv)} rispetto alla base`, 8, r.height - 8);
  },
};

// ------------------------------------------------------------------ comandi
app.addEventListener('click', (ev) => {
  const b = ev.target.closest('[data-k]');
  if (!b || b.tagName === 'SELECT') return;
  const k = b.dataset.k; const v = b.dataset.v;
  avviso = '';
  switch (k) {
    case 'tab': tab = v; break;
    case 'via': atto('via', ''); return;
    case 'liv': carta.liv += Number(v); carta.disegna(); return;
    case 'centra': carta.centrata = false; break;
    case 'pag': pagina = Number(v) ? pagina + diarioMostrati : 0; riempiDiario(); return;
    case 'cfg': cfg[b.dataset.c] = Math.max(0, cfg[b.dataset.c] + Number(v)); break;
    case 'allestisci': atto('allestisci', cfgMotore()); cfg = null; break;
    case 'dir': {
      const n = v === 'ALTO' || v === 'BASSO' ? 1 : nParsec;
      if (seg.length && seg[seg.length - 1].dir === v) seg[seg.length - 1].n += n; else seg.push({ n, dir: v });
      break;
    }
    case 'np': nParsec = Math.max(1, Math.min(Math.max(1, V.parsec), nParsec + Number(v))); break;
    case 'togli': seg.pop(); break;
    case 'azzera': seg = []; break;
    case 'atterra': atterra = !atterra; break;
    case 'rotta':
      if (!seg.length) { avviso = 'Dichiara almeno un tratto di rotta.'; break; }
      atto('rotta', { seg, atterra, att: atterra ? atteggiamentoScelto() : {} });
      break;
    case 'info': atto('info', Number(v)); break;
    case 'tot': atto('tot', Number(v)); break;
    case 'fine': atto('fine', ''); seg = []; atterra = false; decollo = false; nSbarco = -1; kBersagli = 0; tab = 'plancia'; break;
    case 'salv': if (confirm('Abbandonare la nave? Torni alla base con un grado in meno e 0 punti.')) atto('salvataggio', ''); break;
    case 'aggancio': atto('aggancio', v === '1'); break;
    case 'ns': nSbarco = Math.max(0, Math.min(V.pianeta.completi.length, nSbarco + Number(v))); break;
    case 'kb': kBersagli = Math.max(0, Math.min(V.pianeta.n_alieni, kBersagli + Number(v))); break;
    case 'az': {
      const az = JSON.parse(JSON.stringify(V.pianeta.azioni[Number(v)].az));
      if (az.equipaggi === 'E') az.equipaggi = V.pianeta.completi.slice(0, nSbarco);
      if (az.k === 'K') az.k = kBersagli;
      if (az.tipo === 'riatterra') az.zona = ZONE[zona];
      atto('pianeta', az);
      break;
    }
    case 'sidecollo': decollo = true; seg = []; break;
    case 'nodecollo': decollo = false; break;
    case 'decolla':
      if (!seg.length) { avviso = 'Per decollare dichiara una rotta.'; break; }
      atto('pianeta', { tipo: 'decolla', segmenti: seg, atterra, atteggiamento: atterra ? atteggiamentoScelto() : {} });
      break;
    default: return;
  }
  disegna();
});
app.addEventListener('change', (ev) => {
  const s = ev.target;
  if (s.dataset.k === 'att') atteggiamento = Number(s.value);
  else if (s.dataset.k === 'zona') zona = Number(s.value);
  else if (s.dataset.k === 'us') { cfg.us = Number(s.value); disegna(); }
});
window.addEventListener('resize', () => { if (tab === 'rotta') carta.disegna(); if (tab === 'diario') riempiDiario(); });

// ------------------------------------------------------------------ avvio
async function collega() {
  if (q.has('prova')) {
    // solo per le verifiche: una vista dello Spazio Computer gia' pronta, senza rete
    const d = await (await fetch(q.get('prova'))).json();
    slot = 0; nome = d.v.nome; codice = 'PROV';
    S = { fase: 'gioco', pub: d.pub, provaV: d.v };
    tab = q.get('tab') || 'plancia';
    disegna();
    return;
  }
  if (!codice) { schermataCodice(); return; }
  app.innerHTML = '<div class="ingresso"><h1>VII LEGIO</h1><p>Collegamento...</p></div>';
  try {
    if (!rete) { rete = creaRete(); uid = await rete.init(); }
  } catch (e) { schermataCodice('Non riesco a collegarmi: ' + (e?.message || e)); return; }
  const host = await rete.get(`${RADICE}/${codice}/host`);
  if (!host) { schermataCodice('Nessun tavolo con questo codice.'); return; }
  rete.on(`${RADICE}/${codice}/seats`, (v) => {
    posti = v || {};
    let trovato = -1;
    for (const k of Object.keys(posti)) if (posti[k]?.uid === uid) trovato = Number(k);
    if (trovato >= 0 && !nome) nome = posti[trovato].name || '';
    if (trovato !== slot) { slot = trovato; }
    disegna();
  });
  rete.on(`${RADICE}/${codice}/game`, (v) => {
    try { S = typeof v === 'string' ? JSON.parse(v) : null; } catch (e) { S = null; }
    if (!S) S = { fase: 'attesa' };
    disegna();
  });
}
collega();
