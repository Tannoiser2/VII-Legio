// Ponte tra il tavolo (Godot, versione web) e il resto: stanza su Firebase, telefoni, salvataggi, QR code.
// Godot lo usa con JavaScriptBridge.get_interface("VL"). Tutto passa come testo JSON.
// Stanza (regola comune della ludoteca): viilegio/rooms/<CODICE> con host, created, status, game (stato
// pubblico scritto solo dal tavolo, con i segreti di ogni comandante velati), seats/<n> (uid, name),
// members/<uid> e acts/<chiave> (le scelte dei telefoni: s = posto, k = tipo, v = JSON).
// Partita in corso e settori dell'editor: viilegio/salvataggi/<uid> (stato, settori).
import { creaRete, nuovoCodice, RADICE, SALVATAGGI } from './rete.js';

const coda = [];
const q = new URLSearchParams(location.search);
let rete = null;
let codice = '';
let stacca = [];
const archivio = {};
let lettura = null;
// legge una volta sola l'archivio su Firebase, prima di qualsiasi scrittura (per non cancellare l'altra voce)
function leggiArchivio() {
  if (!lettura) {
    lettura = pronta().then(() => rete.get(`${SALVATAGGI}/${rete.uid}`)).then((v) => {
      try { for (const [k, x] of Object.entries(JSON.parse(v?.stato || '{}'))) if (!(k in archivio)) archivio[k] = x; } catch (e) { /* ok */ }
    }).catch((e) => console.warn(e));
  }
  return lettura;
}

function base() {
  return location.href.split('?')[0].split('#')[0].replace(/index\.html$/, '');
}
let avvio = null;
function pronta() {
  if (!avvio) { const r = creaRete(); avvio = r.init().then(() => { rete = r; return r; }); }
  return avvio;
}

window.VL = {
  codice() { return codice; },
  preleva() {
    if (!coda.length) return '[]';
    const s = JSON.stringify(coda);
    coda.length = 0;
    return s;
  },
  // apre la stanza; riprendi = codice di una stanza gia' nostra (partita interrotta)
  async avvia(riprendi) {
    try {
      await pronta();
      for (const f of stacca) { try { f(); } catch (e) { /* ok */ } }
      stacca = [];
      let c = '';
      if (riprendi) {
        const h = await rete.get(`${RADICE}/${riprendi}/host`);
        if (h === rete.uid || h === null) c = riprendi;
      }
      if (!c) {
        for (let i = 0; i < 30 && !c; i++) {
          const k = nuovoCodice();
          const h = await rete.get(`${RADICE}/${k}/host`);
          if (!h) c = k;
        }
      }
      await rete.set(`${RADICE}/${c}/host`, rete.uid);
      await rete.set(`${RADICE}/${c}/created`, Date.now());
      await rete.set(`${RADICE}/${c}/status`, 'attesa');
      codice = c;
      const url = base() + 'telefono.html?s=' + c + (q.get('rete') === 'locale' ? '&rete=locale' : '');
      coda.push({ e: 'stanza', codice: c, url, uid: rete.uid });
      const posto = (k, v) => coda.push({ e: 'posto', i: Number(k), uid: v?.uid || '', nome: v?.name || '' });
      stacca.push(rete.onFigli(`${RADICE}/${c}/seats`, {
        aggiunto: posto, cambiato: posto,
        tolto: (k) => coda.push({ e: 'via', i: Number(k) }),
      }));
      stacca.push(rete.onFigli(`${RADICE}/${c}/acts`, {
        aggiunto: (k, v) => {
          if (v && v.k) coda.push({ e: 'azione', id: k, s: Number(v.s), k: v.k, v: v.v || '' });
          rete.remove(`${RADICE}/${c}/acts/${k}`).catch(() => {});
        },
      }));
    } catch (e) {
      console.error(e);
      coda.push({ e: 'errore', msg: String(e?.message || e) });
    }
  },
  stato(j) { if (rete && codice) rete.set(`${RADICE}/${codice}/game`, j).catch((e) => console.warn(e)); },
  fase(s) { if (rete && codice) rete.set(`${RADICE}/${codice}/status`, s).catch((e) => console.warn(e)); },
  caccia(i) { if (rete && codice) rete.remove(`${RADICE}/${codice}/seats/${i}`).catch((e) => console.warn(e)); },
  // salvataggi (partita in corso e settori dell'editor): su Firebase, nella forma comune ai giochi della
  // ludoteca (salvataggi/<uid> = { stato: testo }), e come copia nel browser
  salva(chiave, j) {
    try { if (j) localStorage.setItem('viilegio_' + chiave, j); else localStorage.removeItem('viilegio_' + chiave); } catch (e) { /* ok */ }
    archivio[chiave] = j || '';
    leggiArchivio().then(() => rete.set(`${SALVATAGGI}/${rete.uid}`, { stato: JSON.stringify(archivio) })).catch((e) => console.warn(e));
  },
  async carica(chiave) {
    let j = '';
    try {
      await leggiArchivio();
      j = archivio[chiave] || '';
    } catch (e) { console.warn(e); }
    if (!j) { try { j = localStorage.getItem('viilegio_' + chiave) || ''; } catch (e) { /* ok */ } }
    if (j) archivio[chiave] = j;
    coda.push({ e: 'caricato', chiave, j });
  },
  schermoIntero() {
    const d = document.documentElement;
    try {
      if (document.fullscreenElement || document.webkitFullscreenElement) (document.exitFullscreen || document.webkitExitFullscreen).call(document);
      else (d.requestFullscreen || d.webkitRequestFullscreen).call(d);
    } catch (e) { /* ok */ }
  },
  qr(testo) {
    /* global qrcode */
    try {
      const qq = qrcode(0, 'M');
      qq.addData(testo);
      qq.make();
      const n = qq.getModuleCount();
      let s = '';
      for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) s += qq.isDark(y, x) ? '1' : '0';
      return s;
    } catch (e) { return ''; }
  },
  scarica(nome, testo) {
    try {
      const a = document.createElement('a');
      a.href = URL.createObjectURL(new Blob([testo], { type: 'application/json' }));
      a.download = nome;
      document.body.appendChild(a); a.click(); a.remove();
    } catch (e) { console.warn(e); }
  },
};
