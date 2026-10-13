import { router } from 'expo-router';
import { useState } from 'react';
import { Pressable, Text, View } from 'react-native';

import { Bouton, Champ, Discret, Ecran, couleurs, styles } from '@/components/ui';
import { messageErreur, supabase } from '@/lib/supabase';

export default function Connexion() {
  const [mode, setMode] = useState<'connexion' | 'inscription'>('connexion');
  const [nom, setNom] = useState('');
  const [telephone, setTelephone] = useState('');
  const [email, setEmail] = useState('');
  const [motDePasse, setMotDePasse] = useState('');
  const [chargement, setChargement] = useState(false);
  const [erreur, setErreur] = useState<string | null>(null);

  const valider = async () => {
    setErreur(null);
    setChargement(true);
    try {
      const { data, error } =
        mode === 'inscription'
          ? await (async () => {
              if (!nom.trim()) throw new Error('Indiquez votre nom');
              return supabase.auth.signUp({
                email: email.trim(),
                password: motDePasse,
                options: { data: { nom: nom.trim(), telephone: telephone.trim() } },
              });
            })()
          : await supabase.auth.signInWithPassword({ email: email.trim(), password: motDePasse });
      if (error) throw error;
      if (!data.session) {
        // Confirmation par e-mail activée dans Supabase
        setErreur('Compte créé : confirmez votre e-mail puis connectez-vous.');
        setMode('connexion');
        return;
      }
      const { data: p } = await supabase.from('profiles').select('role').eq('id', data.session.user.id).single();
      router.replace(p?.role === 'staff' || p?.role === 'admin' ? '/(staff)/scanner' : '/(membre)/carte');
    } catch (e) {
      setErreur(messageErreur(e));
    } finally {
      setChargement(false);
    }
  };

  return (
    <Ecran>
      <View style={{ flexDirection: 'row', gap: 8, marginBottom: 20 }}>
        {(['connexion', 'inscription'] as const).map((m) => (
          <Pressable
            key={m}
            onPress={() => setMode(m)}
            style={[
              styles.pastille,
              { paddingHorizontal: 16, paddingVertical: 8 },
              mode === m && { backgroundColor: couleurs.accent },
            ]}
          >
            <Text style={{ color: mode === m ? couleurs.accentTexte : couleurs.texte, fontWeight: '700' }}>
              {m === 'connexion' ? 'Connexion' : 'Inscription'}
            </Text>
          </Pressable>
        ))}
      </View>

      {mode === 'inscription' && (
        <>
          <Champ label="Nom complet" value={nom} onChangeText={setNom} autoComplete="name" />
          <Champ label="Téléphone" value={telephone} onChangeText={setTelephone} keyboardType="phone-pad" placeholder="77 000 00 00" />
        </>
      )}
      <Champ label="E-mail" value={email} onChangeText={setEmail} keyboardType="email-address" autoCapitalize="none" autoComplete="email" />
      <Champ label="Mot de passe" value={motDePasse} onChangeText={setMotDePasse} secureTextEntry autoComplete="password" />

      {erreur && <Text style={{ color: couleurs.erreur, marginBottom: 8 }}>{erreur}</Text>}
      <Bouton titre={mode === 'connexion' ? 'Se connecter' : 'Créer mon compte'} onPress={valider} chargement={chargement} />
      {mode === 'inscription' && (
        <Discret>Votre abonnement est activé à l’accueil de la salle après paiement.</Discret>
      )}
    </Ecran>
  );
}
