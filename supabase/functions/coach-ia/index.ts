// POST /functions/v1/coach-ia  (membre connecté : en-tête Authorization)
//
// Coach IA : génère un programme d'entraînement personnalisé avec Claude (Anthropic),
// puis répond aux questions du membre et ajuste le programme dans une conversation.
//
//   { "action": "generer", "questionnaire": { objectif, niveau, jours_par_semaine, ... } }
//       → { "programme": <ligne programmes_ia> }
//   { "action": "discuter", "message": "..." }
//       → { "reponse": "...", "programme_modifie": true|false }
//
// Accès : abonnement en cours (fonction SQL etat_coach_ia), limites réglables dans settings.
// Secrets : ANTHROPIC_API_KEY (obligatoire), ANTHROPIC_MODEL (facultatif).
import { admin, corsHeaders, json } from "../_shared/compte.ts";

const CLE_API = Deno.env.get("ANTHROPIC_API_KEY");
const MODELE = Deno.env.get("ANTHROPIC_MODEL") ?? "claude-sonnet-5-5";
const HISTORIQUE_MAX = 20; // messages renvoyés à Claude pour garder le contexte

// ---------------------------------------------------------------------
// Questionnaire : valeurs acceptées
// ---------------------------------------------------------------------

const OBJECTIFS: Record<string, string> = {
  perte_poids: "Perte de poids",
  prise_muscle: "Prise de muscle",
  force: "Gagner en force",
  endurance: "Endurance et cardio",
  remise_forme: "Remise en forme",
  mobilite: "Souplesse et mobilité",
};
const NIVEAUX: Record<string, string> = {
  debutant: "Débutant (peu ou pas de sport régulier)",
  intermediaire: "Intermédiaire (s'entraîne régulièrement depuis quelques mois)",
  avance: "Avancé (s'entraîne depuis plus d'un an)",
};
const JOURS = ["Lundi", "Mardi", "Mercredi", "Jeudi", "Vendredi", "Samedi", "Dimanche"];
const DUREES = [30, 45, 60, 75, 90];

type Questionnaire = {
  objectif: string;
  niveau: string;
  jours_par_semaine: number;
  duree_seance_min: number;
  jours_preferes: string[];
  age: number | null;
  sexe: "homme" | "femme" | null;
  contraintes: string;
  preferences: string;
};

function texte(v: unknown, max: number): string {
  return typeof v === "string" ? v.trim().slice(0, max) : "";
}

function lireQuestionnaire(q: Record<string, unknown> | null): Questionnaire | string {
  if (!q) return "Questionnaire manquant";
  const objectif = texte(q.objectif, 30);
  const niveau = texte(q.niveau, 30);
  const jours = Number(q.jours_par_semaine);
  const duree = Number(q.duree_seance_min);
  if (!OBJECTIFS[objectif]) return "Objectif inconnu";
  if (!NIVEAUX[niveau]) return "Niveau inconnu";
  if (!Number.isInteger(jours) || jours < 2 || jours > 6) return "Choisissez entre 2 et 6 séances par semaine";
  if (!DUREES.includes(duree)) return "Durée de séance inconnue";
  const age = q.age == null || q.age === "" ? null : Number(q.age);
  if (age != null && (!Number.isInteger(age) || age < 15 || age > 90)) return "Âge invalide";
  const preferes = Array.isArray(q.jours_preferes) ? q.jours_preferes.filter((j) => JOURS.includes(j as string)) : [];
  return {
    objectif,
    niveau,
    jours_par_semaine: jours,
    duree_seance_min: duree,
    jours_preferes: [...new Set(preferes as string[])],
    age,
    sexe: q.sexe === "homme" || q.sexe === "femme" ? q.sexe : null,
    contraintes: texte(q.contraintes, 400),
    preferences: texte(q.preferences, 400),
  };
}

function decrireQuestionnaire(q: Questionnaire): string {
  return [
    `Objectif principal : ${OBJECTIFS[q.objectif]}`,
    `Niveau : ${NIVEAUX[q.niveau]}`,
    `Séances par semaine : ${q.jours_par_semaine}`,
    `Durée d'une séance : ${q.duree_seance_min} minutes`,
    q.jours_preferes.length ? `Jours souhaités : ${q.jours_preferes.join(", ")}` : null,
    q.age ? `Âge : ${q.age} ans` : null,
    q.sexe ? `Sexe : ${q.sexe}` : null,
    `Blessures, douleurs ou contraintes : ${q.contraintes || "aucune signalée"}`,
    q.preferences ? `Préférences : ${q.preferences}` : null,
  ].filter(Boolean).join("\n");
}

// ---------------------------------------------------------------------
// Format du programme (sortie structurée imposée à Claude via un outil)
// ---------------------------------------------------------------------

const SCHEMA_PROGRAMME = {
  type: "object",
  properties: {
    titre: { type: "string", description: "Nom court et motivant du programme" },
    resume: { type: "string", description: "2 à 3 phrases : logique du programme et ce que le membre va gagner" },
    duree_semaines: { type: "integer", minimum: 2, maximum: 12 },
    seances: {
      type: "array",
      minItems: 1,
      maxItems: 7,
      items: {
        type: "object",
        properties: {
          jour: { type: "string", enum: JOURS },
          titre: { type: "string", description: "Ex. « Haut du corps », « Cardio et gainage »" },
          duree_min: { type: "integer" },
          echauffement: { type: "string" },
          exercices: {
            type: "array",
            minItems: 1,
            items: {
              type: "object",
              properties: {
                nom: { type: "string" },
                series: { type: "integer", minimum: 1, maximum: 10 },
                repetitions: { type: "string", description: "Ex. « 10-12 », « 45 s », « 1 km »" },
                repos_sec: { type: "integer", minimum: 0, maximum: 300 },
                conseil: { type: "string", description: "Consigne technique courte, facultative" },
              },
              required: ["nom", "series", "repetitions", "repos_sec"],
            },
          },
          retour_au_calme: { type: "string" },
        },
        required: ["jour", "titre", "duree_min", "echauffement", "exercices", "retour_au_calme"],
      },
    },
    progression: { type: "string", description: "Comment augmenter la difficulté semaine après semaine" },
    conseils: { type: "array", items: { type: "string" }, maxItems: 6 },
  },
  required: ["titre", "resume", "duree_semaines", "seances", "progression", "conseils"],
};

const OUTIL_ENREGISTRER = {
  name: "enregistrer_programme",
  description: "Enregistre le programme d'entraînement du membre.",
  input_schema: SCHEMA_PROGRAMME,
};

const OUTIL_MODIFIER = {
  name: "modifier_programme",
  description:
    "Remplace le programme du membre par une version ajustée. À utiliser seulement quand le membre demande " +
    "un changement concret (exercice, jour, durée, difficulté…). Fournir le programme complet mis à jour.",
  input_schema: SCHEMA_PROGRAMME,
};

// ---------------------------------------------------------------------
// Consignes données à Claude
// ---------------------------------------------------------------------

async function consignes(): Promise<string> {
  const [{ data: s }, { data: coachs }] = await Promise.all([
    admin.from("settings").select("nom_salle, adresse").eq("id", 1).maybeSingle(),
    admin.from("coachs_publics").select("nom, specialite"),
  ]);
  const listeCoachs = (coachs ?? [])
    .map((c: { nom: string; specialite: string | null }) => `- ${c.nom}${c.specialite ? ` (${c.specialite})` : ""}`)
    .join("\n");
  const aujourdhui = new Date().toLocaleDateString("fr-FR", {
    weekday: "long", day: "numeric", month: "long", year: "numeric", timeZone: "Africa/Dakar",
  });

  return `Tu es le coach IA de la salle de sport ${s?.nom_salle ?? "Teranga Fitness"}${s?.adresse ? ` (${s.adresse})` : ""}, à Dakar.
Tu crées et ajustes des programmes d'entraînement pour les membres de la salle. Nous sommes le ${aujourdhui}.

La salle dispose d'un plateau de musculation complet (machines guidées, haltères, barres, poulies), d'une zone cardio (tapis, vélos, rameurs), d'une zone fonctionnelle et d'un espace de boxe.
Elle propose des cours collectifs dans quatre catégories : Cardio, Musculation, Combat et Mobilité. Tu peux suggérer d'en intégrer un à la semaine quand c'est pertinent.
${listeCoachs ? `Coachs de la salle :\n${listeCoachs}\n` : ""}
Règles :
- Réponds toujours en français, avec un ton chaleureux, simple et motivant. Tutoie le membre.
- Adapte strictement le volume et la difficulté au niveau, à l'objectif, au nombre de séances et à la durée demandés. Un débutant commence par des mouvements simples, surtout sur machines guidées.
- Chaque séance tient dans la durée demandée, échauffement et retour au calme compris.
- Utilise des noms d'exercices courants en français.
- Tu n'es pas médecin. Si le membre signale une blessure, une douleur, une grossesse, une maladie ou un traitement, évite les mouvements qui sollicitent la zone concernée, reste prudent et recommande-lui d'en parler à un médecin et à un coach de la salle avant de commencer. En cas de douleur aiguë, de malaise ou d'essoufflement anormal, dis-lui d'arrêter et de consulter.
- Pas de conseils de régime extrême, de jeûne prolongé, de compléments ou de produits dopants. Pour l'alimentation, reste général (hydratation, repas équilibrés) et oriente vers un professionnel de santé si besoin.
- Si le membre a moins de 18 ans, propose un travail modéré centré sur la technique, sans charges maximales.
- Hors sport, entraînement et récupération, réponds brièvement que tu es là pour l'entraînement.
- Dans la conversation, fais des réponses courtes (quelques phrases, une petite liste si utile), sans titres markdown.`;
}

// ---------------------------------------------------------------------
// Appel à l'API Anthropic
// ---------------------------------------------------------------------

type Bloc = { type: "text"; text: string } | { type: "tool_use"; name: string; input: Record<string, unknown> };

async function appelerClaude(corps: Record<string, unknown>): Promise<Bloc[]> {
  let r: Response;
  try {
    r = await fetch("https://api.anthropic.com/v1/messages", {
      method: "POST",
      headers: {
        "x-api-key": CLE_API!,
        "anthropic-version": "2023-06-01",
        "content-type": "application/json",
      },
      body: JSON.stringify({ model: MODELE, ...corps }),
      signal: AbortSignal.timeout(120_000),
    });
  } catch (_) {
    throw new ErreurCoach("Le coach IA met trop de temps à répondre, réessayez dans un instant", 504);
  }
  if (!r.ok) {
    console.error("Anthropic", r.status, await r.text().catch(() => ""));
    if (r.status === 429 || r.status === 529) {
      throw new ErreurCoach("Le coach IA est très sollicité, réessayez dans un instant", 503);
    }
    throw new ErreurCoach("Le coach IA est indisponible pour le moment", 502);
  }
  const data = await r.json();
  return data.content as Bloc[];
}

class ErreurCoach extends Error {
  constructor(message: string, public status = 400) {
    super(message);
  }
}

/** Vérifie et nettoie le programme renvoyé par Claude */
function validerProgramme(p: Record<string, unknown> | undefined): Record<string, unknown> {
  const seances = Array.isArray(p?.seances) ? p!.seances : [];
  if (!p || typeof p.titre !== "string" || seances.length === 0) {
    throw new ErreurCoach("Le programme reçu est incomplet, réessayez", 502);
  }
  return p;
}

// ---------------------------------------------------------------------
// Actions
// ---------------------------------------------------------------------

async function generer(membreId: string, etat: Record<string, unknown>, brut: Record<string, unknown> | null) {
  if ((etat.programmes_restants as number) <= 0) {
    const prochain = etat.prochain_programme
      ? new Date(etat.prochain_programme as string).toLocaleDateString("fr-FR", {
        weekday: "long", day: "numeric", month: "long", timeZone: "Africa/Dakar",
      })
      : null;
    throw new ErreurCoach(
      `Limite atteinte : ${etat.limite_programmes} programme${(etat.limite_programmes as number) > 1 ? "s" : ""} par semaine.` +
        (prochain ? ` Prochain possible ${prochain}.` : "") +
        " En attendant, demandez des ajustements au coach IA.",
      429,
    );
  }
  const q = lireQuestionnaire(brut);
  if (typeof q === "string") throw new ErreurCoach(q);

  const contenu = await appelerClaude({
    max_tokens: 8000,
    system: await consignes(),
    tools: [OUTIL_ENREGISTRER],
    tool_choice: { type: "tool", name: OUTIL_ENREGISTRER.name },
    messages: [{
      role: "user",
      content: `Crée mon programme d'entraînement à partir de mes réponses :\n\n${decrireQuestionnaire(q)}`,
    }],
  });
  const outil = contenu.find((b) => b.type === "tool_use") as Extract<Bloc, { type: "tool_use" }> | undefined;
  const programme = validerProgramme(outil?.input);

  // L'ancien programme (et sa conversation) reste en historique, désactivé
  await admin.from("programmes_ia").update({ actif: false }).eq("membre_id", membreId).eq("actif", true);
  const { data, error } = await admin
    .from("programmes_ia")
    .insert({ membre_id: membreId, questionnaire: q, programme, modele: MODELE })
    .select()
    .single();
  if (error) throw new ErreurCoach("Enregistrement impossible, réessayez", 500);
  return { programme: data };
}

async function discuter(membreId: string, etat: Record<string, unknown>, brut: unknown) {
  const message = texte(brut, 1000);
  if (!message) throw new ErreurCoach("Message vide");
  if ((etat.messages_restants as number) <= 0) {
    throw new ErreurCoach(
      `Vous avez utilisé vos ${etat.limite_messages} messages du jour. Le coach IA sera de nouveau disponible demain.`,
      429,
    );
  }

  const { data: prog } = await admin
    .from("programmes_ia")
    .select("id, questionnaire, programme")
    .eq("membre_id", membreId)
    .eq("actif", true)
    .maybeSingle();
  if (!prog) throw new ErreurCoach("Créez d'abord votre programme avec le questionnaire");

  const { data: historique } = await admin
    .from("messages_coach_ia")
    .select("role, contenu")
    .eq("programme_id", prog.id)
    .order("created_at", { ascending: false })
    .limit(HISTORIQUE_MAX);
  const messages = (historique ?? []).reverse().map((m) => ({ role: m.role, content: m.contenu }));
  // L'API attend une conversation qui commence par le membre
  while (messages.length && messages[0].role !== "user") messages.shift();
  messages.push({ role: "user", content: message });

  const system = `${await consignes()}

Profil du membre (questionnaire) :
${decrireQuestionnaire(prog.questionnaire as Questionnaire)}

Programme actuel du membre (JSON) :
${JSON.stringify(prog.programme)}

Réponds à ses questions sur ce programme, l'exécution des exercices, la récupération et la motivation.
S'il demande un changement concret, utilise l'outil modifier_programme avec le programme complet mis à jour, et explique en une ou deux phrases ce que tu as changé.`;

  const contenu = await appelerClaude({ max_tokens: 8000, system, tools: [OUTIL_MODIFIER], messages });

  let modifie = false;
  const outil = contenu.find((b) => b.type === "tool_use") as Extract<Bloc, { type: "tool_use" }> | undefined;
  if (outil) {
    const programme = validerProgramme(outil.input);
    const { error } = await admin
      .from("programmes_ia")
      .update({ programme, updated_at: new Date().toISOString() })
      .eq("id", prog.id);
    if (error) throw new ErreurCoach("Mise à jour du programme impossible, réessayez", 500);
    modifie = true;
  }
  const reponse = contenu
    .filter((b) => b.type === "text")
    .map((b) => (b as { text: string }).text)
    .join("\n")
    .trim() || (modifie ? "C'est fait, ton programme est mis à jour." : "Je n'ai pas bien compris, peux-tu reformuler ?");

  // Les deux messages sont enregistrés ensemble, une fois la réponse obtenue
  await admin.from("messages_coach_ia").insert([
    { membre_id: membreId, programme_id: prog.id, role: "user", contenu: message },
    { membre_id: membreId, programme_id: prog.id, role: "assistant", contenu: reponse.slice(0, 8000) },
  ]);
  return { reponse, programme_modifie: modifie };
}

// ---------------------------------------------------------------------

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Méthode non autorisée" }, 405);
  if (!CLE_API) return json({ error: "Le coach IA n'est pas encore configuré" }, 503);

  // Le jeton est vérifié ici (verify_jwt désactivé : compatible avec les clés de signature récentes)
  const jeton = (req.headers.get("authorization") ?? "").replace(/^Bearer\s+/i, "");
  const { data, error } = await admin.auth.getUser(jeton);
  const user = data?.user;
  if (error || !user) return json({ error: "Session expirée, reconnectez-vous" }, 401);

  const corps = await req.json().catch(() => ({}));
  try {
    const { data: etat, error: errEtat } = await admin.rpc("etat_coach_ia", { p_membre: user.id });
    if (errEtat || !etat) throw new ErreurCoach("Service indisponible", 500);
    if (!etat.autorise) throw new ErreurCoach(etat.motif ?? "Accès refusé", 403);

    switch (corps.action) {
      case "generer":
        return json(await generer(user.id, etat, corps.questionnaire ?? null));
      case "discuter":
        return json(await discuter(user.id, etat, corps.message));
      default:
        return json({ error: "Action inconnue" }, 400);
    }
  } catch (e) {
    if (e instanceof ErreurCoach) return json({ error: e.message }, e.status);
    console.error(e);
    return json({ error: "Une erreur est survenue" }, 500);
  }
});
