import Ionicons from '@expo/vector-icons/Ionicons';
import { Redirect, Tabs } from 'expo-router';
import type { ComponentProps } from 'react';

import { estStaff, useAuth } from '@/lib/auth';
import { Chargement, couleurs } from './ui';

type Onglet = { name: string; title: string; icon: ComponentProps<typeof Ionicons>['name'] };

// Barre d'onglets commune aux espaces membre et équipe, avec garde d'accès
export function Onglets({ onglets, equipe = false }: { onglets: Onglet[]; equipe?: boolean }) {
  const { session, profil, chargement } = useAuth();

  if (chargement || (session && !profil)) return <Chargement />;
  if (!session) return <Redirect href="/connexion" />;
  if (equipe && !estStaff(profil)) return <Redirect href="/(membre)/carte" />;

  return (
    <Tabs
      screenOptions={{
        headerShown: false,
        tabBarActiveTintColor: couleurs.accent,
        tabBarInactiveTintColor: couleurs.discret,
        tabBarStyle: { backgroundColor: couleurs.carte, borderTopColor: couleurs.bord },
      }}
    >
      {onglets.map((o) => (
        <Tabs.Screen
          key={o.name}
          name={o.name}
          options={{
            title: o.title,
            tabBarIcon: ({ color, size }) => <Ionicons name={o.icon} color={color} size={size} />,
          }}
        />
      ))}
    </Tabs>
  );
}
