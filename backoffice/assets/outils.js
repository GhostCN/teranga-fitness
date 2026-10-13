// Utilitaires partagés : client Supabase, formatage, DOM, messages
import { createClient } from 'https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.45.4/+esm';

const cfg = window.TERANGA_CONFIG || {};
export const sb = createClient(cfg.url, cfg.key);

// ---------- Formatage ----------
const nf = new Intl.NumberFormat('fr-FR');
export const nombre = (n) => nf.format(Math.round(n || 0)).replace(/ | /g, ' ');
export const fcfa = (n) => `${nombre(n)} FCFA`;
// 1 250 000 → « 1,25 M » ; 87 500 → « 87,5 k »
export function compact(n) {
  const a = Math.abs(n);
  if (a >= 1e6) return `${(n / 1e6).toLocaleString('fr-FR', { maximumFractionDigits: 2 })} M`;
  if (a >= 1e4) return `${(n / 1e3).toLocaleString('fr-FR', { maximumFractionDigits: 1 })} k`;
  return nombre(n);
}
export const pct = (x, d = 0) => `${(x * 100).toLocaleString('fr-FR', { maximumFractionDigits: d })} %`;

export const isoJour = (d) => {
  const z = new Date(d.getTime() - d.getTimezoneOffset() * 60000);
  return z.toISOString().slice(0, 10);
};
export const dateCourte = (s) => new Date(s.length === 10 ? `${s}T00:00:00` : s).toLocaleDateString('fr-FR');
export const dateLongue = (s) =>
  new Date(s.length === 10 ? `${s}T00:00:00` : s).toLocaleDateString('fr-FR', { day: 'numeric', month: 'short' });
export const heure = (s) => new Date(s).toLocaleTimeString('fr-FR', { hour: '2-digit', minute: '2-digit' });
export const joursEntre = (a, b) => Math.round((new Date(`${b}T00:00:00`) - new Date(`${a}T00:00:00`)) / 864e5);
export const aujourdhui = () => isoJour(new Date());

export function initiales(nom) {
  const m = (nom || '').trim().split(/\s+/).filter(Boolean);
  if (!m.length) return '?';
  return (m.length === 1 ? m[0][0] : m[0][0] + m[m.length - 1][0]).toUpperCase();
}

export function telephone(t) {
  if (!t) return '—';
  let c = t.replace(/\D/g, '');
  if (c.length === 12 && c.startsWith('221')) c = c.slice(3);
  return c.length === 9 ? `+221 ${c.slice(0, 2)} ${c.slice(2, 5)} ${c.slice(5, 7)} ${c.slice(7)}` : t;
}

// Saisie des numéros au format sénégalais « 77 123 45 67 » (2-3-2-2), espacés pendant la frappe
export const chiffresTelephone = (t) => {
  let c = String(t || '').replace(/\D/g, '');
  if (c.length > 9 && c.startsWith('221')) c = c.slice(3);
  return c.slice(0, 9);
};
export const espacerTelephone = (c) => c.replace(/^(\d{2})(\d{0,3})(\d{0,2})(\d{0,2}).*/, (_, a, b, d, f) => [a, b, d, f].filter(Boolean).join(' ')) || c;

/** Formate un champ pendant la frappe ; `identifiant` : laisse le texte libre dès qu'il ressemble à un e-mail */
export function saisieTelephone(input, { identifiant = false } = {}) {
  input.addEventListener('input', () => {
    const v = input.value;
    if (identifiant && /[^\d\s+\-().]/.test(v)) return;
    const pos = input.selectionEnd ?? v.length;
    const avant = chiffresTelephone(v.slice(0, pos)).length;
    const texte = espacerTelephone(chiffresTelephone(v));
    input.value = texte;
    let p = 0;
    for (let vus = 0; p < texte.length && vus < avant; p++) if (texte[p] !== ' ') vus++;
    input.setSelectionRange(p, p);
  });
}

export function lienWhatsApp(tel, message) {
  const c = (tel || '').replace(/\D/g, '');
  return `https://wa.me/${c.length === 9 ? `221${c}` : c}?text=${encodeURIComponent(message)}`;
}

export const moyens = {
  wave: { nom: 'Wave', couleur: 'var(--wave)' },
  orange_money: { nom: 'Orange Money', couleur: 'var(--om)' },
  especes: { nom: 'Espèces', couleur: 'var(--especes)' },
  carte: { nom: 'Carte bancaire', couleur: 'var(--cb)' },
};

// ---------- DOM ----------
const echap = { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' };
export const e = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => echap[c]);

export const $ = (sel, racine = document) => racine.querySelector(sel);
export const $$ = (sel, racine = document) => [...racine.querySelectorAll(sel)];

let minuteurToast;
export function toast(message, erreur = false) {
  const t = $('#toast');
  t.textContent = message;
  t.classList.toggle('erreur-toast', erreur);
  t.classList.add('visible');
  clearTimeout(minuteurToast);
  minuteurToast = setTimeout(() => t.classList.remove('visible'), 3200);
}

export const messageErreur = (err) => err?.message || 'Une erreur est survenue';

// Boîte de dialogue de confirmation, avec champ optionnel ; renvoie la saisie ou null
export function demander({ titre, texte, champ, bouton = 'Confirmer', danger = false }) {
  return new Promise((resolve) => {
    const d = document.createElement('dialog');
    d.innerHTML = `
      <form method="dialog">
        <h2>${e(titre)}</h2>
        <p class="discret">${e(texte || '')}</p>
        ${champ ? `<textarea class="champ" rows="3" placeholder="${e(champ)}" required></textarea>` : ''}
        <div class="actions-dialog">
          <button class="btn" value="annuler" formnovalidate>Annuler</button>
          <button class="btn ${danger ? 'danger' : 'lime'}" value="ok">${e(bouton)}</button>
        </div>
      </form>`;
    document.body.append(d);
    d.addEventListener('close', () => {
      const saisie = champ ? $('textarea', d).value.trim() : true;
      resolve(d.returnValue === 'ok' ? saisie : null);
      d.remove();
    });
    d.showModal();
  });
}

// ---------- Export CSV (séparateur ; pour Excel en français) ----------
export function exporterCsv(nomFichier, colonnes, lignes) {
  const cel = (v) => {
    const s = String(v ?? '');
    return /[;"\n]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s;
  };
  const csv = [colonnes.map((c) => cel(c.titre)).join(';'), ...lignes.map((l) => colonnes.map((c) => cel(c.valeur(l))).join(';'))].join('\n');
  const a = document.createElement('a');
  a.href = URL.createObjectURL(new Blob(['﻿' + csv], { type: 'text/csv;charset=utf-8' }));
  a.download = nomFichier;
  a.click();
  URL.revokeObjectURL(a.href);
}

// ---------- Infobulle partagée par les graphiques ----------
export function infobulle(html, x, y) {
  const t = $('#infobulle');
  if (html == null) {
    t.classList.remove('visible');
    return;
  }
  t.innerHTML = html;
  t.classList.add('visible');
  const r = t.getBoundingClientRect();
  const gauche = Math.min(window.innerWidth - r.width - 8, Math.max(8, x + 14));
  const haut = y - r.height - 12 < 8 ? y + 16 : y - r.height - 12;
  t.style.left = `${gauche}px`;
  t.style.top = `${haut}px`;
}
