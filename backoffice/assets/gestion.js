// Pages de gestion : paiements, membres, formules, équipe, réglages
import {
  $, $$, aujourdhui, chiffresTelephone, dateCourte, demander, e, espacerTelephone, exporterCsv, fcfa, heure, initiales,
  isoJour, joursEntre, lienWhatsApp, messageErreur, moyens, nombre, saisieTelephone, sb, telephone, toast,
} from './outils.js';

const charge = '<div class="squelette"></div>';

// ---------------------------------------------------------------------
// Paiements
// ---------------------------------------------------------------------
export async function pagePaiements(racine) {
  const il30j = new Date();
  il30j.setDate(il30j.getDate() - 29);
  racine.innerHTML = `
    <div class="entete"><div><h1>Paiements</h1><p>Encaissements enregistrés à l’accueil</p></div>
      <button class="btn" id="export">Exporter (CSV)</button></div>
    <div class="barre-outils">
      <input class="champ" type="date" id="du" value="${isoJour(il30j)}" style="width:auto" aria-label="Du" />
      <input class="champ" type="date" id="au" value="${aujourdhui()}" style="width:auto" aria-label="Au" />
      <select class="champ" id="moyen" style="width:auto" aria-label="Moyen de paiement">
        <option value="">Tous les moyens</option>
        ${Object.entries(moyens).map(([id, m]) => `<option value="${id}">${m.nom}</option>`).join('')}
      </select>
      <input class="champ recherche" id="q" placeholder="Rechercher un membre…" />
      <span class="espace"></span>
      <div id="total" class="syne" style="font-size:20px;font-weight:700"></div>
    </div>
    <section class="carte" id="liste">${charge}</section>`;

  let lignes = [];
  const charger = async () => {
    const { data, error } = await sb
      .from('abonnements')
      .select('id, debut, fin, montant, moyen_paiement, annule, motif_annulation, created_at, formules(nom), membre:profiles!abonnements_membre_id_fkey(nom, numero, telephone), caissier:profiles!abonnements_cree_par_fkey(nom)')
      .gte('created_at', `${$('#du').value}T00:00:00`)
      .lte('created_at', `${$('#au').value}T23:59:59`)
      .order('created_at', { ascending: false })
      .limit(1000);
    if (error) return ($('#liste').innerHTML = `<p class="erreur">${e(messageErreur(error))}</p>`);
    lignes = data;
    afficher();
  };
  const filtrees = () => {
    const q = $('#q').value.trim().toLowerCase();
    const m = $('#moyen').value;
    return lignes.filter((l) => (!m || l.moyen_paiement === m) && (!q || `${l.membre?.nom} ${l.membre?.numero}`.toLowerCase().includes(q)));
  };
  const afficher = () => {
    const liste = filtrees();
    const valides = liste.filter((l) => !l.annule);
    $('#total').innerHTML = `${fcfa(valides.reduce((s, l) => s + l.montant, 0))} <small class="discret" style="font:600 13px 'Plus Jakarta Sans'">· ${valides.length} paiements</small>`;
    $('#liste').innerHTML = liste.length
      ? `<div class="tableau-conteneur"><table>
        <thead><tr><th>Date</th><th>Membre</th><th>Formule</th><th>Période</th><th>Moyen</th><th class="droite">Montant</th><th></th></tr></thead>
        <tbody>${liste
          .map(
            (l) => `<tr style="${l.annule ? 'opacity:.5' : ''}">
            <td class="num">${dateCourte(l.created_at)} <span class="discret">${heure(l.created_at)}</span></td>
            <td><div class="personne"><span class="avatar">${e(initiales(l.membre?.nom))}</span><div><b>${e(l.membre?.nom)}</b><small>${e(l.membre?.numero)}</small></div></div></td>
            <td>${e(l.formules?.nom)}</td>
            <td class="num discret">${dateCourte(l.debut)} → ${dateCourte(l.fin)}</td>
            <td><span class="pastille sans-point" style="color:${moyens[l.moyen_paiement]?.couleur};background:var(--sureleve)">${e(moyens[l.moyen_paiement]?.nom)}</span></td>
            <td class="droite num"><b>${fcfa(l.montant)}</b>${l.caissier ? `<br><small class="discret">par ${e(l.caissier.nom)}</small>` : ''}</td>
            <td class="droite">${l.annule ? `<span class="pastille p-danger" title="${e(l.motif_annulation)}">Annulé</span>` : `<button class="btn petit danger" data-annuler="${l.id}">Annuler</button>`}</td>
          </tr>`,
          )
          .join('')}</tbody></table></div>`
      : '<p class="vide">Aucun paiement sur cette période</p>';
    $$('[data-annuler]').forEach((b) =>
      b.addEventListener('click', async () => {
        const l = lignes.find((x) => x.id === b.dataset.annuler);
        const motif = await demander({
          titre: 'Annuler ce paiement ?',
          texte: `${l.formules?.nom} de ${l.membre?.nom} (${fcfa(l.montant)}). L’abonnement ne donnera plus accès à la salle.`,
          champ: 'Motif (ex. erreur de saisie, remboursé…)',
          bouton: 'Annuler le paiement',
          danger: true,
        });
        if (!motif) return;
        const { error } = await sb.rpc('annuler_abonnement', { p_abonnement: l.id, p_motif: motif });
        if (error) return toast(messageErreur(error), true);
        toast('Paiement annulé');
        charger();
      }),
    );
  };

  ['#du', '#au'].forEach((s) => $(s).addEventListener('change', charger));
  $('#moyen').addEventListener('change', afficher);
  $('#q').addEventListener('input', afficher);
  $('#export').addEventListener('click', () =>
    exporterCsv(`paiements_${$('#du').value}_${$('#au').value}.csv`, [
      { titre: 'Date', valeur: (l) => dateCourte(l.created_at) },
      { titre: 'Heure', valeur: (l) => heure(l.created_at) },
      { titre: 'Numéro', valeur: (l) => l.membre?.numero },
      { titre: 'Membre', valeur: (l) => l.membre?.nom },
      { titre: 'Formule', valeur: (l) => l.formules?.nom },
      { titre: 'Début', valeur: (l) => dateCourte(l.debut) },
      { titre: 'Fin', valeur: (l) => dateCourte(l.fin) },
      { titre: 'Moyen', valeur: (l) => moyens[l.moyen_paiement]?.nom },
      { titre: 'Montant (FCFA)', valeur: (l) => l.montant },
      { titre: 'Encaissé par', valeur: (l) => l.caissier?.nom },
      { titre: 'Statut', valeur: (l) => (l.annule ? `Annulé : ${l.motif_annulation}` : 'Valide') },
    ], filtrees()),
  );
  charger();
}

// ---------------------------------------------------------------------
// Membres
// ---------------------------------------------------------------------
function statut(m) {
  const fin = m.fin;
  if (!fin) return { cle: 'aucun', html: '<span class="pastille p-inactif">Aucun abonnement</span>' };
  const j = joursEntre(aujourdhui(), fin) + 1;
  if (j <= 0) return { cle: 'expire', html: `<span class="pastille p-danger">Expiré le ${dateCourte(fin)}</span>` };
  if (j <= 7) return { cle: 'bientot', html: `<span class="pastille p-alerte">Expire dans ${j} j</span>` };
  return { cle: 'actif', html: `<span class="pastille p-ok">Actif · ${j} j</span>` };
}

export async function pageMembres(racine) {
  racine.innerHTML = `
    <div class="entete"><div><h1>Membres</h1><p id="compte">Registre du club</p></div>
      <button class="btn" id="export">Exporter (CSV)</button></div>
    <div class="barre-outils">
      <input class="champ recherche" id="q" placeholder="Nom, téléphone ou numéro TF-…" />
      <div class="segment" role="group" aria-label="Statut">
        ${[['tous', 'Tous'], ['demande', 'Demandes app'], ['actif', 'Actifs'], ['bientot', 'Expirent sous 7 j'], ['expire', 'Expirés'], ['aucun', 'Sans abonnement']]
          .map(([id, nom], i) => `<button data-f="${id}" aria-pressed="${i === 0}">${nom}</button>`).join('')}
      </div>
    </div>
    <section class="carte" id="liste">${charge}</section>`;

  let membres = [];
  const charger = async () => {
    const { data, error } = await sb
      .from('profiles')
      .select('id, nom, telephone, numero, role, created_at, photo_le, abonnements!abonnements_membre_id_fkey(fin, annule, montant, formules(nom)), demandes_formule(formule_id, created_at, formules(nom, prix))')
      .is('supprime_le', null)
      .order('nom', { ascending: true });
    if (error) return ($('#liste').innerHTML = `<p class="erreur">${e(messageErreur(error))}</p>`);
    membres = data.map((m) => {
      const abos = m.abonnements.filter((a) => !a.annule).sort((a, b) => b.fin.localeCompare(a.fin));
      // Relation 1-1 : objet, ou liste selon la version de l'API
      const demande = Array.isArray(m.demandes_formule) ? m.demandes_formule[0] : m.demandes_formule;
      return { ...m, demande: demande || null, fin: abos[0]?.fin, formule: abos[0]?.formules?.nom, total: abos.reduce((s, a) => s + a.montant, 0), nbAbos: abos.length };
    });
    const nbDemandes = membres.filter((m) => m.demande).length;
    $('[data-f="demande"]').textContent = nbDemandes ? `Demandes app (${nbDemandes})` : 'Demandes app';
    afficher();
  };
  let filtre = 'tous';
  const filtres = () => {
    const q = $('#q').value.trim().toLowerCase().replace(/\s/g, '');
    const garde = (m) => filtre === 'tous' || (filtre === 'demande' ? !!m.demande : statut(m).cle === filtre);
    return membres.filter((m) => garde(m) && (!q || `${m.nom}${m.telephone}${m.numero}`.toLowerCase().replace(/\s/g, '').includes(q)));
  };
  const afficher = () => {
    const liste = filtres();
    $('#compte').textContent = `${liste.length} sur ${membres.length} comptes`;
    $('#liste').innerHTML = liste.length
      ? `<div class="tableau-conteneur"><table>
        <thead><tr><th>Membre</th><th>Téléphone</th><th>Formule</th><th>Statut</th><th class="droite">Total payé</th></tr></thead>
        <tbody>${liste
          .slice(0, 300)
          .map(
            (m) => `<tr class="cliquable" data-id="${m.id}">
            <td><div class="personne"><span class="avatar">${e(initiales(m.nom))}</span><div><b>${e(m.nom || 'Sans nom')}</b><small>${e(m.numero)}${m.role !== 'membre' ? ' · équipe' : ''}</small></div></div></td>
            <td class="num">${e(telephone(m.telephone))}</td>
            <td>${e(m.formule || '—')}</td>
            <td>${statut(m).html}${m.demande ? `<br><span class="pastille p-info" style="margin-top:6px" title="Demandée dans l’application le ${dateCourte(m.demande.created_at)}">Demande : ${e(m.demande.formules?.nom)}</span>` : ''}</td>
            <td class="droite num">${fcfa(m.total)}<br><small class="discret">${m.nbAbos} paiement${m.nbAbos > 1 ? 's' : ''}</small></td>
          </tr>`,
          )
          .join('')}</tbody></table></div>`
      : '<p class="vide">Aucun membre ne correspond</p>';
    $$('tr[data-id]').forEach((tr) => tr.addEventListener('click', () => ficheMembre(membres.find((m) => m.id === tr.dataset.id), charger)));
  };
  $('#q').addEventListener('input', afficher);
  $$('.segment button').forEach((b) =>
    b.addEventListener('click', () => {
      filtre = b.dataset.f;
      $$('.segment button').forEach((x) => x.setAttribute('aria-pressed', x === b));
      afficher();
    }),
  );
  $('#export').addEventListener('click', () =>
    exporterCsv(`membres_${aujourdhui()}.csv`, [
      { titre: 'Numéro', valeur: (m) => m.numero },
      { titre: 'Nom', valeur: (m) => m.nom },
      { titre: 'Téléphone', valeur: (m) => telephone(m.telephone) },
      { titre: 'Inscrit le', valeur: (m) => dateCourte(m.created_at) },
      { titre: 'Dernière formule', valeur: (m) => m.formule },
      { titre: 'Fin d’abonnement', valeur: (m) => (m.fin ? dateCourte(m.fin) : '') },
      { titre: 'Total payé (FCFA)', valeur: (m) => m.total },
      { titre: 'Formule demandée', valeur: (m) => m.demande?.formules?.nom || '' },
    ], filtres()),
  );
  charger();
}

async function ficheMembre(m, apres) {
  const d = document.createElement('dialog');
  d.style.width = 'min(720px, calc(100vw - 32px))';
  d.innerHTML = `<div class="personne" style="margin-bottom:16px"><span class="avatar" id="photo" style="width:72px;height:72px;font-size:22px;overflow:hidden">${e(initiales(m.nom))}</span>
      <div><h2>${e(m.nom)}</h2><small>${e(m.numero)} · ${e(telephone(m.telephone))} · inscrit le ${dateCourte(m.created_at)}</small></div></div>
    <div id="fiche">${charge}</div>
    <div class="actions-dialog">
      ${m.telephone ? `<a class="btn wa" target="_blank" rel="noopener" href="${lienWhatsApp(m.telephone, `Bonjour ${m.nom.split(' ')[0]}, c’est l’accueil Teranga Fitness.`)}">WhatsApp</a>` : ''}
      <button class="btn" id="fermer">Fermer</button></div>`;
  document.body.append(d);
  $('#fermer', d).addEventListener('click', () => d.close());
  d.addEventListener('close', () => d.remove());
  d.showModal();

  // Photo d'identification prise à l'accueil (fichier privé : lien signé de courte durée)
  if (m.photo_le) {
    sb.storage.from('photos').createSignedUrl(`${m.id}.jpg`, 600).then(({ data: lien }) => {
      if (lien?.signedUrl) $('#photo', d).innerHTML = `<img src="${e(lien.signedUrl)}" alt="Photo de ${e(m.nom)}" style="width:100%;height:100%;object-fit:cover">`;
    });
  }

  const [abos, passages, formules] = await Promise.all([
    sb.from('abonnements').select('debut, fin, montant, moyen_paiement, annule, created_at, formules(nom)').eq('membre_id', m.id).order('created_at', { ascending: false }),
    sb.from('passages').select('created_at, autorise, motif').eq('membre_id', m.id).order('created_at', { ascending: false }).limit(200),
    sb.from('formules').select('id, nom, prix, duree_jours').eq('actif', true).order('ordre', { ascending: true }),
  ]);
  const p = passages.data || [];
  const il30j = Date.now() - 30 * 864e5;
  $('#fiche', d).innerHTML = `
    <div class="tuiles" style="margin-bottom:16px">
      <div class="tuile"><span class="etiquette">Total payé</span><div class="valeur">${fcfa(m.total)}</div></div>
      <div class="tuile"><span class="etiquette">Passages 30 j</span><div class="valeur">${p.filter((x) => x.autorise && new Date(x.created_at) > il30j).length}</div></div>
      <div class="tuile"><span class="etiquette">Dernière visite</span><div class="valeur" style="font-size:18px">${p.find((x) => x.autorise) ? dateCourte(p.find((x) => x.autorise).created_at) : '—'}</div></div>
    </div>
    ${m.role === 'membre' ? formulaireAbonnement(m, formules.data || []) : ''}
    <h3 style="margin-bottom:8px">Abonnements</h3>
    <table><tbody>${(abos.data || [])
      .map((a) => `<tr style="${a.annule ? 'opacity:.5' : ''}"><td>${e(a.formules?.nom)}</td><td class="num discret">${dateCourte(a.debut)} → ${dateCourte(a.fin)}</td><td>${e(moyens[a.moyen_paiement]?.nom)}</td><td class="droite num">${fcfa(a.montant)}${a.annule ? ' · annulé' : ''}</td></tr>`)
      .join('') || '<tr><td class="vide">Aucun abonnement</td></tr>'}</tbody></table>`;
  if (m.role === 'membre') brancherAbonnement(d, m, formules.data || [], apres);
}

// Début du prochain abonnement : lendemain de l'échéance en cours, ou aujourd'hui (même règle que le serveur)
function debutProchain(fin) {
  const auj = aujourdhui();
  if (!fin || fin < auj) return auj;
  const d = new Date(`${fin}T12:00:00`);
  d.setDate(d.getDate() + 1);
  return isoJour(d);
}

function formulaireAbonnement(m, formules) {
  const choisie = formules.find((f) => f.id === m.demande?.formule_id) || formules.find((f) => f.nom === m.formule) || formules.find((f) => f.duree_jours === 30) || formules[0];
  return `<section class="carte" style="margin-bottom:16px;background:var(--sureleve)">
    <header><div><h3>Attribuer un abonnement</h3><p id="abo-debut"></p></div></header>
    ${m.demande ? `<p style="margin:0 0 12px;display:flex;flex-wrap:wrap;gap:8px;align-items:center"><span class="pastille p-info">Demandé dans l’app : ${e(m.demande.formules?.nom)}</span><small class="discret">le ${dateCourte(m.demande.created_at)}</small><button class="btn petit" id="abo-ecarter" type="button">Écarter la demande</button></p>` : ''}
    <form class="formulaire" id="abo-form">
      <div><label class="libelle" for="abo-formule">Formule</label><select class="champ" id="abo-formule">${formules
        .map((f) => `<option value="${f.id}" ${f.id === choisie?.id ? 'selected' : ''}>${e(f.nom)} · ${fcfa(f.prix)}${f.id === m.demande?.formule_id ? ' (demandée)' : ''}</option>`)
        .join('')}</select></div>
      <div><label class="libelle" for="abo-moyen">Moyen de paiement</label><select class="champ" id="abo-moyen">${Object.entries(moyens)
        .map(([id, x]) => `<option value="${id}">${x.nom}</option>`)
        .join('')}</select></div>
      <div class="plein"><button class="btn lime" id="abo-valider">Encaisser</button></div>
    </form></section>`;
}

function brancherAbonnement(d, m, formules, apres) {
  const debut = debutProchain(m.fin);
  const majTexte = () => {
    const f = formules.find((x) => x.id === $('#abo-formule', d).value);
    if (!f) return;
    const fin = new Date(`${debut}T12:00:00`);
    fin.setDate(fin.getDate() + f.duree_jours - 1);
    $('#abo-debut', d).textContent = `Du ${dateCourte(debut)} au ${dateCourte(isoJour(fin))}${debut > aujourdhui() ? ', à la suite de l’abonnement en cours' : ''}`;
    $('#abo-valider', d).textContent = `Encaisser ${fcfa(f.prix)}`;
  };
  $('#abo-formule', d).addEventListener('change', majTexte);
  majTexte();

  $('#abo-ecarter', d)?.addEventListener('click', async () => {
    const { error } = await sb.rpc('annuler_demande_formule', { p_membre: m.id });
    if (error) return toast(messageErreur(error), true);
    toast('Demande écartée');
    d.close();
    apres?.();
  });

  $('#abo-form', d).addEventListener('submit', async (ev) => {
    ev.preventDefault();
    const f = formules.find((x) => x.id === $('#abo-formule', d).value);
    const moyen = $('#abo-moyen', d).value;
    const ok = await demander({
      titre: 'Confirmer l’encaissement',
      texte: `${f.nom} pour ${m.nom} : ${fcfa(f.prix)} en ${moyens[moyen].nom}. ${$('#abo-debut', d).textContent}.`,
      bouton: 'Encaisser',
    });
    if (!ok) return;
    const { error } = await sb.rpc('enregistrer_abonnement', { p_membre: m.id, p_formule: f.id, p_moyen: moyen });
    if (error) return toast(messageErreur(error), true);
    toast(`${f.nom} activé pour ${m.nom}`);
    d.close();
    apres?.();
  });
}

// ---------------------------------------------------------------------
// Formules
// ---------------------------------------------------------------------
export async function pageFormules(racine) {
  racine.innerHTML = `
    <div class="entete"><div><h1>Formules</h1><p>Tarifs proposés à l’accueil et affichés dans l’application</p></div>
      <button class="btn lime" id="ajouter">+ Nouvelle formule</button></div>
    <section class="carte" id="liste">${charge}</section>`;
  const charger = async () => {
    const { data, error } = await sb.from('formules').select('*').order('ordre', { ascending: true });
    if (error) return ($('#liste').innerHTML = `<p class="erreur">${e(messageErreur(error))}</p>`);
    $('#liste').innerHTML = `<div class="tableau-conteneur"><table>
      <thead><tr><th>Formule</th><th>Durée</th><th class="droite">Prix</th><th class="droite">Prix / jour</th><th>Statut</th><th></th></tr></thead>
      <tbody>${data
        .map(
          (f) => `<tr style="${f.actif ? '' : 'opacity:.55'}">
          <td><b>${e(f.nom)}</b><br><small class="discret">${e(f.description || '')}</small></td>
          <td>${f.duree_jours} jour${f.duree_jours > 1 ? 's' : ''}</td>
          <td class="droite num"><b>${fcfa(f.prix)}</b></td>
          <td class="droite num discret">${nombre(f.prix / f.duree_jours)}</td>
          <td>${f.actif ? '<span class="pastille p-ok">En vente</span>' : '<span class="pastille p-inactif">Masquée</span>'}</td>
          <td class="droite"><button class="btn petit" data-id="${f.id}">Modifier</button></td>
        </tr>`,
        )
        .join('')}</tbody></table></div>`;
    $$('[data-id]').forEach((b) => b.addEventListener('click', () => editerFormule(data.find((f) => f.id === b.dataset.id), charger)));
  };
  $('#ajouter').addEventListener('click', () => editerFormule(null, charger));
  charger();
}

function editerFormule(f, apres) {
  const d = document.createElement('dialog');
  d.innerHTML = `<form method="dialog" class="formulaire">
    <h2 class="plein">${f ? 'Modifier la formule' : 'Nouvelle formule'}</h2>
    <div class="plein"><label class="libelle">Nom</label><input class="champ" name="nom" required maxlength="80" value="${e(f?.nom || '')}"></div>
    <div class="plein"><label class="libelle">Description</label><input class="champ" name="description" value="${e(f?.description || '')}"></div>
    <div><label class="libelle">Durée (jours)</label><input class="champ" name="duree_jours" type="number" min="1" required value="${f?.duree_jours ?? 30}"></div>
    <div><label class="libelle">Prix (FCFA)</label><input class="champ" name="prix" type="number" min="0" step="500" required value="${f?.prix ?? ''}"></div>
    <div><label class="libelle">Ordre d’affichage</label><input class="champ" name="ordre" type="number" value="${f?.ordre ?? 100}"></div>
    <div><label class="libelle">Statut</label><select class="champ" name="actif"><option value="true">En vente</option><option value="false" ${f && !f.actif ? 'selected' : ''}>Masquée</option></select></div>
    <p class="discret plein" style="margin:0;font-size:13px">Changer un prix n’affecte pas les abonnements déjà payés.</p>
    <div class="actions-dialog plein"><button class="btn" value="annuler" formnovalidate>Annuler</button><button class="btn lime" value="ok">Enregistrer</button></div>
  </form>`;
  document.body.append(d);
  d.addEventListener('close', async () => {
    if (d.returnValue === 'ok') {
      const v = Object.fromEntries(new FormData($('form', d)));
      const ligne = { nom: v.nom.trim(), description: v.description.trim() || null, duree_jours: Number(v.duree_jours), prix: Number(v.prix), ordre: Number(v.ordre), actif: v.actif === 'true' };
      const { error } = f ? await sb.from('formules').update(ligne).eq('id', f.id) : await sb.from('formules').insert(ligne);
      if (error) toast(messageErreur(error), true);
      else {
        toast('Formule enregistrée');
        apres();
      }
    }
    d.remove();
  });
  d.showModal();
}

// ---------------------------------------------------------------------
// Équipe
// ---------------------------------------------------------------------
export async function pageEquipe(racine, moi) {
  racine.innerHTML = `
    <div class="entete"><div><h1>Équipe</h1><p>Accès à l’espace staff (scanner, encaissement) et au back-office (admin)</p></div></div>
    <div class="grille g2">
      <section class="carte"><header><div><h2>Membres de l’équipe</h2></div></header><div id="equipe">${charge}</div></section>
      <section class="carte"><header><div><h2>Ajouter quelqu’un</h2><p>La personne doit d’abord créer son compte dans l’application</p></div></header>
        <input class="champ" id="q" placeholder="Nom, téléphone ou numéro TF-…" />
        <div class="liste-actions" id="resultats" style="margin-top:8px"></div></section>
    </div>
    <section class="carte" style="margin-top:16px"><h3>Rôles</h3>
      <p class="discret" style="margin:6px 0 0"><b style="color:var(--texte)">Coach</b> : voit ses cours et leurs inscrits, fait l’appel. Apparaît sur la vitrine avec sa fiche.<br>
      <b style="color:var(--texte)">Staff</b> : scanner les entrées, encaisser, gérer les cours et relancer les membres depuis l’application.<br>
      <b style="color:var(--texte)">Admin</b> : en plus, back-office, chiffres d’affaires, formules, réglages, équipe et annulation de paiements.</p></section>`;

  const { data, error } = await sb.from('profiles').select('id, nom, numero, telephone, role, specialite, bio').is('supprime_le', null).order('nom', { ascending: true });
  if (error) return ($('#equipe').innerHTML = `<p class="erreur">${e(messageErreur(error))}</p>`);

  const definir = async (id, role) => {
    const { error: err } = await sb.rpc('definir_role', { p_membre: id, p_role: role });
    if (err) return toast(messageErreur(err), true);
    toast('Rôle mis à jour');
    pageEquipe(racine, moi);
  };
  const choix = (p) => `<select class="champ" style="width:auto;min-height:34px;padding:4px 10px" data-role="${p.id}" ${p.id === moi ? 'disabled title="Vous ne pouvez pas modifier votre propre rôle"' : ''}>
      ${['membre', 'coach', 'staff', 'admin'].map((r) => `<option value="${r}" ${p.role === r ? 'selected' : ''}>${{ membre: 'Membre', coach: 'Coach', staff: 'Staff', admin: 'Admin' }[r]}</option>`).join('')}</select>`;
  const ligne = (p) => `<div class="ligne"><span class="avatar">${e(initiales(p.nom))}</span>
      <div class="infos"><b>${e(p.nom)}${p.id === moi ? ' (vous)' : ''}</b><small>${p.role === 'coach' ? e(p.specialite || 'Spécialité à renseigner') : `${e(p.numero)} · ${e(telephone(p.telephone))}`}</small></div>
      ${p.role === 'coach' ? `<button class="btn petit" data-fiche="${p.id}">Fiche</button>` : ''}${choix(p)}</div>`;

  const equipe = data.filter((p) => p.role !== 'membre');
  $('#equipe').innerHTML = `<div class="liste-actions">${equipe.map(ligne).join('')}</div>`;
  const brancher = (zone) => {
    $$('[data-role]', zone).forEach((s) => s.addEventListener('change', () => definir(s.dataset.role, s.value)));
    $$('[data-fiche]', zone).forEach((b) => b.addEventListener('click', () => ficheCoach(data.find((p) => p.id === b.dataset.fiche), () => pageEquipe(racine, moi))));
  };
  brancher($('#equipe'));
  $('#q').addEventListener('input', () => {
    const q = $('#q').value.trim().toLowerCase().replace(/\s/g, '');
    const res = q.length < 2 ? [] : data.filter((p) => p.role === 'membre' && `${p.nom}${p.telephone}${p.numero}`.toLowerCase().replace(/\s/g, '').includes(q)).slice(0, 6);
    $('#resultats').innerHTML = res.map(ligne).join('') || (q.length >= 2 ? '<p class="vide">Aucun membre trouvé</p>' : '');
    brancher($('#resultats'));
  });
}

function ficheCoach(p, apres) {
  const d = document.createElement('dialog');
  d.innerHTML = `<form method="dialog" class="formulaire">
    <h2 class="plein">Fiche de ${e(p.nom)}</h2>
    <p class="discret plein" style="margin:-8px 0 0">Affichée sur la vitrine de l’application.</p>
    <div class="plein"><label class="libelle">Spécialité</label><input class="champ" name="specialite" maxlength="80" value="${e(p.specialite || '')}" placeholder="ex. Boxe & renforcement"></div>
    <div class="plein"><label class="libelle">Présentation courte</label><textarea class="champ" name="bio" rows="3" maxlength="400">${e(p.bio || '')}</textarea></div>
    <div class="actions-dialog plein"><button class="btn" value="annuler" formnovalidate>Annuler</button><button class="btn lime" value="ok">Enregistrer</button></div>
  </form>`;
  document.body.append(d);
  d.addEventListener('close', async () => {
    if (d.returnValue === 'ok') {
      const v = Object.fromEntries(new FormData($('form', d)));
      const { error } = await sb.rpc('maj_fiche_coach', { p_coach: p.id, p_specialite: v.specialite, p_bio: v.bio });
      if (error) toast(messageErreur(error), true);
      else {
        toast('Fiche enregistrée');
        apres();
      }
    }
    d.remove();
  });
  d.showModal();
}

// ---------------------------------------------------------------------
// Réglages
// ---------------------------------------------------------------------
export async function pageReglages(racine) {
  racine.innerHTML = `<div class="entete"><div><h1>Réglages</h1><p>Informations affichées sur la vitrine et dans l’application</p></div></div><section class="carte" id="form">${charge}</section>`;
  const { data: s, error } = await sb.from('settings').select('*').single();
  if (error) return ($('#form').innerHTML = `<p class="erreur">${e(messageErreur(error))}</p>`);
  $('#form').innerHTML = `<form class="formulaire" id="f">
    <div><label class="libelle">Nom de la salle</label><input class="champ" name="nom_salle" required value="${e(s.nom_salle)}"></div>
    <div><label class="libelle">Slogan</label><input class="champ" name="slogan" value="${e(s.slogan)}"></div>
    <div><label class="libelle">WhatsApp de l’accueil (+221)</label><input class="champ" name="whatsapp" required inputmode="tel" value="${e(espacerTelephone(chiffresTelephone(s.whatsapp)))}" placeholder="77 820 40 40"></div>
    <div><label class="libelle">Capacité de la salle (personnes)</label><input class="champ" type="number" min="1" name="capacite" value="${s.capacite}"></div>
    <div><label class="libelle" for="delai">Délai avant une nouvelle entrée (minutes)</label><input class="champ" type="number" min="0" max="1440" step="15" id="delai" name="delai_reentree_min" value="${s.delai_reentree_min ?? 120}"></div>
    <p class="discret" style="margin:0;font-size:13px;align-self:end">Un membre déjà entré est refusé au scan pendant ce délai : cela empêche de prêter son compte. 0 = désactivé. L’accueil peut toujours le faire entrer en saisissant son numéro.</p>
    <div class="plein"><label class="libelle">Adresse</label><input class="champ" name="adresse" value="${e(s.adresse || '')}"></div>
    <div><label class="libelle">Horaires (une ligne par plage)</label><textarea class="champ" rows="4" name="horaires">${e(s.horaires.join('\n'))}</textarea></div>
    <div><label class="libelle">Coachs affichés tant qu’aucun compte coach n’existe</label><textarea class="champ" rows="4" name="coachs">${e(s.coachs.map((c) => `${c.nom} — ${c.specialite || ''}`).join('\n'))}</textarea></div>
    <div><label class="libelle">Lien marchand Wave (optionnel)</label><input class="champ" name="lien_wave" value="${e(s.lien_wave || '')}" placeholder="https://pay.wave.com/m/…"></div>
    <div><label class="libelle">Code marchand Orange Money (optionnel)</label><input class="champ" name="code_om" value="${e(s.code_om || '')}"></div>
    <p class="discret plein" style="margin:0;font-size:13px">Les boutons Wave et Orange Money n’apparaissent sur la carte des membres que si ces champs sont remplis.</p>
    <div class="plein"><button class="btn lime">Enregistrer les réglages</button></div>
  </form>`;
  saisieTelephone($('#f [name=whatsapp]'));
  $('#f').addEventListener('submit', async (ev) => {
    ev.preventDefault();
    const v = Object.fromEntries(new FormData(ev.target));
    const lignes = (t) => t.split('\n').map((l) => l.trim()).filter(Boolean);
    const { error: err } = await sb
      .from('settings')
      .update({
        nom_salle: v.nom_salle.trim(),
        slogan: v.slogan.trim(),
        whatsapp: `221${chiffresTelephone(v.whatsapp)}`,
        capacite: Number(v.capacite),
        delai_reentree_min: Number(v.delai_reentree_min),
        adresse: v.adresse.trim() || null,
        horaires: lignes(v.horaires),
        coachs: lignes(v.coachs).map((l) => {
          const [nom, ...reste] = l.split(/\s+[—–-]\s+/);
          return { nom: nom.trim(), specialite: reste.join(' - ').trim() };
        }),
        lien_wave: v.lien_wave.trim() || null,
        code_om: v.code_om.trim() || null,
        updated_at: new Date().toISOString(),
      })
      .eq('id', 1);
    toast(err ? messageErreur(err) : 'Réglages enregistrés', !!err);
  });
}
