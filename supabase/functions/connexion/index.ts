// POST /functions/v1/connexion  { identifiant, mot_de_passe }  (public, sans JWT)
// Connexion par e-mail OU par numéro de téléphone. Le numéro est converti en e-mail
// côté serveur : l'adresse n'est jamais renvoyée au client, et la réponse est la même
// que le numéro existe ou non (pas de moyen de savoir qui est inscrit).
import { auth, corsHeaders, emailDuCompte, json, normaliserTelephone } from "../_shared/compte.ts";

const REFUS = { error: "Identifiant ou mot de passe incorrect" };

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Méthode non autorisée" }, 405);

  const body = await req.json().catch(() => null);
  const identifiant = String(body?.identifiant ?? "").trim();
  const motDePasse = String(body?.mot_de_passe ?? "");
  if (!identifiant || !motDePasse) return json({ error: "Identifiant et mot de passe requis" }, 400);
  if (!identifiant.includes("@") && !normaliserTelephone(identifiant)) {
    return json({ error: "Numéro de téléphone invalide (9 chiffres, ex. 77 123 45 67)" }, 400);
  }

  const email = await emailDuCompte(identifiant);
  if (!email) return json(REFUS, 400);

  // Vérification du mot de passe par le service d'authentification de Supabase
  const r = await auth("token?grant_type=password", { email, password: motDePasse }, { ip: req.headers.get("x-forwarded-for") });
  if (r.status === 429) return json({ error: "Trop de tentatives, réessayez dans quelques minutes" }, 429);
  if (!r.ok || !r.data?.access_token) return json(REFUS, 400);

  return json({ access_token: r.data.access_token, refresh_token: r.data.refresh_token });
});
