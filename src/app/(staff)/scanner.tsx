// Accueil : scan du QR code des membres et historique des passages du jour
import { CameraView, useCameraPermissions } from 'expo-camera';
import { useIsFocused } from 'expo-router';
import { useCallback, useEffect, useRef, useState } from 'react';
import { Text, View } from 'react-native';

import { Bouton, Carte, Discret, Ecran, T, Titre, couleurs, styles } from '@/components/ui';
import { dateCourte, heure } from '@/lib/format';
import { messageErreur, supabase } from '@/lib/supabase';

type Resultat = { autorise: boolean; motif: string | null; nom?: string; telephone?: string; fin?: string | null };
type Passage = { id: number; autorise: boolean; motif: string | null; created_at: string; profiles: { nom: string } | null };

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export default function Scanner() {
  const [permission, demanderPermission] = useCameraPermissions();
  const focus = useIsFocused();
  const [resultat, setResultat] = useState<Resultat | null>(null);
  const [passages, setPassages] = useState<Passage[]>([]);
  const verrou = useRef(false);

  const chargerPassages = useCallback(async () => {
    const minuit = new Date();
    minuit.setHours(0, 0, 0, 0);
    const { data } = await supabase
      .from('passages')
      .select('id, autorise, motif, created_at, profiles!passages_membre_id_fkey(nom)')
      .gte('created_at', minuit.toISOString())
      .order('created_at', { ascending: false })
      .limit(50);
    setPassages((data ?? []) as unknown as Passage[]);
  }, []);

  useEffect(() => {
    chargerPassages();
  }, [chargerPassages]);

  const onScan = async ({ data }: { data: string }) => {
    // Le scanner remonte le même code plusieurs fois par seconde
    if (verrou.current) return;
    verrou.current = true;
    if (!UUID.test(data.trim())) {
      setResultat({ autorise: false, motif: 'Ce QR code n’est pas une carte de membre' });
      return;
    }
    const { data: r, error } = await supabase.rpc('valider_acces', { p_token: data.trim() });
    setResultat(error ? { autorise: false, motif: messageErreur(error) } : (r as Resultat));
    chargerPassages();
  };

  const suivant = () => {
    setResultat(null);
    verrou.current = false;
  };

  const entres = passages.filter((p) => p.autorise).length;

  return (
    <Ecran onRefresh={chargerPassages}>
      <Titre sous={`${entres} entrée${entres > 1 ? 's' : ''} aujourd’hui`}>Accueil</Titre>

      {!permission ? null : !permission.granted ? (
        <Carte>
          <T>La caméra est nécessaire pour scanner les cartes des membres.</T>
          <Bouton titre="Autoriser la caméra" onPress={demanderPermission} />
        </Carte>
      ) : resultat ? (
        <Carte style={{ borderColor: resultat.autorise ? couleurs.ok : couleurs.erreur, borderWidth: 2, alignItems: 'center', paddingVertical: 32 }}>
          <Text style={{ fontSize: 56 }}>{resultat.autorise ? '✅' : '⛔'}</Text>
          <Text style={[styles.titre, { color: resultat.autorise ? couleurs.ok : couleurs.erreur }]}>
            {resultat.autorise ? 'Accès autorisé' : 'Accès refusé'}
          </Text>
          {resultat.nom ? <T style={{ fontSize: 20, marginTop: 8 }}>{resultat.nom}</T> : null}
          {resultat.motif ? <Discret>{resultat.motif}</Discret> : null}
          {resultat.autorise && resultat.fin ? <Discret>Abonnement jusqu’au {dateCourte(resultat.fin)}</Discret> : null}
          <View style={{ alignSelf: 'stretch' }}>
            <Bouton titre="Scanner le suivant" onPress={suivant} />
          </View>
        </Carte>
      ) : (
        <View style={{ borderRadius: 16, overflow: 'hidden', aspectRatio: 1, marginBottom: 12 }}>
          {focus && (
            <CameraView
              style={{ flex: 1 }}
              facing="back"
              barcodeScannerSettings={{ barcodeTypes: ['qr'] }}
              onBarcodeScanned={onScan}
            />
          )}
        </View>
      )}

      <T style={styles.sousTitre}>Passages du jour</T>
      {passages.length === 0 && <Discret>Aucun passage pour l’instant.</Discret>}
      {passages.map((p) => (
        <View key={p.id} style={[styles.ligne, { paddingVertical: 8, borderBottomWidth: 1, borderBottomColor: couleurs.bord }]}>
          <T>
            {p.autorise ? '🟢' : '🔴'} {p.profiles?.nom || 'Inconnu'}
          </T>
          <Discret>
            {heure(p.created_at)}
            {p.motif ? ` · ${p.motif}` : ''}
          </Discret>
        </View>
      ))}
    </Ecran>
  );
}
