// Suelos y paredes del castillo (2026-12-01, Matias: «monta la mezcla»).
//
// Mezcla dos fuentes: texturas CC0 de verdad (fotos pintadas a mano, fuera del
// repositorio, en _assets_origen/texturas_cc0/) y dibujo vectorial propio:
// - suelos: textura en los calabozos y las cloacas; dibujo propio en la cripta
//   (octogonos lilas) y el salon del trono (ajedrezado vino y negro, con las grietas
//   malditas que brillan en los pisos 11 y 12, como antes);
// - paredes: textura en las cuatro zonas (muro y cara) y, encima de la cara, lo
//   nuestro: cornisa, columnas, ventanucos, desagues, nichos, paneles de oro...
//
// Este script dibuja la parte vectorial en SVG (un suelo por piso de la cripta y el
// trono, y lo de encima de la cara de cada piso) y luego llama a Godot con
// componer_suelos_paredes.gd, que abre las texturas, las tine, les pone la luz, pinta
// los SVG encima y escribe assets/castillo/piso_NN/{suelo,muro,cara}.png y el
// color_suelo de su estilo_borde.tres. Godot pinta los SVG: asi no hace falta
// rsvg-convert ni nada de pip.
//
// Uso, desde la raiz del repositorio:
//   node herramientas/suelos_paredes/generar_suelos_paredes.js
// Godot: la variable GODOT_BIN (el _console.exe) o C:\Tools\Godot.
// OJO: generar_castillo.py tambien escribe suelo.png, muro.png y cara.png (los de
// antes, todo vectorial). Si se vuelve a ejecutar, despues hay que ejecutar este.
//
// Todo empalma: lo que asoma por un borde se repite en el contrario (Lienzo.pon).
const fs = require('fs');
const os = require('os');
const path = require('path');
const { execFileSync } = require('child_process');

const RAIZ = path.resolve(__dirname, '..', '..');
const ORIGEN = process.env.TEXTURAS_ORIGEN || path.resolve(RAIZ, '..', '_assets_origen', 'texturas_cc0');
const GODOT = process.env.GODOT_BIN || 'C:/Tools/Godot/Godot_v4.7.2-stable_win64_console.exe';
const SAL = fs.mkdtempSync(path.join(os.tmpdir(), 'suelos_paredes_'));

function azar(semilla) {
  let a = semilla >>> 0;
  return () => { a = (a + 0x6d2b79f5) >>> 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
}
const n = (v) => v.toFixed(1);
const hex = (c) => [1, 3, 5].map((i) => parseInt(c.slice(i, i + 2), 16));
const aHex = (r) => '#' + r.map((v) => Math.max(0, Math.min(255, Math.round(v))).toString(16).padStart(2, '0')).join('');
const luz = (c, k) => aHex(hex(c).map((v) => (k >= 0 ? v + (255 - v) * k : v * (1 + k))));

class Lienzo {
  constructor(w, h, rx = true, ry = true) { this.w = w; this.h = h; this.rx = rx; this.ry = ry; this.defs = []; this.cuerpo = []; this.id = 0; }
  _degradado(etiqueta, attrs, paradas) {
    const id = 'g' + this.id++;
    this.defs.push(`<${etiqueta} id="${id}" ${attrs}>` + paradas.map(([o, c, a]) => `<stop offset="${o}" stop-color="${c}" stop-opacity="${a ?? 1}"/>`).join('') + `</${etiqueta}>`);
    return `url(#${id})`;
  }
  grad(paradas, vert = true) { return this._degradado('linearGradient', `x1="0" y1="0" x2="${vert ? 0 : 1}" y2="${vert ? 1 : 0}"`, paradas); }
  diag(paradas) { return this._degradado('linearGradient', 'x1="0" y1="0" x2="1" y2="1"', paradas); }
  rad(paradas) { return this._degradado('radialGradient', 'cx="0.5" cy="0.5" r="0.5"', paradas); }
  // Con la caja [x0,y0,x1,y1] de lo que se pone: si se sale por un borde, otra copia
  // entra por el contrario.
  pon(svg, x0, y0, x1, y1) {
    const dx = [0], dy = [0];
    if (this.rx) { if (x0 < 0) dx.push(this.w); if (x1 > this.w) dx.push(-this.w); }
    if (this.ry) { if (y0 < 0) dy.push(this.h); if (y1 > this.h) dy.push(-this.h); }
    for (const a of dx) for (const b of dy) this.cuerpo.push(a || b ? `<g transform="translate(${a} ${b})">${svg}</g>` : svg);
  }
  guarda(nombre) {
    fs.writeFileSync(path.join(SAL, nombre + '.svg'), `<svg xmlns="http://www.w3.org/2000/svg" width="${this.w}" height="${this.h}" viewBox="0 0 ${this.w} ${this.h}"><defs>${this.defs.join('')}</defs>${this.cuerpo.join('\n')}</svg>`);
  }
}
const poli = (p) => 'M ' + p.map(([x, y]) => n(x) + ' ' + n(y)).join(' L ') + ' Z';
function rect(x, y, w, h, r, f, extra = '') { return `<rect x="${n(x)}" y="${n(y)}" width="${n(w)}" height="${n(h)}" rx="${r}" fill="${f}" ${extra}/>`; }

// El camino de una grieta: tramos que tuercen al azar y alguna rama corta.
function trazo(R, x, y, largo, ang) {
  const t = Math.max(3, Math.round(largo / 16)); let px = x, py = y; const puntos = [[x, y]], ramas = [];
  for (let i = 0; i < t; i++) {
    ang += (R() - 0.5) * 1.1; px += Math.cos(ang) * largo / t; py += Math.sin(ang) * largo / t; puntos.push([px, py]);
    if (R() < 0.3) { const b = ang + (R() < 0.5 ? 0.9 : -0.9); ramas.push([[px, py], [px + Math.cos(b) * largo * 0.2, py + Math.sin(b) * largo * 0.2]]); }
  }
  return { puntos, ramas };
}
const camino = (p) => 'M ' + p.map(([x, y]) => n(x) + ' ' + n(y)).join(' L ');
const cajaDe = (p, m) => [Math.min(...p.map((q) => q[0])) - m, Math.min(...p.map((q) => q[1])) - m, Math.max(...p.map((q) => q[0])) + m, Math.max(...p.map((q) => q[1])) + m];

function grieta(R, x, y, largo, ang, color, ancho = 2) {
  const { puntos, ramas } = trazo(R, x, y, largo, ang);
  const d = camino(puntos) + ' ' + ramas.map(camino).join(' ');
  return `<path d="${d}" fill="none" stroke="${color}" stroke-width="${ancho}" stroke-linejoin="round" stroke-linecap="round" opacity="0.75"/>` +
    `<path d="${camino(puntos)}" transform="translate(1.2 1.6)" fill="none" stroke="#ffffff" stroke-width="1" opacity="0.10"/>`;
}
// Las grietas malditas del salon del trono, las de generar_castillo.py: brillan.
// El halo no va con un filtro de desenfoque (no todos los que pintan SVG lo tienen):
// son el mismo trazo mas ancho y mas flojo, varias veces.
function grietaMaldita(L, R, x, y, largo, color, ancho = 1) {
  const { puntos, ramas } = trazo(R, x, y, largo, R() * 6.28);
  const d = camino(puntos) + ' ' + ramas.map(camino).join(' ');
  const linea = (c, w, o) => `<path d="${d}" fill="none" stroke="${c}" stroke-width="${n(w * ancho)}" stroke-linejoin="round" stroke-linecap="round" opacity="${o}"/>`;
  const s = linea(color, 16, 0.10) + linea(color, 10, 0.16) + linea(color, 6, 0.24) + linea('#0a0610', 3.5, 0.9) + linea(luz(color, 0.45), 1.6, 0.95);
  L.pon(s, ...cajaDe(puntos.concat(ramas.flat()), 10 * ancho));
}
// Losa con bisel: luz arriba e izquierda, sombra abajo y a la derecha.
function losa(L, R, x, y, w, h, base, junta, o = {}) {
  const j = o.junta ?? 3.5, r = o.r ?? 7, bis = o.bisel ?? 5;
  const X = x + j, Y = y + j, W = w - 2 * j, H = h - 2 * j;
  const b = luz(base, (R() - 0.5) * (o.varia ?? 0.18));
  let s = rect(X, Y, W, H, r, luz(b, -0.42));
  s += rect(X, Y, W - bis * 0.55, H - bis * 0.8, r, luz(b, 0.2));
  s += rect(X + bis * 0.6, Y + bis * 0.7, W - bis * 1.3, H - bis * 1.7, Math.max(2, r - 2), L.diag([[0, luz(b, 0.08)], [0.55, b], [1, luz(b, -0.12)]]));
  L.pon(s, x - 4, y - 4, x + w + 4, y + h + 4);
}
function musgo(L, R, x, y, r, c) {
  let s = '';
  for (let i = 0; i < 9; i++) { const a = R() * 6.28, d = R() * r, k = r * (0.18 + R() * 0.26); s += `<ellipse cx="${n(x + Math.cos(a) * d)}" cy="${n(y + Math.sin(a) * d * 0.6)}" rx="${n(k)}" ry="${n(k * 0.7)}" fill="${luz(c, (R() - 0.6) * 0.4)}"/>`; }
  L.pon(`<g opacity="0.75">${s}</g>`, x - r * 1.4, y - r * 1.4, x + r * 1.4, y + r * 1.4);
}
function vetas(R, x, y, w, h, color, cuantas) {
  let s = '';
  for (let i = 0; i < cuantas; i++) { const y0 = y + R() * h; s += `<path d="M ${n(x)} ${n(y0)} C ${n(x + w * 0.3)} ${n(y0 + (R() - 0.5) * h * 0.7)} ${n(x + w * 0.6)} ${n(y0 + (R() - 0.5) * h * 0.7)} ${n(x + w)} ${n(y + R() * h)}" fill="none" stroke="${color}" stroke-width="${n(1 + R() * 1.6)}" opacity="${(0.12 + R() * 0.22).toFixed(2)}"/>`; }
  return s;
}

// ---------------------------------------------------------------- SUELOS PROPIOS (1024)
// Las texturas de terracota y marmol que se probaron para la cripta y el trono
// quedaban turbias con el tinte; los dibujos propios se leen mejor.
function sueloCripta(piso, v) {
  const L = new Lienzo(1024, 1024), R = azar(37 + piso * 101), T = 128, k = 34;
  const runas = [0.08, 0.12, 0.18][v], grietas = [0.22, 0.34, 0.28][v];
  L.cuerpo.push(rect(0, 0, 1024, 1024, 0, '#100e15'));
  for (let i = 0; i < 8; i++) for (let j = 0; j < 8; j++) {
    const x = j * T, y = i * T, b = luz('#57516a', (R() - 0.5) * 0.24);
    const oct = (m) => [[x + k + m * 0.4, y + m], [x + T - k - m * 0.4, y + m], [x + T - m, y + k + m * 0.4], [x + T - m, y + T - k - m * 0.4], [x + T - k - m * 0.4, y + T - m], [x + k + m * 0.4, y + T - m], [x + m, y + T - k - m * 0.4], [x + m, y + k + m * 0.4]];
    let s = `<path d="${poli(oct(3))}" fill="${luz(b, -0.45)}"/><path d="${poli(oct(3).map(([a, c]) => [a - 1.5, c - 2.5]))}" fill="${luz(b, 0.2)}"/><path d="${poli(oct(7))}" fill="${L.diag([[0, luz(b, 0.1)], [0.5, b], [1, luz(b, -0.16)]])}"/>`;
    s += vetas(R, x + 12, y + 30, T - 24, T - 60, luz(b, 0.45), 3);
    if (R() < grietas) s += grieta(R, x + 40 + R() * 40, y + 40 + R() * 40, 60, R() * 6.28, luz(b, -0.6));
    if (R() < runas) {
      const cx = x + 64, cy = y + 64; s += `<circle cx="${cx}" cy="${cy}" r="34" fill="${L.rad([[0, '#b98cff', 0.28], [1, '#b98cff', 0]])}"/><g fill="none" stroke="#b98cff" stroke-width="3" opacity="0.75" stroke-linecap="round"><circle cx="${cx}" cy="${cy}" r="24"/><path d="M ${cx} ${cy - 16} L ${cx} ${cy + 16} M ${cx} ${cy - 6} L ${cx + 11} ${cy - 14} M ${cx} ${cy + 2} L ${cx - 11} ${cy - 8}"/></g>`;
    }
    L.pon(s, x - 4, y - 4, x + T + 4, y + T + 4);
    // taco oscuro en el cruce de cuatro octogonos
    const q = luz('#2c2638', (R() - 0.5) * 0.3), m = k - 5; const rombo = (g) => [[x, y - m + g], [x + m - g, y], [x, y + m - g], [x - m + g, y]];
    L.pon(`<path d="${poli(rombo(0))}" fill="${luz(q, -0.4)}"/><path d="${poli(rombo(3).map(([a, c]) => [a, c - 1.5]))}" fill="${luz(q, 0.25)}"/><path d="${poli(rombo(6))}" fill="${q}"/><circle cx="${x}" cy="${y}" r="5" fill="#8d7fa8" opacity="0.7"/>`, x - m, y - m, x + m, y + m);
  }
  L.guarda('suelo_' + String(piso).padStart(2, '0'));
}
function sueloTrono(piso, v) {
  const L = new Lienzo(1024, 1024), R = azar(53 + piso * 101), T = 128; L.cuerpo.push(rect(0, 0, 1024, 1024, 0, '#0b080c'));
  for (let i = 0; i < 8; i++) for (let j = 0; j < 8; j++) {
    const x = j * T, y = i * T, vino = (i + j) % 2 === 0, b = luz(vino ? '#5a1f38' : '#231d29', (R() - 0.5) * 0.18);
    let s = rect(x + 2, y + 2, T - 4, T - 4, 3, luz(b, -0.4)) + rect(x + 2, y + 2, T - 6, T - 7, 3, luz(b, 0.22)) + rect(x + 5, y + 5, T - 11, T - 12, 2, L.diag([[0, luz(b, 0.18)], [0.45, b], [0.55, luz(b, -0.06)], [1, luz(b, -0.2)]]));
    s += vetas(R, x + 6, y + 10, T - 12, T - 20, vino ? '#e58aa0' : '#9a8fb0', 4);
    // reflejo de marmol pulido
    s += `<path d="M ${x + 12} ${y + 52} L ${x + 52} ${y + 12} L ${x + 74} ${y + 12} L ${x + 12} ${y + 74} Z" fill="#ffffff" opacity="0.05"/>`;
    // filete de oro
    s += `<rect x="${x + 14}" y="${y + 14}" width="${T - 28}" height="${T - 28}" fill="none" stroke="#c9983a" stroke-width="2" opacity="${vino ? 0.55 : 0.28}"/>`;
    if (R() < 0.2) s += grieta(R, x + 40 + R() * 40, y + 40 + R() * 40, 60, R() * 6.28, '#080508');
    // con margen: la grieta oscura puede salirse de su baldosa, y en las del borde
    // tiene que entrar por el lado contrario
    L.pon(s, x - 48, y - 48, x + T + 48, y + T + 48);
  }
  for (let i = 0; i < 8; i++) for (let j = 0; j < 8; j++) {
    const x = j * T, y = i * T, gr = (i % 4 === 0 && j % 4 === 0), m = gr ? 26 : 12;
    let s = `<path d="M ${x} ${y - m} L ${x + m} ${y} L ${x} ${y + m} L ${x - m} ${y} Z" fill="#3a2608"/><path d="M ${x} ${y - m + 2} L ${x + m - 2} ${y} L ${x} ${y + m - 3} L ${x - m + 2} ${y} Z" fill="${L.diag([[0, '#ffe39a'], [0.5, '#d8a93e'], [1, '#8a5f18']])}"/>`;
    if (gr) s += `<path d="M ${x} ${y - 14} L ${x + 14} ${y} L ${x} ${y + 14} L ${x - 14} ${y} Z" fill="#7a1830" stroke="#3a2608" stroke-width="2"/><path d="M ${x - 6} ${y - 2} L ${x} ${y - 9} L ${x + 4} ${y - 4} Z" fill="#ff9ab0" opacity="0.7"/>`;
    L.pon(s, x - m, y - m, x + m, y + m);
  }
  // La maldicion, como en los suelos de antes: nada en el 10, y cada vez mas hacia el
  // trono. Antes eran 4 y 6 en una baldosa de 512; esta tiene cuatro veces su
  // superficie, y con la misma cuenta (16 y 24) cubrian el suelo: la mitad.
  const malditas = [0, 8, 12][v];
  for (let i = 0; i < malditas; i++) grietaMaldita(L, R, R() * 1024, R() * 1024, 70 + R() * 60, '#b05cff');
  L.guarda('suelo_' + String(piso).padStart(2, '0'));
}

// ---------------------------------------------------------------- LO DE ENCIMA DE LA CARA (1024 x 72)
// Sin fondo y sin sillares: la piedra es la textura que pone Godot debajo. Solo
// empalma a lo ancho.
function cara(piso, c, sem, extra) {
  const W = 1024, L = new Lienzo(W, 72, true, false), R = azar(sem + piso * 101);
  // sombra que baja de la cornisa y sube del zocalo
  L.cuerpo.push(rect(0, 13, W, 47, 0, L.grad([[0, '#000000', 0.42], [0.3, '#000000', 0.06], [0.75, '#000000', 0.1], [1, '#000000', 0.4]])));
  extra(L, R, c);
  // zocalo
  for (let x = 0; x < W; x += 64) { L.cuerpo.push(rect(x + 1, 58, 62, 13, 2, luz(c.zocalo, -0.35)) + rect(x + 1, 58, 62, 9, 2, luz(c.zocalo, 0.16)) + rect(x + 2, 61, 60, 8, 1, c.zocalo)); }
  // cornisa
  L.cuerpo.push(rect(0, 0, W, 15, 0, luz(c.cornisa, -0.5)) + rect(0, 0, W, 11, 0, c.cornisa) + rect(0, 0, W, 3.5, 0, luz(c.cornisa, 0.4)));
  for (let x = 0; x < W; x += 32) L.cuerpo.push(rect(x + 6, 9, 18, 8, 1, luz(c.cornisa, -0.3)) + rect(x + 6, 9, 18, 4, 1, luz(c.cornisa, 0.05)));
  if (c.filete) L.cuerpo.push(rect(0, 11, W, 2, 0, c.filete));
  L.guarda('cara_' + String(piso).padStart(2, '0'));
}
function pilastra(L, x, w, c) {
  L.pon(rect(x - w / 2 - 2, 12, w + 4, 50, 1, luz(c, -0.62)) + rect(x - w / 2, 13, w, 48, 1, L.grad([[0, luz(c, 0.22)], [0.35, c], [1, luz(c, -0.4)]], false)) +
    rect(x - w / 2 - 4, 14, w + 8, 7, 2, luz(c, 0.18), `stroke="${luz(c, -0.62)}" stroke-width="1.5"`) + rect(x - w / 2 - 4, 53, w + 8, 7, 2, luz(c, 0.05), `stroke="${luz(c, -0.62)}" stroke-width="1.5"`), x - w, 10, x + w, 64);
}
const arco = (x, w, y0, y1) => `M ${n(x - w / 2)} ${y1} L ${n(x - w / 2)} ${n(y0 + w / 2)} A ${n(w / 2)} ${n(w / 2)} 0 0 1 ${n(x + w / 2)} ${n(y0 + w / 2)} L ${n(x + w / 2)} ${y1} Z`;
// Grietas finas por la piedra de la cara, entre la cornisa y el zocalo.
function grietasCara(L, R, cuantas, color) {
  for (let i = 0; i < cuantas; i++) { const x = R() * 1024, y = 22 + R() * 26; L.pon(grieta(R, x, y, 18 + R() * 14, 1.2 + R() * 0.8, color, 1.6), x - 40, 10, x + 40, 64); }
}

function caraCalabozos(piso, v) {
  cara(piso, { junta: '#14151a', cornisa: '#8890a2', zocalo: '#3d4250' }, 61, (L, R, c) => {
    for (let x = 128; x < 1024; x += 256) pilastra(L, x, 24, '#6f7687');
    for (const x of [256, 768]) { // ventanuco con reja
      // en el 2, el oxido de la reja chorrea por la piedra
      const oxido = v === 1 ? rect(x - 12, 52, 24, 10, 3, L.grad([[0, '#7a4020', 0.55], [1, '#7a4020', 0]])) : '';
      L.pon(oxido + `<path d="${arco(x, 46, 18, 56)}" fill="#858a97" stroke="#14151a" stroke-width="2"/><path d="${arco(x, 34, 22, 55)}" fill="#08090c"/>` + [-9, 0, 9].map((d) => rect(x + d - 1.8, 24, 3.6, 31, 1, L.grad([[0, '#8a90a0'], [1, '#3c4048']], false))).join('') + rect(x - 17, 40, 34, 3, 0, '#555b68'), x - 30, 12, x + 30, 64);
    }
    if (v === 2) grietasCara(L, R, 9, '#0a0b0e');
    for (let i = 0; i < [12, 14, 22][v]; i++) musgo(L, R, R() * 1024, 56 + R() * 5, 9 + R() * 9, '#4d6a36');
  });
}
function caraCloacas(piso, v) {
  cara(piso, { junta: '#140d0a', cornisa: '#6b6a58', zocalo: '#33301f' }, 67, (L, R, c) => {
    for (let x = 128; x < 1024; x += 256) pilastra(L, x, 26, '#6d6a56');
    const limo = (x, y) => `<path d="M ${x - 10} ${y} Q ${x} ${y - 4} ${x + 10} ${y} L ${x + 8} 70 Q ${x + 3} 72 ${x} 68 Q ${x - 4} 72 ${x - 8} 69 Z" fill="${L.grad([[0, '#8ccc3e'], [1, '#4c7f22']])}" stroke="#1c2f0c" stroke-width="1.5"/><path d="M ${x - 4} ${y + 3} L ${x - 4} 64" stroke="#d6f59a" stroke-width="2" stroke-linecap="round" opacity="0.8"/>`;
    for (const x of [0, 512]) { // desague con limo
      L.pon(`<circle cx="${x}" cy="38" r="21" fill="#5d5a4a" stroke="#140d0a" stroke-width="2.5"/><circle cx="${x}" cy="38" r="15" fill="#060907"/>` + [-7, 0, 7].map((d) => rect(x + d - 1.4, 25, 2.8, 26, 1, '#4c4a3e')).join('') + limo(x, 50), x - 26, 12, x + 26, 72);
    }
    for (const x of [256, 768]) { // arco con agua
      L.pon(`<path d="${arco(x, 60, 17, 60)}" fill="#74715e" stroke="#140d0a" stroke-width="2"/><path d="${arco(x, 46, 23, 60)}" fill="#0c0f0b"/>` + `<path d="M ${x - 20} 58 q 10 -6 20 0 t 20 0" fill="none" stroke="#6fae8e" stroke-width="2" opacity="0.6"/>` +
        (v === 1 ? limo(x - 22, 56) + limo(x + 22, 56) : ''), x - 34, 12, x + 34, 72);
    }
    // en el 6 (el aljibe inundado), la marca del agua hasta media pared
    if (v === 2) L.cuerpo.push(rect(0, 40, 1024, 20, 0, L.grad([[0, '#1d3a30', 0], [0.25, '#1d3a30', 0.45], [1, '#0c1612', 0.55]])) + rect(0, 40, 1024, 1.6, 0, '#6fae8e', 'opacity="0.35"'));
    for (let i = 0; i < [18, 22, 30][v]; i++) musgo(L, R, R() * 1024, 52 + R() * 9, 8 + R() * 10, '#5f8a35');
  });
}
function caraCripta(piso, v) {
  cara(piso, { junta: '#15121c', cornisa: '#9a92ae', zocalo: '#3a3547' }, 71, (L, R, c) => {
    for (let x = 128; x < 1024; x += 256) pilastra(L, x, 28, '#857d99');
    for (const x of [0, 256, 512, 768]) { // nicho con velas o con calavera
      const vela = [x % 512 !== 0, x % 512 === 0, true][v];
      let s = `<path d="${arco(x, 56, 16, 60)}" fill="#958fa2" stroke="#15121c" stroke-width="2"/><path d="${arco(x, 44, 21, 60)}" fill="#0a0810"/>`;
      if (vela) s += `<circle cx="${x}" cy="40" r="24" fill="${L.rad([[0, '#c58cff', 0.55], [1, '#c58cff', 0]])}"/>` + [-9, 0, 9].map((d, i) => rect(x + d - 2.5, i === 1 ? 44 : 49, 5, i === 1 ? 14 : 9, 1, '#e9e0cd') + `<path d="M ${x + d} ${i === 1 ? 34 : 40} q 4 6 0 9 q -4 -3 0 -9" fill="#d79cff"/>`).join('');
      else s += `<ellipse cx="${x}" cy="43" rx="12" ry="11" fill="#e6dcc2" stroke="#15121c" stroke-width="1.5"/>` + rect(x - 7, 50, 14, 8, 2, '#d8cdb2', 'stroke="#15121c" stroke-width="1.5"') + `<circle cx="${x - 5}" cy="43" r="3.4" fill="#0a0810"/><circle cx="${x + 5}" cy="43" r="3.4" fill="#0a0810"/><path d="M ${x} 47 l 2 4 l -4 0 Z" fill="#0a0810"/>`;
      L.pon(s, x - 32, 12, x + 32, 62);
    }
    grietasCara(L, R, [3, 6, 9][v], '#0a0810');
  });
}
function caraTrono(piso, v) {
  cara(piso, { junta: '#100b14', cornisa: '#5a4668', zocalo: '#241a2e', filete: '#d8a93e' }, 73, (L, R, c) => {
    for (const x of [256, 768]) L.pon(rect(x - 78, 18, 156, 40, 2, '#3a1526', 'stroke="#d8a93e" stroke-width="2.5"') + rect(x - 72, 23, 144, 30, 1, L.grad([[0, '#5a1f38'], [1, '#3a1526']])) +
      `<path d="M ${x} 25 L ${x + 12} 38 L ${x} 51 L ${x - 12} 38 Z" fill="#d8a93e" stroke="#3a2608" stroke-width="1.5"/><path d="M ${x} 31 L ${x + 6} 38 L ${x} 45 L ${x - 6} 38 Z" fill="#7a1830"/>` + [-46, 46].map((d) => `<path d="M ${x + d - 18} 38 q 9 -10 18 0 q 9 10 18 0" fill="none" stroke="#d8a93e" stroke-width="2"/>`).join(''), x - 82, 14, x + 82, 60);
    for (let x = 128; x < 1024; x += 256) { pilastra(L, x, 34, '#6a5478'); L.pon(rect(x - 21, 14, 42, 7, 2, L.grad([[0, '#ffe39a'], [1, '#a87820']]), 'stroke="#3a2608" stroke-width="1.5"') + rect(x - 21, 53, 42, 7, 2, L.grad([[0, '#e8bf5c'], [1, '#8a5f18']]), 'stroke="#3a2608" stroke-width="1.5"'), x - 24, 12, x + 24, 62); }
    for (const x of [0, 512]) L.pon(`<path d="${arco(x, 62, 15, 60)}" fill="#d8a93e" stroke="#3a2608" stroke-width="2"/><path d="${arco(x, 52, 20, 60)}" fill="${L.grad([[0, '#8f4be0'], [0.5, '#c8396a'], [1, '#f0a83c']])}"/><path d="M ${x} 20 L ${x} 60 M ${x - 26} 44 L ${x + 26} 44 M ${x - 18} 27 L ${x + 18} 60 M ${x + 18} 27 L ${x - 18} 60" stroke="#241126" stroke-width="2.5" fill="none"/><circle cx="${x}" cy="36" r="8" fill="#ffd98a" stroke="#241126" stroke-width="2"/>`, x - 34, 12, x + 34, 62);
    // la maldicion sube tambien por la pared, como por el suelo
    for (let i = 0; i < [0, 3, 5][v]; i++) {
      const x = R() * 1024;
      // fuera de los paneles y las vidrieras, entre la cornisa y el zocalo
      if (Math.abs(((x % 512) + 512) % 512 - 256) < 90 || Math.min(x % 512, 512 - (x % 512)) < 40) { i--; continue; }
      grietaMaldita(L, R, x, 26 + R() * 12, 26 + R() * 12, '#b05cff', 0.5);
    }
  });
}

// Pisos: zona y variante, como PISOS en generar_castillo.py.
const ZONA = { calabozos: [1, 2, 3], cloacas: [4, 5, 6], cripta: [7, 8, 9], trono: [10, 11, 12] };
const CARAS = { calabozos: caraCalabozos, cloacas: caraCloacas, cripta: caraCripta, trono: caraTrono };
const SUELOS = { cripta: sueloCripta, trono: sueloTrono };
for (const [zona, pisos] of Object.entries(ZONA)) {
  pisos.forEach((piso, v) => {
    CARAS[zona](piso, v);
    if (SUELOS[zona]) SUELOS[zona](piso, v);
  });
}
console.log('SVG en', SAL);

if (!fs.existsSync(ORIGEN)) { console.error('No estan las texturas de origen en ' + ORIGEN); process.exit(1); }
const script = path.join(__dirname, 'componer_suelos_paredes.gd');
execFileSync(GODOT, ['--headless', '--path', RAIZ, '-s', script, '--', '--svg=' + SAL, '--origen=' + ORIGEN], { stdio: 'inherit' });
fs.rmSync(SAL, { recursive: true, force: true });
