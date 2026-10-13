// Tableau de bord business : chiffre d'affaires, membres, fréquentation, cours et actions à mener
import { barresH, chaleur, colonnes, courbe, sparkline } from './graphes.js';
import {
  $, aujourdhui, compact, dateCourte, dateLongue, e, fcfa, initiales, isoJour, joursEntre, lienWhatsApp,
  messageErreur, moyens, nombre, pct, sb,
} from './outils.js';

const PERIODES = [
  { id: '7', nom: '7 jours' },
  { id: '30', nom: '30 jours' },
  { id: 'mois', nom: 'Ce mois' },
  { id: '90', nom: '3 mois' },
  { id: '365', nom: '12 mois' },
];
const JOURS = ['lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche'];

let periode = localStorage.getItem('bo-periode') || '30';

function bornes(id) {
  const fin = new Date();
  const debut = new Date();
  if (id === 'mois') debut.setDate(1);
  else debut.setDate(fin.getDate() - Number(id) + 1);
  return { debut: isoJour(debut), fin: isoJour(fin) };
}

function delta(actuel, precedent, { inverse = false, unite = '%' } = {}) {
  if (!precedent) return '<span class="delta stable">pas de période de comparaison</span>';
  const v = (actuel - precedent) / precedent;
  const sens = Math.abs(v) < 0.01 ? 'stable' : (v > 0) !== inverse ? 'hausse' : 'baisse';
  const fleche = v > 0.005 ? '↑' : v < -0.005 ? '↓' : '→';
  return `<span class="delta ${sens}">${fleche} ${Math.abs(Math.round(v * 100))} ${unite}</span>`;
}

export async function pageTableau(racine) {
  racine.innerHTML = `
    <div class="entete">
      <div><h1>Tableau de bord</h1><p id="sous-titre">Performance de la salle</p></div>
      <div class="segment" role="group" aria-label="Période">
        ${PERIODES.map((p) => `<button data-p="${p.id}" aria-pressed="${p.id === periode}">${p.nom}</button>`).join('')}
      </div>
    </div>
    <div id="tdb"><div class="grille g-hero"><div class="squelette" style="min-height:260px"></div><div class="squelette" style="min-height:260px"></div></div></div>`;
  racine.querySelectorAll('.segment button').forEach((b) =>
    b.addEventListener('click', () => {
      periode = b.dataset.p;
      localStorage.setItem('bo-periode', periode);
      pageTableau(racine);
    }),
  );

  const { debut, fin } = bornes(periode);
  $('#sous-titre').textContent = `Du ${dateCourte(debut)} au ${dateCourte(fin)} · comparé à la période précédente de même durée`;
  const [{ data: r, error }, { data: coachs }] = await Promise.all([
    sb.rpc('rapport_business', { p_debut: debut, p_fin: fin }),
    sb.rpc('rapport_coachs', { p_debut: debut, p_fin: fin }),
  ]);
  if (r) r.coachs = coachs || [];
  if (error) {
    $('#tdb').innerHTML = `<div class="carte"><p class="erreur">${e(messageErreur(error))}</p></div>`;
    return;
  }
  dessiner(r);
}

function dessiner(r) {
  const k = r.kpis;
  const jours = r.periode.jours;
  const panier = k.paiements ? k.ca / k.paiements : 0;
  const panierPrec = k.paiements_prec ? k.ca_prec / k.paiements_prec : 0;
  const tauxRenouv = k.echus ? k.renouveles / k.echus : null;
  const remplissage = k.places ? k.inscriptions / k.places : null;
  const presence = k.inscriptions_passees ? k.presences / k.inscriptions_passees : null;
  const aSecuriser = r.a_relancer.reduce((s, m) => s + (m.prix || 0), 0);
  const potentielPartis = r.partis.filter((m) => !m.venu_depuis).reduce((s, m) => s + (m.prix || 0), 0);

  $('#tdb').innerHTML = `
    <div class="grille g-hero">
      <section class="carte">
        <span class="etiquette">Chiffre d’affaires encaissé</span>
        <div class="hero-valeur num">${nombre(k.ca)}<small>FCFA</small></div>
        <div>${delta(k.ca, k.ca_prec)} <span class="discret">vs ${compact(k.ca_prec)} FCFA la période précédente</span></div>
        <div id="spark" style="margin:16px 0 4px"></div>
        <div class="grille g3" style="margin-top:12px">
          <div><span class="etiquette">Paiements</span><div class="syne" style="font-size:20px;font-weight:700">${nombre(k.paiements)}</div></div>
          <div><span class="etiquette">Moyenne / jour</span><div class="syne" style="font-size:20px;font-weight:700">${compact(k.ca / jours)}</div></div>
          <div><span class="etiquette">Panier moyen</span><div class="syne" style="font-size:20px;font-weight:700">${compact(panier)} ${delta(panier, panierPrec)}</div></div>
        </div>
      </section>
      <section class="carte">
        <header><div><h2>Ce qu’il faut retenir</h2><p>Constats calculés sur la période</p></div></header>
        <ul class="constats" id="constats"></ul>
      </section>
    </div>

    <div class="tuiles" style="margin:16px 0">
      ${tuile('Membres actifs', nombre(k.actifs), `${delta(k.actifs, k.actifs_debut)} depuis le début de la période`)}
      ${tuile('Nouveaux adhérents', nombre(k.nouveaux), `${delta(k.nouveaux, k.nouveaux_prec)} vs période précédente`)}
      ${tuile('Taux de renouvellement', tauxRenouv == null ? '—' : pct(tauxRenouv), `${k.renouveles} renouvelés sur ${k.echus} arrivés à échéance`)}
      ${tuile('Entrées par jour', (k.entrees / jours).toLocaleString('fr-FR', { maximumFractionDigits: 1 }), `${delta(k.entrees, k.entrees_prec)} · ${nombre(k.entrees)} au total`)}
      ${tuile('Remplissage des cours', remplissage == null ? '—' : pct(remplissage), `${nombre(k.inscriptions)} inscriptions pour ${nombre(k.places)} places`)}
      ${tuile('Présence aux cours', presence == null ? '—' : pct(presence), 'des inscrits sont venus (cours passés)')}
    </div>

    <div class="grille g2">
      <section class="carte"><header><div><h2>Chiffre d’affaires</h2><p id="ca-pas"></p></div></header><div id="g-ca"></div></section>
      <section class="carte"><header><div><h2>Membres actifs</h2><p>Abonnements en cours, jour par jour</p></div></header><div id="g-actifs"></div></section>
    </div>

    <div class="grille g2" style="margin-top:16px">
      <section class="carte"><header><div><h2>Ventes par formule</h2><p>Part du chiffre d’affaires et nombre de ventes</p></div></header><div id="g-formules"></div></section>
      <section class="carte"><header><div><h2>Moyens de paiement</h2><p>Montant encaissé par canal</p></div></header><div id="g-moyens"></div>
        <p class="discret" style="margin:16px 0 0;font-size:13px" id="caisse"></p></section>
    </div>

    <div class="grille g2" style="margin-top:16px">
      <section class="carte"><header><div><h2>Heures de pointe</h2><p>Entrées validées par jour et par heure</p></div></header><div id="g-chaleur" data-semaines="${Math.max(1, Math.round(jours / 7))}"></div></section>
      <section class="carte"><header><div><h2>Cours collectifs</h2><p>Remplissage et présence par type de cours</p></div></header><div id="t-cours"></div></section>
    </div>

    <section class="carte" style="margin-top:16px"><header><div><h2>Coachs</h2><p>Séances données, remplissage et présence des inscrits sur la période</p></div></header><div id="t-coachs"></div></section>

    <h2 style="margin:32px 0 4px">Actions à mener</h2>
    <p class="discret" style="margin:0 0 16px">Listes à jour aujourd’hui, indépendantes de la période choisie</p>
    <div class="grille g3">
      ${carteAction('a-relancer', 'Revenu à sécuriser', 'Abonnements qui expirent dans les 7 jours', aSecuriser, r.a_relancer.length)}
      ${carteAction('a-risque', 'Membres qui décrochent', 'Abonnement actif mais pas venus depuis 10 jours', null, r.a_risque.length)}
      ${carteAction('partis', 'À reconquérir', 'Partis ces 60 derniers jours sans renouveler', potentielPartis, r.partis.length)}
    </div>
    <section class="carte" style="margin-top:16px"><header><div><h2>Les plus assidus</h2><p>Nombre de passages sur la période · à remercier ou mettre en avant</p></div></header><div id="fideles"></div></section>`;

  sparkline($('#spark'), r.par_jour.map((j) => j.ca), { hauteur: 72 });
  graphiqueCa(r.par_jour);
  graphiqueActifs(r.par_jour);
  barresH(
    $('#g-formules'),
    r.par_formule.map((f) => ({ nom: f.nom, valeur: f.ca, sous: `${f.nb} vente${f.nb > 1 ? 's' : ''}` })),
    { format: compact },
  );
  barresH(
    $('#g-moyens'),
    r.par_moyen.map((m) => ({ nom: moyens[m.moyen]?.nom || m.moyen, point: moyens[m.moyen]?.couleur, valeur: m.ca, sous: `${m.nb} paiement${m.nb > 1 ? 's' : ''}` })),
    { format: compact },
  );
  const especes = r.par_moyen.find((m) => m.moyen === 'especes');
  $('#caisse').textContent = especes ? `Espèces : ${fcfa(especes.ca)} à rapprocher de la caisse (${especes.nb} paiements).` : '';
  chaleur($('#g-chaleur'), r.affluence);
  tableCours(r.cours);
  tableCoachs(r.coachs);
  listeRelancer(r.a_relancer);
  listeRisque(r.a_risque);
  listePartis(r.partis);
  listeFideles(r.fideles);
  constats(r, { tauxRenouv, remplissage, presence, aSecuriser, potentielPartis });
}

const tuile = (titre, valeur, aide) =>
  `<div class="tuile"><span class="etiquette">${titre}</span><div class="valeur num">${valeur}</div><div class="aide">${aide}</div></div>`;

const carteAction = (id, titre, sous, montant, n) => `
  <section class="carte">
    <header><div><h2>${titre}</h2><p>${sous}</p></div><span class="pastille ${n ? 'p-alerte' : 'p-succes'}">${n}</span></header>
    ${montant != null ? `<div class="total-action">${fcfa(montant)}</div><p class="discret" style="margin:0 0 8px;font-size:13px">${id === 'partis' ? 'de revenu mensuel potentiel' : 'à encaisser si tous renouvellent'}</p>` : ''}
    <div class="liste-actions" id="${id}"></div>
  </section>`;

function graphiqueCa(parJour) {
  // Regroupe par semaine ou par mois sur les longues périodes
  let pas = 'jour';
  if (parJour.length > 200) pas = 'mois';
  else if (parJour.length > 45) pas = 'semaine';
  $('#ca-pas').textContent = { jour: 'Encaissements par jour', semaine: 'Encaissements par semaine', mois: 'Encaissements par mois' }[pas];

  const groupes = new Map();
  for (const j of parJour) {
    const d = new Date(`${j.jour}T00:00:00`);
    let cle = j.jour;
    if (pas === 'semaine') {
      const lundi = new Date(d);
      lundi.setDate(d.getDate() - ((d.getDay() + 6) % 7));
      cle = isoJour(lundi);
    } else if (pas === 'mois') cle = j.jour.slice(0, 7);
    groupes.set(cle, (groupes.get(cle) || 0) + j.ca);
  }
  const points = [...groupes].map(([cle, ca]) => {
    if (pas === 'mois') {
      const d = new Date(`${cle}-01T00:00:00`);
      return { etiquette: d.toLocaleDateString('fr-FR', { month: 'short' }), detail: d.toLocaleDateString('fr-FR', { month: 'long', year: 'numeric' }), valeur: ca };
    }
    if (pas === 'semaine') return { etiquette: dateLongue(cle), detail: `Semaine du ${dateLongue(cle)}`, valeur: ca };
    const d = new Date(`${cle}T00:00:00`);
    return { etiquette: dateLongue(cle), detail: d.toLocaleDateString('fr-FR', { weekday: 'long', day: 'numeric', month: 'long' }), valeur: ca };
  });
  colonnes($('#g-ca'), points, { format: fcfa, formatAxe: compact, titreTable: ['Période', 'Encaissé'] });
}

function graphiqueActifs(parJour) {
  const pas = parJour.length > 120 ? 7 : 1;
  const points = parJour
    .filter((_, i) => i % pas === 0 || i === parJour.length - 1)
    .map((j) => ({ etiquette: dateLongue(j.jour), detail: dateCourte(j.jour), valeur: j.actifs }));
  courbe($('#g-actifs'), points, { format: nombre, titreTable: ['Jour', 'Membres actifs'] });
}

function tableCours(cours) {
  if (!cours.length) {
    $('#t-cours').innerHTML = '<p class="vide">Aucun cours sur la période</p>';
    return;
  }
  $('#t-cours').innerHTML = `<div class="tableau-conteneur"><table>
    <thead><tr><th>Cours</th><th>Séances</th><th>Remplissage</th><th class="droite">Présence</th></tr></thead>
    <tbody>${cours
      .map((c) => {
        const remp = Number(c.remplissage) || 0;
        const pres = c.presence == null ? null : Number(c.presence);
        return `<tr>
          <td><b>${e(c.titre)}</b></td>
          <td class="num">${c.seances}</td>
          <td><div style="display:flex;align-items:center;gap:10px"><div class="jauge ${remp < 0.4 ? 'alerte' : ''}" style="flex:1"><div style="width:${Math.min(100, remp * 100)}%"></div></div><span class="num" style="width:42px;text-align:right">${pct(remp)}</span></div></td>
          <td class="droite num">${pres == null ? '—' : pct(pres)}</td>
        </tr>`;
      })
      .join('')}</tbody></table></div>`;
}

function tableCoachs(coachs) {
  if (!coachs.length) {
    $('#t-coachs').innerHTML = '<p class="vide">Aucun cours sur la période</p>';
    return;
  }
  $('#t-coachs').innerHTML = `<div class="tableau-conteneur"><table>
    <thead><tr><th>Coach</th><th>Séances</th><th>Inscrits</th><th>Remplissage</th><th class="droite">Présence</th></tr></thead>
    <tbody>${coachs
      .map((c) => {
        const remp = c.places ? c.inscrits / c.places : 0;
        const pres = c.inscrits_passes ? c.presents / c.inscrits_passes : null;
        return `<tr>
          <td><div class="personne"><span class="avatar">${e(initiales(c.coach))}</span><b>${e(c.coach)}</b></div></td>
          <td class="num">${c.seances}</td>
          <td class="num">${nombre(c.inscrits)} <small class="discret">/ ${nombre(c.places)}</small></td>
          <td><div style="display:flex;align-items:center;gap:10px"><div class="jauge ${remp < 0.4 ? 'alerte' : ''}" style="flex:1"><div style="width:${Math.min(100, remp * 100)}%"></div></div><span class="num" style="width:42px;text-align:right">${pct(remp)}</span></div></td>
          <td class="droite num">${pres == null ? '—' : pct(pres)}</td>
        </tr>`;
      })
      .join('')}</tbody></table></div>`;
}

const ligneMembre = (m, droite) => `
  <div class="ligne">
    <span class="avatar">${e(initiales(m.nom))}</span>
    <div class="infos"><b>${e(m.nom || 'Sans nom')}</b><small>${droite}</small></div>
    ${m.telephone ? `<a class="btn petit wa" target="_blank" rel="noopener" href="${m.lien}">WhatsApp</a>` : ''}
  </div>`;

function listeRelancer(liste) {
  $('#a-relancer').innerHTML = liste.length
    ? liste
        .slice(0, 8)
        .map((m) => {
          m.lien = lienWhatsApp(m.telephone, `Bonjour ${m.nom.split(' ')[0]}, votre abonnement ${m.formule} se termine le ${dateCourte(m.fin)}. Renouvelez-le à l’accueil ou par Wave / Orange Money pour garder votre accès 💪`);
          const j = joursEntre(aujourdhui(), m.fin);
          return ligneMembre(m, `${m.formule} · ${j === 0 ? 'expire aujourd’hui' : `dans ${j} j`} · ${compact(m.prix)}`);
        })
        .join('') + (liste.length > 8 ? `<p class="discret" style="margin:8px 0 0">+ ${liste.length - 8} autres dans Membres</p>` : '')
    : '<p class="vide">Personne à relancer cette semaine</p>';
}

function listeRisque(liste) {
  $('#a-risque').innerHTML = liste.length
    ? liste
        .slice(0, 8)
        .map((m) => {
          m.lien = lienWhatsApp(m.telephone, `Bonjour ${m.nom.split(' ')[0]}, on ne vous a pas vu depuis quelques jours à Teranga Fitness ! Un cours collectif vous tente cette semaine ? 💪`);
          const absent = m.dernier ? `pas venu depuis ${joursEntre(m.dernier.slice(0, 10), aujourdhui())} j` : 'jamais venu';
          return ligneMembre(m, `${absent} · actif jusqu’au ${dateCourte(m.fin)}`);
        })
        .join('')
    : '<p class="vide">Tous les membres actifs viennent régulièrement</p>';
}

function listePartis(liste) {
  $('#partis').innerHTML = liste.length
    ? liste
        .slice(0, 8)
        .map((m) => {
          m.lien = lienWhatsApp(m.telephone, `Bonjour ${m.nom.split(' ')[0]}, vous nous manquez à Teranga Fitness ! Revenez cette semaine : votre place vous attend 💪`);
          return ligneMembre(m, `${m.formule} · fini le ${dateCourte(m.fin)}${m.venu_depuis ? ' · <b style="color:var(--alerte);display:inline">refusé à l’entrée</b>' : ''}`);
        })
        .join('')
    : '<p class="vide">Aucun départ récent</p>';
}

function listeFideles(liste) {
  $('#fideles').innerHTML = liste.length
    ? `<div class="grille" style="grid-template-columns:repeat(auto-fit,minmax(180px,1fr))">${liste
        .map(
          (m, i) => `<div class="personne"><span class="avatar" style="${i === 0 ? 'background:var(--lime);color:var(--sur-lime)' : ''}">${i + 1}</span>
          <div><b>${e(m.nom)}</b><small>${m.visites} passages · ${e(m.numero)}</small></div></div>`,
        )
        .join('')}</div>`
    : '<p class="vide">Aucun passage sur la période</p>';
}

function constats(r, { tauxRenouv, remplissage, presence, aSecuriser, potentielPartis }) {
  const k = r.kpis;
  const liste = [];
  const ajoute = (niveau, icone, html) => liste.push({ niveau, icone, html });

  if (k.ca_prec) {
    const v = (k.ca - k.ca_prec) / k.ca_prec;
    ajoute(v >= 0 ? 'ok' : 'danger', v >= 0 ? '↗' : '↘',
      `<b>Chiffre d’affaires ${v >= 0 ? 'en hausse' : 'en baisse'} de ${Math.abs(Math.round(v * 100))} %</b> <span>par rapport à la période précédente (${compact(k.ca)} contre ${compact(k.ca_prec)} FCFA).</span>`);
  }
  if (r.a_relancer.length) {
    ajoute('alerte', '!', `<b>${fcfa(aSecuriser)} à sécuriser</b> <span>: ${r.a_relancer.length} abonnement${r.a_relancer.length > 1 ? 's expirent' : ' expire'} dans les 7 jours. Une relance WhatsApp aujourd’hui évite des départs.</span>`);
  }
  if (tauxRenouv != null && k.echus >= 5) {
    ajoute(tauxRenouv >= 0.7 ? 'ok' : 'alerte', '↻',
      `<b>${pct(tauxRenouv)} de renouvellement</b> <span>${tauxRenouv >= 0.7 ? ': la fidélisation fonctionne.' : ': moins de 7 membres sur 10 rempilent, la relance avant échéance est prioritaire.'}</span>`);
  }
  if (r.affluence.length) {
    const pic = r.affluence.reduce((a, b) => (b.n > a.n ? b : a));
    const semaines = Math.max(1, Math.round(r.periode.jours / 7));
    ajoute('ok', '⏱', `<b>Heure de pointe : ${JOURS[pic.jour - 1]} ${pic.heure}h–${pic.heure + 1}h</b> <span>(${Math.round(pic.n / semaines)} entrées en moyenne). Prévoyez du staff au plateau sur ce créneau.</span>`);
  }
  const plein = r.cours.find((c) => Number(c.remplissage) >= 0.75);
  if (plein) ajoute('ok', '★', `<b>${e(plein.titre)} rempli à ${pct(Number(plein.remplissage))}</b> <span>: une séance supplémentaire serait probablement remplie.</span>`);
  const vide = [...r.cours].reverse().find((c) => Number(c.remplissage) < 0.4);
  if (vide) ajoute('alerte', '↓', `<b>${e(vide.titre)} n’est rempli qu’à ${pct(Number(vide.remplissage))}</b> <span>: changer d’horaire ou le promouvoir auprès des membres.</span>`);
  if (presence != null && presence < 0.8) ajoute('alerte', '✕', `<b>${pct(1 - presence)} d’inscrits ne viennent pas</b> <span>aux cours : des places bloquées pour rien. Un rappel la veille aide.</span>`);
  if (r.partis.length) ajoute('danger', '←', `<b>${r.partis.length} membres partis ces 60 jours</b><span>, soit ${compact(potentielPartis)} FCFA/mois de potentiel. ${r.partis.filter((p) => p.venu_depuis).length} sont même revenus à l’accueil après expiration.</span>`);
  const wave = r.par_moyen.find((m) => m.moyen === 'wave');
  if (wave && k.ca) ajoute('ok', '◎', `<b>Wave représente ${Math.round((wave.ca / k.ca) * 100)} % des encaissements</b> <span>: le paiement mobile est bien adopté.</span>`);

  const ordre = { danger: 0, alerte: 1, ok: 2 };
  $('#constats').innerHTML = liste
    .sort((a, b) => ordre[a.niveau] - ordre[b.niveau])
    .slice(0, 6)
    .map((c) => `<li><span class="ic ${c.niveau === 'ok' ? '' : c.niveau}" aria-hidden="true">${c.icone}</span><div>${c.html}</div></li>`)
    .join('') || '<li><span>Pas encore assez de données sur la période.</span></li>';
}
