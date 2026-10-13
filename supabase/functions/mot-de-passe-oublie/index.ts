// POST /functions/v1/mot-de-passe-oublie  (public, sans JWT)
//   { action: "envoyer", identifiant }                          → envoie un code à 6 chiffres par e-mail
//   { action: "verifier", identifiant, code, mot_de_passe }     → change le mot de passe, renvoie la session
// L'identifiant est un e-mail ou un numéro de téléphone. Pour « envoyer », la réponse est
// identique que le compte existe ou non (on ne peut pas savoir qui est inscrit).
import { auth, corsHeaders, emailDuCompte, json } from "../_shared/compte.ts";

const CODE_INVALIDE = { error: "Code incorrect ou expiré" };

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Méthode non autorisée" }, 405);

  const body = await req.json().catch(() => null);
  const action = body?.action;
  const identifiant = String(body?.identifiant ?? "").trim();
  if (!identifiant) return json({ error: "Indiquez votre e-mail ou votre numéro" }, 400);
  const ip = req.headers.get("x-forwarded-for");
  const email = await emailDuCompte(identifiant);

  if (action === "envoyer") {
    if (email) {
      const r = await auth("recover", { email }, { ip });
      if (r.status === 429) return json({ error: "Trop de demandes, réessayez dans une minute" }, 429);
    }
    return json({ ok: true, message: "Si un compte correspond, un code à 6 chiffres a été envoyé par e-mail." });
  }

  if (action === "verifier") {
    const code = String(body?.code ?? "").replace(/\D/g, "");
    const motDePasse = String(body?.mot_de_passe ?? "");
    if (code.length !== 6) return json(CODE_INVALIDE, 400);
    if (motDePasse.length < 6) return json({ error: "Le mot de passe doit faire au moins 6 caractères" }, 400);
    if (!email) return json(CODE_INVALIDE, 400);

    const v = await auth("verify", { type: "recovery", email, token: code }, { ip });
    if (v.status === 429) return json({ error: "Trop de tentatives, réessayez dans quelques minutes" }, 429);
    if (!v.ok || !v.data?.access_token) return json(CODE_INVALIDE, 400);

    const maj = await auth("user", { password: motDePasse }, { methode: "PUT", jeton: v.data.access_token, ip });
    if (!maj.ok) {
      const msg = String(maj.data?.msg ?? maj.data?.message ?? "");
      return json({ error: msg.includes("different") ? "Choisissez un mot de passe différent de l’ancien" : "Mot de passe refusé" }, 400);
    }
    return json({ access_token: v.data.access_token, refresh_token: v.data.refresh_token });
  }

  return json({ error: "Action inconnue" }, 400);
});
