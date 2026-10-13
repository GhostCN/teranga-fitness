// POST /functions/v1/connexion  { identifiant, mot_de_passe }  (public, sans JWT)
// Connexion par e-mail OU par numéro de téléphone. Le numéro est converti en e-mail
// côté serveur : l'adresse n'est jamais renvoyée au client, et la réponse est la même
// que le numéro existe ou non (pas de moyen de savoir qui est inscrit).
import { createClient } from "npm:@supabase/supabase-js@2";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const admin = createClient(SUPABASE_URL, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
  auth: { persistSession: false, autoRefreshToken: false },
});

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (data: unknown, status = 200) =>
  new Response(JSON.stringify(data), { status, headers: { ...corsHeaders, "Content-Type": "application/json" } });

const REFUS = { error: "Identifiant ou mot de passe incorrect" };

// « +221 77 123 45 67 » → « 771234567 » (même règle que normaliser_telephone en SQL)
function normaliserTelephone(s: string): string | null {
  const c = s.replace(/\D/g, "");
  if (c.length === 12 && c.startsWith("221")) return c.slice(3);
  return c.length === 9 ? c : null;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Méthode non autorisée" }, 405);

  const body = await req.json().catch(() => null);
  const identifiant = String(body?.identifiant ?? "").trim();
  const motDePasse = String(body?.mot_de_passe ?? "");
  if (!identifiant || !motDePasse) return json({ error: "Identifiant et mot de passe requis" }, 400);

  let email: string | null = null;
  if (identifiant.includes("@")) {
    email = identifiant.toLowerCase();
  } else {
    const tel = normaliserTelephone(identifiant);
    if (!tel) return json({ error: "Numéro de téléphone invalide (9 chiffres, ex. 77 123 45 67)" }, 400);
    const { data: profil } = await admin.from("profiles").select("id").eq("telephone", tel).maybeSingle();
    if (profil) {
      const { data } = await admin.auth.admin.getUserById(profil.id);
      email = data.user?.email ?? null;
    }
  }
  if (!email) return json(REFUS, 400);

  // Vérification du mot de passe par le service d'authentification de Supabase
  const r = await fetch(`${SUPABASE_URL}/auth/v1/token?grant_type=password`, {
    method: "POST",
    headers: {
      apikey: ANON_KEY,
      "Content-Type": "application/json",
      // Transmet l'IP du client pour la limitation des tentatives
      "X-Forwarded-For": req.headers.get("x-forwarded-for") ?? "",
    },
    body: JSON.stringify({ email, password: motDePasse }),
  });
  const session = await r.json().catch(() => null);
  if (r.status === 429) return json({ error: "Trop de tentatives, réessayez dans quelques minutes" }, 429);
  if (!r.ok || !session?.access_token) return json(REFUS, 400);

  return json({ access_token: session.access_token, refresh_token: session.refresh_token });
});
