// Back-office : connexion (admins uniquement) et navigation entre les pages
import { pageEquipe, pageFormules, pageMembres, pagePaiements, pageReglages } from './gestion.js';
import { pageNotifications } from './notifications.js';
import { $, $$, e, messageErreur, saisieTelephone, sb, toast } from './outils.js';
import { pagePlanning } from './planning.js';
import { pageTableau } from './tableau.js';

const pages = {
  tableau: pageTableau,
  paiements: pagePaiements,
  planning: pagePlanning,
  membres: pageMembres,
  formules: pageFormules,
  equipe: pageEquipe,
  notifications: pageNotifications,
  reglages: pageReglages,
};

let profil = null;

async function demarrer() {
  if (!window.TERANGA_CONFIG?.url) {
    document.body.innerHTML = '<p style="padding:24px">Configurez <code>assets/config1.js</code> (voir config.example.js).</p>';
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

// Mot de passe oublié : code à 6 chiffres envoyé par e-mail (fonction « mot-de-passe-oublie »)
async function appelOubli(corps) {
  const { data, error } = await sb.functions.invoke('mot-de-passe-oublie', { body: corps });
  if (error) {
    const c = await error.context?.json?.().catch(() => null);
    throw new Error(c?.error || 'Service indisponible');
  }
  return data;
}

$('#oubli').addEventListener('click', () => {
  const d = document.createElement('dialog');
  d.innerHTML = `<form method="dialog" id="f-oubli">
    <h2>Mot de passe oublié</h2>
    <p class="discret" id="oubli-texte">Un code à 6 chiffres sera envoyé à l’adresse e-mail du compte.</p>
    <label class="libelle">E-mail ou numéro de téléphone</label>
    <input class="champ" name="identifiant" required value="${e($('#email').value)}">
    <div id="etape2" class="cache" style="margin-top:14px">
      <label class="libelle">Code reçu par e-mail</label>
      <input class="champ" name="code" inputmode="numeric" maxlength="6" placeholder="123456" style="letter-spacing:6px;font-weight:700">
      <div style="height:12px"></div>
      <label class="libelle">Nouveau mot de passe (6 caractères minimum)</label>
      <input class="champ" name="mdp" type="password" minlength="6" autocomplete="new-password">
    </div>
    <p class="erreur" id="oubli-erreur"></p>
    <div class="actions-dialog"><button class="btn" value="fermer" formnovalidate>Fermer</button><button class="btn lime" id="oubli-ok">Recevoir un code</button></div>
  </form>`;
  document.body.append(d);
  const f = $('#f-oubli', d);
  saisieTelephone(f.identifiant, { identifiant: true });
  let etape = 1;
  $('#oubli-ok', d).addEventListener('click', async (ev) => {
    ev.preventDefault();
    if (!f.reportValidity()) return;
    $('#oubli-erreur', d).textContent = '';
    try {
      if (etape === 1) {
        const r = await appelOubli({ action: 'envoyer', identifiant: f.identifiant.value.trim() });
        etape = 2;
        f.identifiant.readOnly = true;
        $('#etape2', d).classList.remove('cache');
        f.code.required = f.mdp.required = true;
        $('#oubli-texte', d).textContent = r.message;
        $('#oubli-ok', d).textContent = 'Changer le mot de passe';
      } else {
        const s = await appelOubli({ action: 'verifier', identifiant: f.identifiant.value.trim(), code: f.code.value.trim(), mot_de_passe: f.mdp.value });
        const { data, error } = await sb.auth.setSession({ access_token: s.access_token, refresh_token: s.refresh_token });
        if (error) throw error;
        d.close();
        toast('Mot de passe modifié');
        afficherSelonSession(data.session);
      }
    } catch (err) {
      $('#oubli-erreur', d).textContent = err.message;
    }
  });
  d.addEventListener('close', () => d.remove());
  d.showModal();
});

saisieTelephone($('#email'), { identifiant: true });
window.addEventListener('hashchange', router);
demarrer();
