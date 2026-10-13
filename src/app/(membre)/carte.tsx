// Carte de membre : QR code à présenter à l'accueil et état de l'abonnement
import { useCallback, useEffect, useState } from 'react';
import { Alert, View } from 'react-native';
import QRCode from 'react-native-qrcode-svg';

import { Bouton, Carte, Discret, Ecran, Pastille, T, Titre, couleurs, styles } from '@/components/ui';
import { useAuth } from '@/lib/auth';
import { dateCourte, fcfa, joursRestants, moyens } from '@/lib/format';
import { messageErreur, supabase, type Abonnement } from '@/lib/supabase';

export default function CarteMembre() {
  const { profil, rechargerProfil } = useAuth();
  const [abonnements, setAbonnements] = useState<Abonnement[]>([]);
  const [rafraichit, setRafraichit] = useState(false);

  const charger = useCallback(async () => {
    if (!profil) return;
    setRafraichit(true);
    const { data } = await supabase
      .from('abonnements')
      .select('id, debut, fin, montant, moyen_paiement, annule, formules(nom)')
      .eq('membre_id', profil.id)
      .eq('annule', false)
      .order('fin', { ascending: false });
    setAbonnements((data ?? []) as unknown as Abonnement[]);
    setRafraichit(false);
  }, [profil]);

  useEffect(() => {
    charger();
  }, [charger]);

  if (!profil) return null;

  const aujourdhui = new Date().toISOString().slice(0, 10);
  const enCours = abonnements.find((a) => a.debut <= aujourdhui && a.fin >= aujourdhui);
  const finMax = abonnements[0]?.fin ?? null;
  const restants = joursRestants(enCours ? finMax : null);

  const regenerer = () =>
    Alert.alert('Nouveau QR code', 'L’ancien QR code ne fonctionnera plus. Continuer ?', [
      { text: 'Annuler', style: 'cancel' },
      {
        text: 'Régénérer',
        onPress: async () => {
          const { error } = await supabase.rpc('regenerer_qr');
          if (error) Alert.alert('Erreur', messageErreur(error));
          else rechargerProfil();
        },
      },
    ]);

  return (
    <Ecran onRefresh={charger} refreshing={rafraichit}>
      <Titre sous={`Bonjour ${profil.nom || ''}`.trim()}>Ma carte</Titre>

      <Carte style={{ alignItems: 'center', paddingVertical: 28 }}>
        <View style={{ backgroundColor: '#fff', padding: 16, borderRadius: 16 }}>
          <QRCode value={profil.qr_token} size={220} />
        </View>
        <Discret>Présentez ce code à l’accueil</Discret>
        <View style={{ marginTop: 12 }}>
          {enCours ? (
            <Pastille texte={`Actif · ${restants} jour${restants > 1 ? 's' : ''} restant${restants > 1 ? 's' : ''}`} couleur={couleurs.ok} />
          ) : (
            <Pastille texte="Aucun abonnement actif" couleur={couleurs.erreur} />
          )}
        </View>
      </Carte>

      {enCours && restants <= 5 && (
        <Carte style={{ borderColor: couleurs.alerte }}>
          <T style={{ color: couleurs.alerte, fontWeight: '700' }}>Votre abonnement se termine bientôt</T>
          <Discret>Renouvelez-le à l’accueil pour continuer sans interruption.</Discret>
        </Carte>
      )}

      <T style={styles.sousTitre}>Historique</T>
      {abonnements.length === 0 && <Discret>Aucun abonnement pour le moment.</Discret>}
      {abonnements.map((a) => (
        <Carte key={a.id}>
          <View style={styles.ligne}>
            <T style={{ fontWeight: '700' }}>{a.formules?.nom ?? 'Formule'}</T>
            <T>{fcfa(a.montant)}</T>
          </View>
          <Discret>
            Du {dateCourte(a.debut)} au {dateCourte(a.fin)} · {moyens[a.moyen_paiement] ?? a.moyen_paiement}
          </Discret>
        </Carte>
      ))}

      <Bouton titre="Régénérer mon QR code" variante="contour" onPress={regenerer} />
    </Ecran>
  );
}
