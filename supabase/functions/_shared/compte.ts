// Outils partagés des fonctions serveur : client de service, CORS, recherche d'un compte
import { createClient } from "npm:@supabase/supabase-js@2";

export const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
export const ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;

// Client « service role » : contourne la RLS, uniquement côté serveur
export const admin = createClient(SUPABASE_URL, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
  auth: { persistSession: false, autoRefreshToken: false },
});

export const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

export const json = (data: unknown, status = 200) =>
  new Response(JSON.stringify(data), { status, headers: { ...corsHeaders, "Content-Type": "application/json" } });

// « +221 77 123 45 67 » → « 771234567 » (même règle que normaliser_telephone en SQL)
export function normaliserTelephone(s: string): string | null {
  const c = s.replace(/\D/g, "");
  if (c.length === 12 && c.startsWith("221")) return c.slice(3);
  return c.length === 9 ? c : null;
}

/** E-mail du compte correspondant à un e-mail ou à un numéro ; null si inconnu ou supprimé */
export async function emailDuCompte(identifiant: string): Promise<string | null> {
  if (identifiant.includes("@")) return identifiant.trim().toLowerCase();
  const tel = normaliserTelephone(identifiant);
  if (!tel) return null;
  const { data: profil } = await admin
    .from("profiles")
    .select("id")
    .eq("telephone", tel)
    .is("supprime_le", null)
    .maybeSingle();
  if (!profil) return null;
  const { data } = await admin.auth.admin.getUserById(profil.id);
  return data.user?.email ?? null;
}

/** Appel direct au service d'authentification Supabase */
export async function auth(chemin: string, corps: unknown, init: { methode?: string; jeton?: string; ip?: string | null } = {}) {
  const r = await fetch(`${SUPABASE_URL}/auth/v1/${chemin}`, {
    method: init.methode ?? "POST",
    headers: {
      apikey: ANON_KEY,
      "Content-Type": "application/json",
      ...(init.jeton ? { Authorization: `Bearer ${init.jeton}` } : {}),
      ...(init.ip ? { "X-Forwarded-For": init.ip } : {}),
    },
    body: JSON.stringify(corps),
  });
  return { status: r.status, ok: r.ok, data: await r.json().catch(() => null) };
}
