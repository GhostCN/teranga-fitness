// POST /functions/v1/supprimer-compte  (utilisateur connecté : en-tête Authorization)
// Supprime le compte de l'utilisateur : profil anonymisé (paiements passés conservés
// sans nom pour la comptabilité), réservations à venir annulées, photo effacée, accès de connexion supprimé.
import { admin, corsHeaders, json } from "../_shared/compte.ts";

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Méthode non autorisée" }, 405);

  // Le jeton est vérifié ici (verify_jwt désactivé : compatible avec les clés de signature récentes)
  const jeton = (req.headers.get("authorization") ?? "").replace(/^Bearer\s+/i, "");
  const { data, error } = await admin.auth.getUser(jeton);
  const user = data?.user;
  if (error || !user) return json({ error: "Session expirée, reconnectez-vous" }, 401);

  const { error: errAnonyme } = await admin.rpc("anonymiser_profil", { p_id: user.id });
  if (errAnonyme) return json({ error: errAnonyme.message }, 400);

  // Coach IA : questionnaire (blessures, âge…), programmes et conversations effacés
  await admin.from("programmes_ia").delete().eq("membre_id", user.id);
  await admin.from("messages_coach_ia").delete().eq("membre_id", user.id);

  // Photo d'identification effacée (absente : rien à faire)
  await admin.storage.from("photos").remove([`${user.id}.jpg`]);

  // Suppression « douce » : la ligne reste pour les paiements, e-mail et téléphone sont effacés
  const { error: errSuppr } = await admin.auth.admin.deleteUser(user.id, true);
  if (errSuppr) return json({ error: "Suppression impossible, réessayez plus tard" }, 500);

  return json({ ok: true });
});
