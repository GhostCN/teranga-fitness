import 'react-native-url-polyfill/auto';
import AsyncStorage from '@react-native-async-storage/async-storage';
import { createClient } from '@supabase/supabase-js';
import { Platform } from 'react-native';

const url = process.env.EXPO_PUBLIC_SUPABASE_URL ?? '';
const anonKey = process.env.EXPO_PUBLIC_SUPABASE_ANON_KEY ?? '';

export const isConfigured = url.startsWith('https://') && !url.includes('VOTRE-PROJET');

export const supabase = createClient(isConfigured ? url : 'https://exemple.supabase.co', anonKey || 'cle', {
  auth: {
    storage: Platform.OS === 'web' ? undefined : AsyncStorage,
    autoRefreshToken: true,
    persistSession: true,
    detectSessionInUrl: false,
  },
});

export type Role = 'membre' | 'staff' | 'admin';

export type Profil = {
  id: string;
  nom: string;
  telephone: string | null;
  role: Role;
  qr_token: string;
};

export type Formule = {
  id: string;
  nom: string;
  description: string | null;
  duree_jours: number;
  prix: number;
};

export type Abonnement = {
  id: string;
  debut: string;
  fin: string;
  montant: number;
  moyen_paiement: string;
  annule: boolean;
  formules: { nom: string } | null;
};

export type CoursPlanning = {
  id: string;
  titre: string;
  coach: string | null;
  salle: string | null;
  debut: string;
  duree_min: number;
  capacite: number;
  places_restantes: number;
};

export type Settings = {
  nom_salle: string;
  slogan: string;
  whatsapp: string;
  adresse: string | null;
  horaires: string[];
};

// Messages d'erreur des fonctions SQL, déjà en français
export function messageErreur(e: unknown): string {
  if (e && typeof e === 'object' && 'message' in e) return String((e as { message: string }).message);
  return 'Une erreur est survenue';
}
