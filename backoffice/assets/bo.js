// Back-office : connexion (admins uniquement) et navigation entre les pages
import { pageEquipe, pageFormules, pageMembres, pagePaiements, pageReglages } from './gestion.js';
import { $, $$, e, messageErreur, saisieTelephone, sb } from './outils.js';
import { pagePlanning } from './planning.js';
import { pageTableau } from './tableau.js';

const pages = {
  tableau: pageTableau,
  paiements: pagePaiements,
  planning: pagePlanning,
  membres: pageMembres,
  formules: pageFormules,
  equipe: pageEquipe,
  reglages: pageReglages,
};

let profil = null;

async function demarrer() {
  if (!window.TERANGA_CONFIG?.url) {
    document.body.innerHTML = '<p style="padding:24px">Configurez <code>assets/config.js</code> (voir config.example.js).</p>';
    return;
  }
  const { data } = await sb.auth.getSession();
  await afficherSelonSession(data.session);
  sb.auth.onAuthStateChange((_ev, session) => {
    if (!session) afficherSelonSession(null);
  });
}

async function afficherSelonSession(session) {
  profil = null;
  if (session) {
    const { data } = await sb.from('profiles').select('id, nom, role').eq('id', session.user.id).single();
    if (data?.role === 'admin') profil = data;
    else {
      await sb.auth.signOut();
      $('#erreur-connexion').textContent = 'Ce compte n’a pas accès au back-office (rôle admin requis).';
    }
  }
  $('#ecran-connexion').classList.toggle('cache', !!profil);
  $('#ecran-app').classList.toggle('cache', !profil);
  if (profil) {
    $('#utilisateur').textContent = profil.nom;
    router();
  }
}

function router() {
  if (!profil) return;
  const id = location.hash.replace('#/', '') || 'tableau';
  const page = pages[id] ? id : 'tableau';
  $$('.nav a[data-page]').forEach((a) => a.classList.toggle('actif', a.dataset.page === page));
  window.scrollTo(0, 0);
  pages[page]($('#page'), profil.id).catch((err) => {
    $('#page').innerHTML = `<div class="carte"><p class="erreur">${e(messageErreur(err))}</p></div>`;
  });
}

$('#form-connexion').addEventListener('submit', async (ev) => {
  ev.preventDefault();
  $('#erreur-connexion').textContent = '';
  const identifiant = $('#email').value.trim();
  const motDePasse = $('#mdp').value;
  // Par téléphone : la fonction serveur « connexion » retrouve le compte et renvoie la session
  const { data, error } = identifiant.includes('@')
    ? await sb.auth.signInWithPassword({ email: identifiant, password: motDePasse })
    : await connexionTelephone(identifiant, motDePasse);
  if (error) {
    $('#erreur-connexion').textContent = error.message === 'Invalid login credentials' ? 'Identifiant ou mot de passe incorrect' : error.message;
    return;
  }
  afficherSelonSession(data.session);
});

async function connexionTelephone(identifiant, motDePasse) {
  const { data, error } = await sb.functions.invoke('connexion', { body: { identifiant, mot_de_passe: motDePasse } });
  if (error) {
    const corps = await error.context?.json?.().catch(() => null);
    return { error: { message: corps?.error || 'Connexion impossible' } };
  }
  return sb.auth.setSession({ access_token: data.access_token, refresh_token: data.refresh_token });
}

$('#deconnexion').addEventListener('click', async (ev) => {
  ev.preventDefault();
  await sb.auth.signOut();
});

saisieTelephone($('#email'), { identifiant: true });
window.addEventListener('hashchange', router);
demarrer();
