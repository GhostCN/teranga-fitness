// Réglages des notifications push (admins) : types actifs, jours et heures d'envoi, statistiques
import { $, $$, e, messageErreur, nombre, sb, toast } from './outils.js';

const heures = (sel) =>
  Array.from({ length: 24 }, (_, h) => `<option value="${h}" ${h === sel ? 'selected' : ''}>${String(h).padStart(2, '0')} h 00</option>`).join('');
const DELAIS = [[15, '15 min'], [30, '30 min'], [60, '1 h'], [90, '1 h 30'], [120, '2 h'], [180, '3 h'], [1440, 'la veille (24 h)']];
const JOURS = [[7, 'J-7'], [5, 'J-5'], [3, 'J-3'], [2, 'J-2'], [1, 'J-1 (veille)'], [0, 'Jour J']];

function ligne(id, actif, titre, detail, reglage = '') {
  return `<div class="notif-ligne">
    <label class="interrupteur"><input type="checkbox" id="${id}" ${actif ? 'checked' : ''}><span aria-hidden="true"></span></label>
    <div class="notif-texte"><label for="${id}"><b>${titre}</b></label><small>${detail}</small>${reglage ? `<div class="notif-reglage">${reglage}</div>` : ''}</div>
  </div>`;
}

export async function pageNotifications(racine) {
  racine.innerHTML = `
    <div class="entete"><div><h1>Notifications</h1><p>Messages envoyés automatiquement sur les téléphones des membres et de l’équipe</p></div></div>
    <div class="tuiles" id="stats" style="margin-bottom:16px"><div class="squelette"></div></div>
    <section class="carte" id="form"><div class="squelette"></div></section>`;

  const [{ data: r, error }, { data: s }] = await Promise.all([
    sb.from('reglages_notifications').select('*').eq('id', 1).single(),
    sb.rpc('statistiques_notifications'),
  ]);
  if (error) return ($('#form').innerHTML = `<p class="erreur">${e(messageErreur(error))}</p>`);

  const tuile = (titre, valeur, aide) => `<div class="tuile"><span class="etiquette">${titre}</span><div class="valeur">${valeur}</div><div class="aide">${aide}</div></div>`;
  $('#stats').innerHTML = s
    ? [
        tuile('Téléphones inscrits', nombre(s.telephones), `${nombre(s.utilisateurs)} utilisateur${s.utilisateurs > 1 ? 's' : ''}`),
        tuile('Envoyées (7 jours)', nombre(s.envoyees_7j), 'notifications reçues'),
        tuile('En attente', nombre(s.en_attente), 'envoi dans la minute'),
        tuile('Échecs (7 jours)', nombre(s.echecs_7j), s.echecs_7j ? 'à vérifier' : 'aucun problème'),
      ].join('')
    : '';

  $('#form').innerHTML = `
    <h3>Membres</h3>
    ${ligne('abonnement_active', r.abonnement_active, 'Formule activée', 'Dès qu’un abonnement est encaissé')}
    ${ligne('echeance_active', r.echeance_active, 'Fin d’abonnement proche', 'Rappel pour renouveler, sans renouvellement déjà payé',
      `<div class="jours">${JOURS.map(([j, nom]) => `<label class="puce"><input type="checkbox" name="jour" value="${j}" ${r.echeance_jours.includes(j) ? 'checked' : ''}> ${nom}</label>`).join('')}</div>
       <label class="libelle" for="echeance_heure" style="margin-top:10px">Heure d’envoi</label>
       <select class="champ" id="echeance_heure" style="width:auto">${heures(r.echeance_heure)}</select>`)}
    ${ligne('rappel_cours_active', r.rappel_cours_active, 'Rappel avant un cours réservé', 'Pour limiter les absences',
      `<label class="libelle" for="rappel_cours_minutes">Envoyé</label>
       <select class="champ" id="rappel_cours_minutes" style="width:auto">${DELAIS.map(([m, nom]) => `<option value="${m}" ${m === r.rappel_cours_minutes ? 'selected' : ''}>${nom} avant</option>`).join('')}</select>`)}
    ${ligne('cours_modifie_active', r.cours_modifie_active, 'Cours annulé ou déplacé', 'Prévient chaque inscrit')}
    <h3 style="margin-top:24px">Équipe</h3>
    ${ligne('coach_resume_active', r.coach_resume_active, 'Coachs : cours du lendemain', 'Liste des cours et nombre d’inscrits',
      `<label class="libelle" for="coach_resume_heure">Heure d’envoi</label>
       <select class="champ" id="coach_resume_heure" style="width:auto">${heures(r.coach_resume_heure)}</select>`)}
    ${ligne('demande_formule_active', r.demande_formule_active, 'Accueil : demandes de formule', 'Quand un membre choisit une formule dans l’application')}
    <p class="discret" style="font-size:13px;margin:20px 0 0">Ces réglages valent pour toute la salle. Chacun peut en plus couper un type de notification dans son profil, depuis l’application.</p>
    <div style="margin-top:16px"><button class="btn lime" id="enregistrer">Enregistrer</button></div>`;

  // Les réglages d'un type désactivé sont grisés
  const griser = () => $$('.notif-ligne', racine).forEach((l) => l.classList.toggle('inactif', !$('input[type=checkbox]', l).checked));
  $$('.interrupteur input', racine).forEach((i) => i.addEventListener('change', griser));
  griser();

  $('#enregistrer').addEventListener('click', async () => {
    const jours = $$('input[name=jour]:checked', racine).map((i) => Number(i.value));
    if ($('#echeance_active').checked && !jours.length) return toast('Choisissez au moins un jour pour la fin d’abonnement', true);
    const coche = (id) => $(`#${id}`).checked;
    const { error: err } = await sb.from('reglages_notifications').update({
      abonnement_active: coche('abonnement_active'),
      echeance_active: coche('echeance_active'),
      echeance_jours: jours.length ? jours.sort((a, b) => b - a) : r.echeance_jours,
      echeance_heure: Number($('#echeance_heure').value),
      rappel_cours_active: coche('rappel_cours_active'),
      rappel_cours_minutes: Number($('#rappel_cours_minutes').value),
      cours_modifie_active: coche('cours_modifie_active'),
      coach_resume_active: coche('coach_resume_active'),
      coach_resume_heure: Number($('#coach_resume_heure').value),
      demande_formule_active: coche('demande_formule_active'),
      updated_at: new Date().toISOString(),
    }).eq('id', 1);
    toast(err ? messageErreur(err) : 'Réglages des notifications enregistrés', !!err);
  });
}
