import type { ReactNode } from 'react';
import {
  ActivityIndicator,
  Pressable,
  RefreshControl,
  ScrollView,
  StyleSheet,
  Text,
  TextInput,
  View,
  type TextInputProps,
  type ViewStyle,
} from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

export const couleurs = {
  fond: '#0E0F12',
  carte: '#1A1C21',
  bord: '#2A2D34',
  texte: '#F4F5F7',
  discret: '#9BA1AC',
  accent: '#C6FF3D',
  accentTexte: '#0E0F12',
  ok: '#3DDC84',
  erreur: '#FF5C5C',
  alerte: '#FFB547',
};

export function Ecran({
  children,
  onRefresh,
  refreshing = false,
}: {
  children: ReactNode;
  onRefresh?: () => void;
  refreshing?: boolean;
}) {
  return (
    <SafeAreaView style={styles.ecran} edges={['top']}>
      <ScrollView
        contentContainerStyle={styles.contenu}
        refreshControl={
          onRefresh ? <RefreshControl refreshing={refreshing} onRefresh={onRefresh} tintColor={couleurs.accent} /> : undefined
        }
      >
        {children}
      </ScrollView>
    </SafeAreaView>
  );
}

export function Titre({ children, sous }: { children: ReactNode; sous?: string }) {
  return (
    <View style={{ marginBottom: 16 }}>
      <Text style={styles.titre}>{children}</Text>
      {sous ? <Text style={styles.discret}>{sous}</Text> : null}
    </View>
  );
}

export function Carte({ children, style }: { children: ReactNode; style?: ViewStyle }) {
  return <View style={[styles.carte, style]}>{children}</View>;
}

export function T({ children, style }: { children: ReactNode; style?: object }) {
  return <Text style={[styles.texte, style]}>{children}</Text>;
}

export function Discret({ children }: { children: ReactNode }) {
  return <Text style={styles.discret}>{children}</Text>;
}

export function Bouton({
  titre,
  onPress,
  variante = 'plein',
  chargement = false,
  desactive = false,
}: {
  titre: string;
  onPress: () => void;
  variante?: 'plein' | 'contour' | 'danger';
  chargement?: boolean;
  desactive?: boolean;
}) {
  const plein = variante === 'plein';
  return (
    <Pressable
      onPress={onPress}
      disabled={desactive || chargement}
      style={({ pressed }) => [
        styles.bouton,
        plein ? { backgroundColor: couleurs.accent } : { borderWidth: 1, borderColor: variante === 'danger' ? couleurs.erreur : couleurs.bord },
        (pressed || desactive) && { opacity: 0.6 },
      ]}
    >
      {chargement ? (
        <ActivityIndicator color={plein ? couleurs.accentTexte : couleurs.texte} />
      ) : (
        <Text
          style={[
            styles.boutonTexte,
            { color: plein ? couleurs.accentTexte : variante === 'danger' ? couleurs.erreur : couleurs.texte },
          ]}
        >
          {titre}
        </Text>
      )}
    </Pressable>
  );
}

export function Champ({ label, ...props }: TextInputProps & { label: string }) {
  return (
    <View style={{ marginBottom: 12 }}>
      <Text style={[styles.discret, { marginBottom: 6 }]}>{label}</Text>
      <TextInput placeholderTextColor={couleurs.discret} style={styles.champ} {...props} />
    </View>
  );
}

export function Pastille({ texte, couleur }: { texte: string; couleur: string }) {
  return (
    <View style={[styles.pastille, { backgroundColor: `${couleur}22` }]}>
      <Text style={{ color: couleur, fontWeight: '600', fontSize: 12 }}>{texte}</Text>
    </View>
  );
}

export function Chargement() {
  return (
    <View style={[styles.ecran, { justifyContent: 'center', alignItems: 'center' }]}>
      <ActivityIndicator color={couleurs.accent} size="large" />
    </View>
  );
}

export const styles = StyleSheet.create({
  ecran: { flex: 1, backgroundColor: couleurs.fond },
  contenu: { padding: 16, paddingBottom: 48, width: '100%', maxWidth: 720, alignSelf: 'center' },
  titre: { color: couleurs.texte, fontSize: 28, fontWeight: '800' },
  sousTitre: { color: couleurs.texte, fontSize: 18, fontWeight: '700', marginTop: 8, marginBottom: 10 },
  texte: { color: couleurs.texte, fontSize: 15 },
  discret: { color: couleurs.discret, fontSize: 14 },
  carte: {
    backgroundColor: couleurs.carte,
    borderRadius: 16,
    padding: 16,
    marginBottom: 12,
    borderWidth: 1,
    borderColor: couleurs.bord,
  },
  bouton: { borderRadius: 12, paddingVertical: 14, paddingHorizontal: 18, alignItems: 'center', marginTop: 8 },
  boutonTexte: { fontSize: 16, fontWeight: '700' },
  champ: {
    backgroundColor: couleurs.carte,
    borderColor: couleurs.bord,
    borderWidth: 1,
    borderRadius: 12,
    padding: 14,
    color: couleurs.texte,
    fontSize: 16,
  },
  pastille: { alignSelf: 'flex-start', borderRadius: 999, paddingHorizontal: 10, paddingVertical: 4 },
  ligne: { flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between', gap: 12 },
});
