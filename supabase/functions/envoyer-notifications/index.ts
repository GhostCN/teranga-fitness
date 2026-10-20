// POST /functions/v1/envoyer-notifications  (appelée chaque minute par la base, en-tête x-cle-notifications)
// Envoie les notifications en attente via Firebase Cloud Messaging (API HTTP v1).
//
// Secrets :
//   NOTIF_CLE             même valeur que config_interne.cle_notifications (protège l'appel)
//   FCM_COMPTE_SERVICE    contenu JSON du compte de service Firebase. Absent : rien n'est envoyé.
import { admin, json } from "../_shared/compte.ts";

type CompteService = { project_id: string; client_email: string; private_key: string };

const b64url = (data: Uint8Array | string) =>
  btoa(typeof data === "string" ? data : String.fromCharCode(...data))
    .replace(/=+$/, "").replace(/\+/g, "-").replace(/\//g, "_");

// Jeton d'accès Google (OAuth2, JWT signé RS256 avec la clé du compte de service), gardé 50 min
let jetonGoogle: { valeur: string; expire: number } | null = null;
async function accesGoogle(compte: CompteService): Promise<string> {
  if (jetonGoogle && jetonGoogle.expire > Date.now()) return jetonGoogle.valeur;
  const maintenant = Math.floor(Date.now() / 1000);
  const entete = b64url(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const charge = b64url(JSON.stringify({
    iss: compte.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    iat: maintenant,
    exp: maintenant + 3600,
  }));
  const pem = compte.private_key.replace(/-----[^-]+-----/g, "").replace(/\s/g, "");
  const cle = await crypto.subtle.importKey(
    "pkcs8", Uint8Array.from(atob(pem), (c) => c.charCodeAt(0)),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"],
  );
  const signature = new Uint8Array(
    await crypto.subtle.sign("RSASSA-PKCS1-v1_5", cle, new TextEncoder().encode(`${entete}.${charge}`)),
  );
  const r = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: `${entete}.${charge}.${b64url(signature)}`,
    }),
  });
  const d = await r.json();
  if (!r.ok) throw new Error(`Google OAuth : ${d.error_description ?? d.error}`);
  jetonGoogle = { valeur: d.access_token, expire: Date.now() + 50 * 60 * 1000 };
  return jetonGoogle.valeur;
}

Deno.serve(async (req) => {
  if (req.headers.get("x-cle-notifications") !== Deno.env.get("NOTIF_CLE")) {
    return json({ error: "Non autorisé" }, 401);
  }
  const brut = Deno.env.get("FCM_COMPTE_SERVICE");
  if (!brut) return json({ ok: true, envoyees: 0, info: "Firebase non configuré" });
  const compte: CompteService = JSON.parse(brut);
  const acces = await accesGoogle(compte);

  const { data: file, error } = await admin
    .from("notifications")
    .select("id, membre_id, titre, corps, type, lien, tentatives")
    .is("envoyee_le", null)
    .lt("tentatives", 3)
    .order("creee_le", { ascending: true })
    .limit(200);
  if (error) return json({ error: error.message }, 500);

  let envoyees = 0;
  for (const n of file ?? []) {
    const { data: appareils } = await admin.from("appareils").select("jeton").eq("membre_id", n.membre_id);
    let reussi = false;
    let derniereErreur: string | null = null;
    for (const { jeton } of appareils ?? []) {
      const r = await fetch(`https://fcm.googleapis.com/v1/projects/${compte.project_id}/messages:send`, {
        method: "POST",
        headers: { Authorization: `Bearer ${acces}`, "Content-Type": "application/json" },
        body: JSON.stringify({
          message: {
            token: jeton,
            notification: { title: n.titre, body: n.corps },
            data: { type: n.type, lien: n.lien ?? "" },
            android: { priority: "high", notification: { channel_id: "teranga", sound: "default" } },
            apns: { payload: { aps: { sound: "default" } } },
          },
        }),
      });
      if (r.ok) {
        reussi = true;
      } else {
        const d = await r.json().catch(() => ({}));
        derniereErreur = d?.error?.message ?? `HTTP ${r.status}`;
        // Application désinstallée ou jeton périmé : on oublie ce téléphone
        if (r.status === 404 || d?.error?.details?.some((x: { errorCode?: string }) => x.errorCode === "UNREGISTERED")) {
          await admin.from("appareils").delete().eq("jeton", jeton);
        }
      }
    }
    await admin.from("notifications").update(
      reussi || !(appareils ?? []).length
        ? { envoyee_le: new Date().toISOString(), erreur: reussi ? null : "Aucun téléphone" }
        : { tentatives: n.tentatives + 1, erreur: derniereErreur },
    ).eq("id", n.id);
    if (reussi) envoyees++;
  }
  return json({ ok: true, envoyees, traitees: file?.length ?? 0 });
});
