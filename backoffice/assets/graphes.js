// Graphiques SVG légers : colonnes, courbe, barres horizontales, carte de chaleur, sparkline.
// Une seule série par graphique (lime), traits fins, infobulle au survol, tableau de données.
import { e, infobulle, nombre } from './outils.js';

const NS = 'http://www.w3.org/2000/svg';
const LIME = '#c6ff3d';

// Graduations « propres » (0, 50 k, 100 k…)
function graduations(max, n = 4) {
  if (max <= 0) return [0, 1];
  const brut = max / n;
  const p = 10 ** Math.floor(Math.log10(brut));
  const pas = [1, 2, 2.5, 5, 10].map((m) => m * p).find((s) => s >= brut);
  const ticks = [];
  for (let v = 0; v <= max + pas * 0.001; v += pas) ticks.push(v);
  if (ticks[ticks.length - 1] < max) ticks.push(ticks[ticks.length - 1] + pas);
  return ticks;
}

// Colonne avec coins arrondis en haut seulement (4 px), carrée sur la ligne de base
function cheminColonne(x, y, l, h, r = 4) {
  if (h <= 0) return '';
  const rr = Math.min(r, l / 2, h);
  return `M${x},${y + h}V${y + rr}Q${x},${y} ${x + rr},${y}H${x + l - rr}Q${x + l},${y} ${x + l},${y + rr}V${y + h}Z`;
}

function svg(largeur, hauteur) {
  const s = document.createElementNS(NS, 'svg');
  s.setAttribute('viewBox', `0 0 ${largeur} ${hauteur}`);
  s.setAttribute('height', hauteur);
  s.setAttribute('role', 'img');
  return s;
}

function axeY(s, ticks, y, gauche, droite, format) {
  const g = document.createElementNS(NS, 'g');
  g.setAttribute('class', 'axe');
  for (const t of ticks) {
    const yy = y(t);
    g.insertAdjacentHTML(
      'beforeend',
      `<line class="grille-ligne" x1="${gauche}" x2="${droite}" y1="${yy}" y2="${yy}"/>
       <text x="${gauche - 8}" y="${yy + 4}" text-anchor="end">${e(format(t))}</text>`,
    );
  }
  s.append(g);
}

function tableDonnees(el, entetes, lignes) {
  el.insertAdjacentHTML(
    'beforeend',
    `<details class="donnees"><summary>Voir les données</summary>
      <table><thead><tr>${entetes.map((h) => `<th>${e(h)}</th>`).join('')}</tr></thead>
      <tbody>${lignes.map((l) => `<tr>${l.map((c) => `<td>${e(c)}</td>`).join('')}</tr>`).join('')}</tbody></table>
    </details>`,
  );
}

// Redessine à chaque changement de largeur du conteneur
function reactif(el, dessiner) {
  const zone = document.createElement('div');
  zone.className = 'graphe';
  el.replaceChildren(zone);
  let derniere = 0;
  const ro = new ResizeObserver(() => {
    const l = Math.round(zone.clientWidth);
    if (l && l !== derniere) {
      derniere = l;
      zone.replaceChildren();
      dessiner(zone, l);
    }
  });
  ro.observe(zone);
  return zone;
}

/**
 * Colonnes : points = [{ etiquette, valeur, detail }]
 */
export function colonnes(el, points, { format = nombre, formatAxe = format, hauteur = 240, titreTable = ['Période', 'Valeur'] } = {}) {
  reactif(el, (zone, L) => {
    const m = { h: 12, d: 8, b: 28, g: 52 };
    const H = hauteur;
    const s = svg(L, H);
    const max = Math.max(...points.map((p) => p.valeur), 0);
    const ticks = graduations(max);
    const haut = ticks[ticks.length - 1] || 1;
    const y = (v) => m.h + (H - m.h - m.b) * (1 - v / haut);
    axeY(s, ticks, y, m.g, L - m.d, formatAxe);

    const bande = (L - m.g - m.d) / Math.max(points.length, 1);
    const larg = Math.max(2, Math.min(24, bande - 2)); // 2 px d'air entre colonnes
    const pasEtiq = Math.ceil(points.length / Math.max(1, Math.floor((L - m.g) / 64)));
    const g = document.createElementNS(NS, 'g');
    points.forEach((p, i) => {
      const x = m.g + i * bande + (bande - larg) / 2;
      const yy = y(p.valeur);
      g.insertAdjacentHTML(
        'beforeend',
        `<path class="col" d="${cheminColonne(x, yy, larg, y(0) - yy)}" fill="${LIME}"/>`,
      );
      if (i % pasEtiq === 0) {
        g.insertAdjacentHTML(
          'beforeend',
          `<text class="axe" x="${m.g + i * bande + bande / 2}" y="${H - 8}" text-anchor="middle" fill="var(--texte-2)" font-size="11">${e(p.etiquette)}</text>`,
        );
      }
      // Zone de survol : toute la hauteur de la bande
      const cible = document.createElementNS(NS, 'rect');
      Object.entries({ x: m.g + i * bande, y: m.h, width: bande, height: H - m.h - m.b, class: 'cible' }).forEach(([k, v]) => cible.setAttribute(k, v));
      cible.addEventListener('mousemove', (ev) => {
        g.querySelectorAll('.col').forEach((c, j) => c.setAttribute('opacity', j === i ? 1 : 0.35));
        infobulle(`<span class="discret">${e(p.detail || p.etiquette)}</span><b>${e(format(p.valeur))}</b>`, ev.clientX, ev.clientY);
      });
      cible.addEventListener('mouseleave', () => {
        g.querySelectorAll('.col').forEach((c) => c.setAttribute('opacity', 1));
        infobulle(null);
      });
      g.append(cible);
    });
    s.append(g);
    zone.append(s);
  });
  tableDonnees(el, titreTable, points.map((p) => [p.detail || p.etiquette, format(p.valeur)]));
}

/**
 * Courbe avec voile à 10 % : points = [{ etiquette, valeur, detail }]
 */
export function courbe(el, points, { format = nombre, hauteur = 220, titreTable = ['Jour', 'Valeur'], depuisZero = false } = {}) {
  reactif(el, (zone, L) => {
    const m = { h: 14, d: 56, b: 28, g: 44 };
    const H = hauteur;
    const s = svg(L, H);
    const vals = points.map((p) => p.valeur);
    const maxV = Math.max(...vals, 1);
    const minV = depuisZero ? 0 : Math.min(...vals);
    const ticks = graduations(maxV - (depuisZero ? 0 : Math.floor(minV * 0.9))).map((t) => t + (depuisZero ? 0 : Math.floor(minV * 0.9)));
    const bas = ticks[0];
    const haut = ticks[ticks.length - 1];
    const y = (v) => m.h + (H - m.h - m.b) * (1 - (v - bas) / (haut - bas || 1));
    const x = (i) => m.g + ((L - m.g - m.d) * i) / Math.max(points.length - 1, 1);
    axeY(s, ticks, y, m.g, L - m.d, format);

    const ligne = points.map((p, i) => `${i ? 'L' : 'M'}${x(i)},${y(p.valeur)}`).join('');
    const voile = `${ligne}L${x(points.length - 1)},${y(bas)}L${x(0)},${y(bas)}Z`;
    const dernier = points[points.length - 1];
    s.insertAdjacentHTML(
      'beforeend',
      `<path d="${voile}" fill="${LIME}" opacity="0.1"/>
       <path d="${ligne}" fill="none" stroke="${LIME}" stroke-width="2" stroke-linejoin="round" stroke-linecap="round"/>
       <circle cx="${x(points.length - 1)}" cy="${y(dernier.valeur)}" r="4.5" fill="${LIME}" stroke="var(--carte)" stroke-width="2"/>
       <text x="${x(points.length - 1) + 10}" y="${y(dernier.valeur) + 4}" fill="var(--texte)" font-size="13" font-weight="700">${e(format(dernier.valeur))}</text>`,
    );
    const pasEtiq = Math.ceil(points.length / Math.max(1, Math.floor((L - m.g) / 72)));
    points.forEach((p, i) => {
      if (i % pasEtiq === 0) {
        s.insertAdjacentHTML('beforeend', `<text x="${x(i)}" y="${H - 8}" text-anchor="middle" fill="var(--texte-2)" font-size="11">${e(p.etiquette)}</text>`);
      }
    });

    // Réticule + point au survol
    const reticule = document.createElementNS(NS, 'g');
    reticule.setAttribute('class', 'marque-survol');
    reticule.innerHTML = `<line y1="${m.h}" y2="${H - m.b}" stroke="var(--texte-3)" stroke-width="1"/><circle r="5" fill="${LIME}" stroke="var(--carte)" stroke-width="2"/>`;
    s.append(reticule);
    const cible = document.createElementNS(NS, 'rect');
    Object.entries({ x: m.g, y: m.h, width: L - m.g - m.d, height: H - m.h - m.b, class: 'cible' }).forEach(([k, v]) => cible.setAttribute(k, v));
    cible.addEventListener('mousemove', (ev) => {
      const r = s.getBoundingClientRect();
      const px = ((ev.clientX - r.left) / r.width) * L;
      const i = Math.max(0, Math.min(points.length - 1, Math.round(((px - m.g) / (L - m.g - m.d)) * (points.length - 1))));
      const p = points[i];
      reticule.style.opacity = 1;
      reticule.querySelector('line').setAttribute('x1', x(i));
      reticule.querySelector('line').setAttribute('x2', x(i));
      reticule.querySelector('circle').setAttribute('cx', x(i));
      reticule.querySelector('circle').setAttribute('cy', y(p.valeur));
      infobulle(`<span class="discret">${e(p.detail || p.etiquette)}</span><b>${e(format(p.valeur))}</b>`, ev.clientX, ev.clientY);
    });
    cible.addEventListener('mouseleave', () => {
      reticule.style.opacity = 0;
      infobulle(null);
    });
    s.append(cible);
    zone.append(s);
  });
  tableDonnees(el, titreTable, points.map((p) => [p.detail || p.etiquette, format(p.valeur)]));
}

/**
 * Barres horizontales étiquetées : items = [{ nom, valeur, sous, point }]
 * `point` : petite pastille d'identité (ex. couleur Wave) à côté du nom, la barre reste lime.
 */
export function barresH(el, items, { format = nombre, total } = {}) {
  const max = Math.max(...items.map((i) => i.valeur), 1);
  const somme = total ?? items.reduce((s, i) => s + i.valeur, 0);
  el.innerHTML = `<div class="barres-h">${items
    .map(
      (i) => `<div class="barre-h" title="${e(i.nom)} : ${e(format(i.valeur))}">
        <div class="nom">${i.point ? `<i class="pt" style="background:${i.point}"></i>` : ''}<span>${e(i.nom)}</span></div>
        <div class="piste"><div class="remp" style="width:${(i.valeur / max) * 100}%"></div></div>
        <div class="val"><b>${e(format(i.valeur))}</b><small>${somme ? Math.round((i.valeur / somme) * 100) : 0} %${i.sous ? ` · ${e(i.sous)}` : ''}</small></div>
      </div>`,
    )
    .join('')}</div>`;
  if (!items.length) el.innerHTML = '<p class="vide">Aucune donnée sur la période</p>';
}

/**
 * Carte de chaleur jour × heure : cellules = [{ jour: 1..7, heure: 0..23, n }]
 */
export function chaleur(el, cellules, { heures = [6, 22] } = {}) {
  const jours = ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'];
  const nbJoursPeriode = el.dataset.semaines ? Number(el.dataset.semaines) : 1;
  const idx = new Map(cellules.map((c) => [`${c.jour}-${c.heure}`, c.n]));
  const max = Math.max(...cellules.map((c) => c.n), 1);
  const plage = [];
  for (let h = heures[0]; h <= heures[1]; h++) plage.push(h);
  let html = '<div class="chaleur"><span></span>' + plage.map((h) => `<span class="heure">${h}h</span>`).join('');
  jours.forEach((j, d) => {
    html += `<span class="lib">${j}</span>`;
    for (const h of plage) {
      const n = idx.get(`${d + 1}-${h}`) || 0;
      // Séquentiel : surface → lime (racine pour mieux lire les faibles valeurs)
      const t = n ? 0.12 + 0.88 * Math.sqrt(n / max) : 0;
      html += `<span class="cel" data-j="${j}" data-h="${h}" data-n="${n}" style="${n ? `background:rgba(198,255,61,${t.toFixed(2)})` : ''}"></span>`;
    }
  });
  html += `</div><div class="legende-chaleur">Peu<span class="degrade"></span>Beaucoup d’entrées</div>`;
  el.innerHTML = html;
  el.querySelectorAll('.cel').forEach((c) => {
    c.addEventListener('mousemove', (ev) => {
      const n = Number(c.dataset.n);
      const moy = nbJoursPeriode > 1 ? ` · ${(n / nbJoursPeriode).toLocaleString('fr-FR', { maximumFractionDigits: 1 })} en moyenne` : '';
      infobulle(`<span class="discret">${c.dataset.j} ${c.dataset.h}h – ${Number(c.dataset.h) + 1}h</span><b>${n} entrée${n > 1 ? 's' : ''}</b>${moy}`, ev.clientX, ev.clientY);
    });
    c.addEventListener('mouseleave', () => infobulle(null));
  });
  const lignes = cellules
    .slice()
    .sort((a, b) => b.n - a.n)
    .slice(0, 15)
    .map((c) => [`${jours[c.jour - 1]} ${c.heure}h`, c.n]);
  tableDonnees(el, ['Créneau (15 plus fréquentés)', 'Entrées'], lignes);
}

/** Petite courbe de tendance sans axes */
export function sparkline(el, valeurs, { hauteur = 40 } = {}) {
  reactif(el, (zone, L) => {
    const max = Math.max(...valeurs, 1);
    const min = Math.min(...valeurs, 0);
    const x = (i) => 2 + ((L - 4) * i) / Math.max(valeurs.length - 1, 1);
    const y = (v) => 4 + (hauteur - 8) * (1 - (v - min) / (max - min || 1));
    const d = valeurs.map((v, i) => `${i ? 'L' : 'M'}${x(i)},${y(v)}`).join('');
    const s = svg(L, hauteur);
    s.setAttribute('aria-hidden', 'true');
    s.innerHTML = `<path d="${d}L${x(valeurs.length - 1)},${hauteur}L${x(0)},${hauteur}Z" fill="${LIME}" opacity="0.1"/>
      <path d="${d}" fill="none" stroke="${LIME}" stroke-width="2" stroke-linejoin="round"/>`;
    zone.append(s);
  });
}
