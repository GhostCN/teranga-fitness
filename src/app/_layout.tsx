import { Stack } from 'expo-router';
import { StatusBar } from 'expo-status-bar';

import { couleurs } from '@/components/ui';
import { AuthProvider } from '@/lib/auth';

export default function RootLayout() {
  return (
    <AuthProvider>
      <StatusBar style="light" />
      <Stack
        screenOptions={{
          headerShown: false,
          contentStyle: { backgroundColor: couleurs.fond },
        }}
      >
        <Stack.Screen name="index" />
        <Stack.Screen
          name="connexion"
          options={{
            presentation: 'modal',
            headerShown: true,
            title: 'Mon compte',
            headerStyle: { backgroundColor: couleurs.fond },
            headerTintColor: couleurs.texte,
          }}
        />
        <Stack.Screen name="(membre)" />
        <Stack.Screen name="(staff)" />
      </Stack>
    </AuthProvider>
  );
}
