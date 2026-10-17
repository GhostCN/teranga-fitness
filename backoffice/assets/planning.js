// Planning : semaine des séances, modèles hebdomadaires (cours récurrents), génération
import { $, $$, dateCourte, demander, e, isoJour, lienWhatsApp, messageErreur, sb, toast } from './outils.js';

const JOURS = ['Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi', 'Dimanche'];
const CATEGORIES = { cardio: 'Cardio', musculation: 'Musculation', combat: 'Combat', mobilite: 'Mobilité', autre: 'Autre' };

let vue = 'semaine';
let lundi = lundiDe(new Date());
let coachs = [];

function lundiDe(d) {
  const l = new Date(d);
  l.setHours(0, 0, 0, 0);
  l.setDate(l.getDate() - ((l.getDay() + 6) % 7));
  return l;
}
const plusJours = (d, n) => {
  const x = new Date(d);
  x.setDate(x.getDate() + n);
  return x;
};
const hhmm = (s) => new Date(s).toLocaleTimeString('fr-FR', { hour: '2-digit', minute: '2-digit' });

export async function pagePlanning(racine) {
  const { data } = await sb.from('coachs_publics').select('id, nom').order('nom', { ascending: true });
  coachs = data || [];
  racine.innerHTML = `
    <div class="entete">
      <div><h1>Planning</h1><p>Séances de la semaine et cours récurrents</p></div>
      <div class="barre-outils" style="margin:0">
        <div class="segment" role="group" aria-label="Vue">
          <button data-vue="semaine" aria-pressed="${vue === 'semaine'}">Semaine</button>
          <button data-vue="modeles" aria-pressed="${vue === 'modeles'}">Cours récurrents</button>
        </div>
        <button class="btn" id="generer">Générer les séances</button>
        <button class="btn lime" id="ajouter">${vue === 'semaine' ? '+ Séance ponctuelle' : '+ Cours récurrent'}</button>
      </div>
    </div>
    <div id="zone"></div>`;
  $$('[data-vue]').forEach((b) =>
    b.addEventListener('click', () => {
      vue = b.dataset.vue;
      pagePlanning(racine);
    }),
  );
  $('#generer').addEventListener('click', () => generer(racine));
  $('#ajouter').addEventListener('click', () => (vue === 'semaine' ? editerSeance(null, racine) : editerModele(null, racine)));
  if (vue === 'semaine') await vueSemaine(racine);
  else await vueModeles(racine);
}

// ---------------------------------------------------------------------
// Semaine
// ---------------------------------------------------------------------
async function vueSemaine(racine) {
  const fin = plusJours(lundi, 7);
  $('#zone').innerHTML = `
    <div class="barre-outils">
      <button class="btn petit" id="prec" aria-label="Semaine précédente">←</button>
      <button class="btn petit" id="auj">Cette semaine</button>
      <button class="btn petit" id="suiv" aria-label="Semaine suivante">→</button>
      <h2 style="margin-left:8px">Semaine du ${lundi.toLocaleDateString('fr-FR', { day: 'numeric', month: 'long' })}</h2>
      <span class="espace"></span><span class="discret" id="resume"></span>
    </div>
    <div class="semaine" id="semaine"><div class="squelette" style="grid-column:1/-1"></div></div>`;
  $('#prec').addEventListener('click', () => { lundi = plusJours(lundi, -7); vueSemaine(racine); });
  $('#suiv').addEventListener('click', () => { lundi = plusJours(lundi, 7); vueSemaine(racine); });
  $('#auj').addEventListener('click', () => { lundi = lundiDe(new Date()); vueSemaine(racine); });

  const { data, error } = await sb
    .from('cours')
    .select('id, titre, coach, coach_id, salle, categorie, debut, duree_min, capacite, annule, modele_id, reservations(count), profil_coach:profiles!cours_coach_id_fkey(nom)')
    .gte('debut', lundi.toISOString())
    .lt('debut', fin.toISOString())
    .order('debut', { ascending: true });
  if (error) return ($('#semaine').innerHTML = `<p class="erreur">${e(messageErreur(error))}</p>`);

  const actives = data.filter((c) => !c.annule);
  const inscrits = actives.reduce((s, c) => s + (c.reservations[0]?.count || 0), 0);
  const places = actives.reduce((s, c) => s + c.capacite, 0);
  $('#resume').textContent = `${actives.length} séances · ${inscrits} inscrits · ${places ? Math.round((inscrits / places) * 100) : 0} % de remplissage`;

  const aujourdhui = isoJour(new Date());
  $('#semaine').innerHTML = JOURS.map((nom, i) => {
    const jour = plusJours(lundi, i);
    const cle = isoJour(jour);
    const duJour = data.filter((c) => isoJour(new Date(c.debut)) === cle);
    return `<div class="jour ${cle === aujourdhui ? 'aujourdhui' : ''}">
      <div class="jour-tete"><b>${nom}</b><span>${jour.getDate()}</span></div>
      ${duJour.map(carteSeance).join('') || '<p class="muet" style="font-size:12px;margin:8px 0">Aucun cours</p>'}
    </div>`;
  }).join('');
  $$('[data-seance]').forEach((el) => el.addEventListener('click', () => editerSeance(data.find((c) => c.id === el.dataset.seance), racine)));
}

function carteSeance(c) {
  const n = c.reservations[0]?.count || 0;
  const taux = c.capacite ? n / c.capacite : 0;
  const passe = new Date(c.debut) < new Date();
  return `<button class="seance ${c.annule ? 'annulee' : ''} ${passe ? 'passee' : ''}" data-seance="${c.id}">
    <span class="h">${hhmm(c.debut)}${c.modele_id ? '' : ' <i title="Séance ponctuelle">·</i>'}</span>
    <b>${e(c.titre)}</b>
    <small>${e(c.profil_coach?.nom || c.coach || 'Sans coach')}${c.salle ? ` · ${e(c.salle)}` : ''}</small>
    ${c.annule ? '<span class="pastille p-danger" style="margin-top:6px">Annulée</span>' : `
    <span class="remp-seance"><span style="width:${Math.min(100, taux * 100)}%;${taux >= 1 ? 'background:var(--danger)' : ''}"></span></span>
    <small class="num">${n}/${c.capacite} inscrits</small>`}
  </button>`;
}

// Coach obligatoire : seuls les comptes avec le rôle coach sont proposés
function optionsCoach(selection) {
  const invite = coachs.length ? 'Choisir un coach…' : 'Aucun coach : ajoutez-en dans Équipe';
  return `<option value="" disabled ${coachs.some((c) => c.id === selection) ? '' : 'selected'}>${invite}</option>${coachs.map((c) => `<option value="${c.id}" ${c.id === selection ? 'selected' : ''}>${e(c.nom)}</option>`).join('')}`;
}
const optionsCategorie = (sel) => Object.entries(CATEGORIES).map(([id, nom]) => `<option value="${id}" ${id === sel ? 'selected' : ''}>${nom}</option>`).join('');

async function editerSeance(c, racine) {
  const debut = c ? new Date(c.debut) : plusJours(new Date(), 1);
  const nbInscrits = c?.reservations[0]?.count || 0;
  const d = document.createElement('dialog');
  d.innerHTML = `<form method="dialog" class="formulaire">
    <h2 class="plein">${c ? e(c.titre) : 'Nouvelle séance ponctuelle'}</h2>
    ${c ? `<p class="discret plein" style="margin:-8px 0 0">${nbInscrits} inscrit${nbInscrits > 1 ? 's' : ''}${c.modele_id ? ' · issue d’un cours récurrent (seule cette séance est modifiée)' : ''}</p>` : ''}
    <div class="plein"><label class="libelle">Titre</label><input class="champ" name="titre" required maxlength="80" value="${e(c?.titre || '')}"></div>
    <div><label class="libelle">Catégorie</label><select class="champ" name="categorie">${optionsCategorie(c?.categorie || 'cardio')}</select></div>
    <div><label class="libelle">Coach *</label><select class="champ" name="coach_id" required>${optionsCoach(c?.coach_id)}</select></div>
    <div><label class="libelle">Date</label><input class="champ" type="date" name="date" required value="${isoJour(debut)}"></div>
    <div><label class="libelle">Heure</label><input class="champ" type="time" name="heure" required value="${c ? hhmm(c.debut) : '18:00'}"></div>
    <div><label class="libelle">Durée (min)</label><input class="champ" type="number" min="10" max="300" name="duree_min" value="${c?.duree_min ?? 60}"></div>
    <div><label class="libelle">Places</label><input class="champ" type="number" min="${Math.max(1, nbInscrits)}" name="capacite" value="${c?.capacite ?? 15}"></div>
    <div class="plein"><label class="libelle">Salle</label><input class="champ" name="salle" value="${e(c?.salle || '')}"></div>
    <div class="actions-dialog plein">
      ${c && !c.annule ? '<button class="btn danger" value="annuler-seance" formnovalidate style="margin-right:auto">Annuler la séance</button>' : ''}
      ${c && nbInscrits ? '<button class="btn" value="inscrits" formnovalidate>Inscrits</button>' : ''}
      <button class="btn" value="fermer" formnovalidate>Fermer</button>
      ${c?.annule ? '' : '<button class="btn lime" value="ok">Enregistrer</button>'}
    </div>
  </form>`;
  document.body.append(d);
  d.addEventListener('close', async () => {
    const action = d.returnValue;
    const v = Object.fromEntries(new FormData($('form', d)));
    d.remove();
    if (action === 'inscrits') return listeInscrits(c, false);
    if (action === 'annuler-seance') return annulerSeance(c, nbInscrits, racine);
    if (action !== 'ok') return;
    const nouveauDebut = new Date(`${v.date}T${v.heure}:00`);
    const coach = coachs.find((x) => x.id === v.coach_id);
    const ligne = {
      titre: v.titre.trim(),
      categorie: v.categorie,
      coach_id: v.coach_id || null,
      coach: coach?.nom || null,
      debut: nouveauDebut.toISOString(),
      duree_min: Number(v.duree_min),
      capacite: Number(v.capacite),
      salle: v.salle.trim() || null,
    };
    if (Number(v.capacite) < nbInscrits) return toast(`Il y a déjà ${nbInscrits} inscrits : impossible de descendre en dessous`, true);
    const { error } = c ? await sb.from('cours').update(ligne).eq('id', c.id) : await sb.from('cours').insert(ligne);
    if (error) return toast(messageErreur(error), true);
    toast(c ? 'Séance modifiée' : 'Séance ajoutée');
    if (c && nbInscrits && (c.debut !== ligne.debut || c.coach_id !== ligne.coach_id)) {
      listeInscrits({ ...c, ...ligne }, false, `Bonjour, changement pour votre cours ${ligne.titre} : ${new Date(ligne.debut).toLocaleString('fr-FR', { weekday: 'long', day: 'numeric', month: 'long', hour: '2-digit', minute: '2-digit' })}${coach ? ` avec ${coach.nom}` : ''}. À bientôt chez Teranga Fitness !`);
    }
    vueSemaine(racine);
  });
  d.showModal();
}

async function annulerSeance(c, nbInscrits, racine) {
  const ok = await demander({
    titre: 'Annuler cette séance ?',
    texte: `${c.titre} du ${new Date(c.debut).toLocaleString('fr-FR', { weekday: 'long', day: 'numeric', month: 'long', hour: '2-digit', minute: '2-digit' })}.${nbInscrits ? ` ${nbInscrits} inscrit(s) à prévenir.` : ''}`,
    bouton: 'Annuler la séance',
    danger: true,
  });
  if (!ok) return;
  const { error } = await sb.from('cours').update({ annule: true }).eq('id', c.id);
  if (error) return toast(messageErreur(error), true);
  toast('Séance annulée');
  vueSemaine(racine);
  if (nbInscrits) {
    listeInscrits(c, true, `Bonjour, votre cours ${c.titre} du ${new Date(c.debut).toLocaleString('fr-FR', { weekday: 'long', day: 'numeric', month: 'long', hour: '2-digit', minute: '2-digit' })} est annulé. Toutes nos excuses ! Les autres séances sont dans l’application Teranga Fitness.`);
  }
}

// Liste des inscrits, avec un message WhatsApp pré-rempli si besoin
async function listeInscrits(c, annule, message) {
  const { data } = await sb.from('reservations').select('present_at, profiles(nom, telephone, numero)').eq('cours_id', c.id).order('created_at', { ascending: true });
  const d = document.createElement('dialog');
  d.innerHTML = `<h2>${annule ? 'Prévenir les inscrits' : message ? 'Prévenir du changement' : `Inscrits · ${e(c.titre)}`}</h2>
    <p class="discret">${dateCourte(c.debut)} à ${hhmm(c.debut)} · ${data?.length || 0} inscrit(s)${message ? ' · un message WhatsApp est prêt pour chacun' : ''}</p>
    <div class="liste-actions" style="max-height:50vh;overflow:auto">${(data || [])
      .map((r) => `<div class="ligne"><span class="avatar">${e((r.profiles?.nom || '?').split(' ').map((m) => m[0]).join('').slice(0, 2))}</span>
        <div class="infos"><b>${e(r.profiles?.nom)}</b><small>${e(r.profiles?.numero)}${r.present_at ? ' · présent' : ''}</small></div>
        ${message && r.profiles?.telephone ? `<a class="btn petit wa" target="_blank" rel="noopener" href="${lienWhatsApp(r.profiles.telephone, message)}">WhatsApp</a>` : ''}</div>`)
      .join('')}</div>
    <div class="actions-dialog"><button class="btn" id="fermer">Fermer</button></div>`;
  document.body.append(d);
  $('#fermer', d).addEventListener('click', () => d.close());
  d.addEventListener('close', () => d.remove());
  d.showModal();
}

// ---------------------------------------------------------------------
// Cours récurrents (modèles)
// ---------------------------------------------------------------------
async function vueModeles(racine) {
  $('#zone').innerHTML = `<section class="carte" id="modeles"><div class="squelette"></div></section>
    <p class="discret" style="font-size:13px;margin-top:12px">Un cours récurrent se répète chaque semaine. Cliquez sur « Générer les séances » pour créer les séances des semaines à venir ; les modifications d’un modèle s’appliquent aux prochaines séances générées, pas à celles déjà créées.</p>`;
  const { data, error } = await sb
    .from('modeles_cours')
    .select('*, profil_coach:profiles!modeles_cours_coach_id_fkey(nom)')
    .order('jour', { ascending: true })
    .order('heure', { ascending: true });
  if (error) return ($('#modeles').innerHTML = `<p class="erreur">${e(messageErreur(error))}</p>`);
  $('#modeles').innerHTML = data.length
    ? `<div class="tableau-conteneur"><table>
      <thead><tr><th>Jour</th><th>Heure</th><th>Cours</th><th>Coach</th><th>Salle</th><th class="droite">Places</th><th>Statut</th><th></th></tr></thead>
      <tbody>${data
        .map(
          (m) => `<tr style="${m.actif ? '' : 'opacity:.5'}">
          <td><b>${JOURS[m.jour - 1]}</b></td>
          <td class="num">${m.heure.slice(0, 5)} <small class="discret">· ${m.duree_min} min</small></td>
          <td>${e(m.titre)}<br><small class="discret">${CATEGORIES[m.categorie]}</small></td>
          <td>${e(m.profil_coach?.nom || '—')}</td>
          <td>${e(m.salle || '—')}</td>
          <td class="droite num">${m.capacite}</td>
          <td>${m.actif ? '<span class="pastille p-ok">Actif</span>' : '<span class="pastille p-inactif">En pause</span>'}</td>
          <td class="droite"><button class="btn petit" data-modele="${m.id}">Modifier</button></td>
        </tr>`,
        )
        .join('')}</tbody></table></div>`
    : '<p class="vide">Aucun cours récurrent. Créez-en un avec « + Cours récurrent ».</p>';
  $$('[data-modele]').forEach((b) => b.addEventListener('click', () => editerModele(data.find((m) => m.id === b.dataset.modele), racine)));
}

function editerModele(m, racine) {
  const d = document.createElement('dialog');
  d.innerHTML = `<form method="dialog" class="formulaire">
    <h2 class="plein">${m ? 'Modifier le cours récurrent' : 'Nouveau cours récurrent'}</h2>
    <div class="plein"><label class="libelle">Titre</label><input class="champ" name="titre" required maxlength="80" value="${e(m?.titre || '')}" placeholder="ex. Zumba"></div>
    <div><label class="libelle">Catégorie</label><select class="champ" name="categorie">${optionsCategorie(m?.categorie || 'cardio')}</select></div>
    <div><label class="libelle">Coach *</label><select class="champ" name="coach_id" required>${optionsCoach(m?.coach_id)}</select></div>
    <div><label class="libelle">Jour</label><select class="champ" name="jour">${JOURS.map((j, i) => `<option value="${i + 1}" ${m?.jour === i + 1 ? 'selected' : ''}>${j}</option>`).join('')}</select></div>
    <div><label class="libelle">Heure</label><input class="champ" type="time" name="heure" required value="${m?.heure?.slice(0, 5) || '18:00'}"></div>
    <div><label class="libelle">Durée (min)</label><input class="champ" type="number" min="10" max="300" name="duree_min" value="${m?.duree_min ?? 60}"></div>
    <div><label class="libelle">Places</label><input class="champ" type="number" min="1" name="capacite" value="${m?.capacite ?? 15}"></div>
    <div><label class="libelle">Salle</label><input class="champ" name="salle" value="${e(m?.salle || '')}"></div>
    <div><label class="libelle">Statut</label><select class="champ" name="actif"><option value="true">Actif</option><option value="false" ${m && !m.actif ? 'selected' : ''}>En pause (plus de nouvelles séances)</option></select></div>
    <div class="actions-dialog plein">
      ${m ? '<button class="btn danger" value="supprimer" formnovalidate style="margin-right:auto">Supprimer</button>' : ''}
      <button class="btn" value="fermer" formnovalidate>Fermer</button>
      <button class="btn lime" value="ok">Enregistrer</button>
    </div>
  </form>`;
  document.body.append(d);
  d.addEventListener('close', async () => {
    const action = d.returnValue;
    const v = Object.fromEntries(new FormData($('form', d)));
    d.remove();
    if (action === 'supprimer') {
      const { error } = await sb.from('modeles_cours').delete().eq('id', m.id);
      if (error) return toast(messageErreur(error), true);
      toast('Cours récurrent supprimé (les séances déjà créées sont conservées)');
      return vueModeles(racine);
    }
    if (action !== 'ok') return;
    const ligne = {
      titre: v.titre.trim(),
      categorie: v.categorie,
      coach_id: v.coach_id || null,
      jour: Number(v.jour),
      heure: v.heure,
      duree_min: Number(v.duree_min),
      capacite: Number(v.capacite),
      salle: v.salle.trim() || null,
      actif: v.actif === 'true',
    };
    const { error } = m ? await sb.from('modeles_cours').update(ligne).eq('id', m.id) : await sb.from('modeles_cours').insert(ligne);
    if (error) return toast(messageErreur(error), true);
    toast(m ? 'Cours récurrent modifié' : 'Cours récurrent créé : pensez à générer les séances');
    vueModeles(racine);
  });
  d.showModal();
}

function generer(racine) {
  const d = document.createElement('dialog');
  d.innerHTML = `<form method="dialog">
    <h2>Générer les séances</h2>
    <p class="discret">Crée les séances des cours récurrents actifs, à partir d’aujourd’hui. Les séances déjà créées ne sont pas dupliquées.</p>
    <label class="libelle">Jusqu’à</label>
    <select class="champ" name="semaines">
      <option value="1">1 semaine</option><option value="2">2 semaines</option>
      <option value="4" selected>4 semaines</option><option value="8">8 semaines</option>
    </select>
    <div class="actions-dialog"><button class="btn" value="fermer" formnovalidate>Fermer</button><button class="btn lime" value="ok">Générer</button></div>
  </form>`;
  document.body.append(d);
  d.addEventListener('close', async () => {
    const semaines = Number(new FormData($('form', d)).get('semaines'));
    const action = d.returnValue;
    d.remove();
    if (action !== 'ok') return;
    const debut = new Date();
    const { data, error } = await sb.rpc('generer_planning', { p_debut: isoJour(debut), p_fin: isoJour(plusJours(debut, semaines * 7)) });
    if (error) return toast(messageErreur(error), true);
    toast(data ? `${data} séance${data > 1 ? 's' : ''} créée${data > 1 ? 's' : ''}` : 'Le planning était déjà à jour');
    pagePlanning(racine);
  });
  d.showModal();
}
