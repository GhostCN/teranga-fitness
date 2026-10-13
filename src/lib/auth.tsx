import type { Session } from '@supabase/supabase-js';
import { createContext, useCallback, useContext, useEffect, useState, type ReactNode } from 'react';

import { supabase, type Profil } from './supabase';

type AuthState = {
  session: Session | null;
  profil: Profil | null;
  chargement: boolean;
  rechargerProfil: () => Promise<void>;
  deconnexion: () => Promise<void>;
};

const AuthContext = createContext<AuthState | null>(null);

export function AuthProvider({ children }: { children: ReactNode }) {
  const [session, setSession] = useState<Session | null>(null);
  const [profil, setProfil] = useState<Profil | null>(null);
  const [chargement, setChargement] = useState(true);

  const chargerProfil = useCallback(async (s: Session | null) => {
    if (!s) {
      setProfil(null);
      return;
    }
    const { data } = await supabase.from('profiles').select('*').eq('id', s.user.id).single();
    setProfil(data as Profil | null);
  }, []);

  useEffect(() => {
    supabase.auth.getSession().then(async ({ data }) => {
      setSession(data.session);
      await chargerProfil(data.session);
      setChargement(false);
    });
    const { data: sub } = supabase.auth.onAuthStateChange((_event, s) => {
      setSession(s);
      chargerProfil(s);
    });
    return () => sub.subscription.unsubscribe();
  }, [chargerProfil]);

  const value: AuthState = {
    session,
    profil,
    chargement,
    rechargerProfil: () => chargerProfil(session),
    deconnexion: async () => {
      await supabase.auth.signOut();
    },
  };

  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>;
}

export function useAuth() {
  const ctx = useContext(AuthContext);
  if (!ctx) throw new Error('useAuth doit être utilisé dans AuthProvider');
  return ctx;
}

export const estStaff = (p: Profil | null) => p?.role === 'staff' || p?.role === 'admin';
