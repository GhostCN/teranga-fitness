import { router } from 'expo-router';
import { useEffect, useState } from 'react';
import { Alert } from 'react-native';

import { Bouton, Champ, Discret, Ecran, Titre } from '@/components/ui';
import { estStaff, useAuth } from '@/lib/auth';
import { messageErreur, supabase } from '@/lib/supabase';

export default function Profil() {
  const { session, profil, rechargerProfil, deconnexion } = useAuth();
  const [nom, setNom] = useState('');
  const [telephone, setTelephone] = useState('');
  const [enregistre, setEnregistre] = useState(false);

  useEffect(() => {
    setNom(profil?.nom ?? '');
    setTelephone(profil?.telephone ?? '');
  }, [profil]);

  if (!profil) return null;

  const enregistrer = async () => {
    setEnregistre(true);
    const { error } = await supabase.from('profiles').update({ nom: nom.trim(), telephone: telephone.trim() }).eq('id', profil.id);
    setEnregistre(false);
    if (error) Alert.alert('Erreur', messageErreur(error));
    else rechargerProfil();
  };

  return (
    <Ecran>
      <Titre sous={session?.user.email}>Profil</Titre>
      <Champ label="Nom complet" value={nom} onChangeText={setNom} />
      <Champ label="Téléphone" value={telephone} onChangeText={setTelephone} keyboardType="phone-pad" />
      <Bouton titre="Enregistrer" onPress={enregistrer} chargement={enregistre} />
      {estStaff(profil) && <Bouton titre="Espace équipe" variante="contour" onPress={() => router.replace('/(staff)/scanner')} />}
      <Bouton titre="Voir la vitrine" variante="contour" onPress={() => router.replace('/')} />
      <Bouton
        titre="Se déconnecter"
        variante="danger"
        onPress={async () => {
          await deconnexion();
          router.replace('/');
        }}
      />
      <Discret>Pour supprimer votre compte, adressez-vous à l’accueil.</Discret>
    </Ecran>
  );
}
