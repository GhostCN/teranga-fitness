// Membres : recherche, état de l'abonnement et encaissement d'un renouvellement
import { useCallback, useEffect, useMemo, useState } from 'react';
import { Alert, Linking, Pressable, Text, View } from 'react-native';

import { Bouton, Carte, Champ, Discret, Ecran, Pastille, T, Titre, couleurs, styles } from '@/components/ui';
import { dateCourte, fcfa, joursRestants, moyens } from '@/lib/format';
import { messageErreur, supabase, type Formule } from '@/lib/supabase';

type Membre = {
  id: string;
  nom: string;
  telephone: string | null;
  role: string;
  abonnements: { fin: string; annule: boolean }[];
};

const finDe = (m: Membre) =>
  m.abonnements.filter((a) => !a.annule).reduce<string | null>((max, a) => (!max || a.fin > max ? a.fin : max), null);

export default function Membres() {
  const [membres, setMembres] = useState<Membre[]>([]);
  const [formules, setFormules] = useState<Formule[]>([]);
  const [recherche, setRecherche] = useState('');
  const [filtre, setFiltre] = useState<'tous' | 'actifs' | 'expirent' | 'expires'>('tous');
  const [ouvert, setOuvert] = useState<string | null>(null);
  const [formule, setFormule] = useState<string | null>(null);
  const [moyen, setMoyen] = useState('wave');
  const [enregistre, setEnregistre] = useState(false);
  const [rafraichit, setRafraichit] = useState(false);

  const charger = useCallback(async () => {
    setRafraichit(true);
    const [m, f] = await Promise.all([
      supabase.from('profiles').select('id, nom, telephone, role, abonnements!abonnements_membre_id_fkey(fin, annule)').order('nom'),
      supabase.from('formules').select('*').eq('actif', true).order('ordre'),
    ]);
    setMembres((m.data ?? []) as Membre[]);
    setFormules((f.data ?? []) as Formule[]);
    setRafraichit(false);
  }, []);

  useEffect(() => {
    charger();
  }, [charger]);

  const liste = useMemo(() => {
    const q = recherche.trim().toLowerCase();
    return membres.filter((m) => {
      if (q && !m.nom.toLowerCase().includes(q) && !(m.telephone ?? '').includes(q)) return false;
      const j = joursRestants(finDe(m));
      if (filtre === 'actifs') return j > 0;
      if (filtre === 'expirent') return j > 0 && j <= 7;
      if (filtre === 'expires') return j === 0;
      return true;
    });
  }, [membres, recherche, filtre]);

  const encaisser = async (m: Membre) => {
    if (!formule) return Alert.alert('Choisissez une formule');
    setEnregistre(true);
    const { error } = await supabase.rpc('enregistrer_abonnement', { p_membre: m.id, p_formule: formule, p_moyen: moyen });
    setEnregistre(false);
    if (error) return Alert.alert('Erreur', messageErreur(error));
    setOuvert(null);
    setFormule(null);
    charger();
  };

  const relancer = (m: Membre, fin: string | null) => {
    const tel = (m.telephone ?? '').replace(/\D/g, '');
    const numero = tel.length === 9 ? `221${tel}` : tel;
    const texte = fin
      ? `Bonjour ${m.nom}, votre abonnement se termine le ${dateCourte(fin)}. Passez à l’accueil pour le renouveler 💪`
      : `Bonjour ${m.nom}, on vous attend à la salle ! Passez à l’accueil pour activer votre abonnement 💪`;
    Linking.openURL(`https://wa.me/${numero}?text=${encodeURIComponent(texte)}`);
  };

  return (
    <Ecran onRefresh={charger} refreshing={rafraichit}>
      <Titre sous={`${membres.length} comptes`}>Membres</Titre>
      <Champ label="Rechercher" value={recherche} onChangeText={setRecherche} placeholder="Nom ou téléphone" />
      <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 8, marginBottom: 12 }}>
        {(
          [
            ['tous', 'Tous'],
            ['actifs', 'Actifs'],
            ['expirent', 'Expirent sous 7 j'],
            ['expires', 'Expirés'],
          ] as const
        ).map(([id, label]) => (
          <Pressable key={id} onPress={() => setFiltre(id)}>
            <Pastille texte={label} couleur={filtre === id ? couleurs.accent : couleurs.discret} />
          </Pressable>
        ))}
      </View>

      {liste.map((m) => {
        const fin = finDe(m);
        const j = joursRestants(fin);
        const estOuvert = ouvert === m.id;
        return (
          <Carte key={m.id}>
            <Pressable onPress={() => setOuvert(estOuvert ? null : m.id)}>
              <View style={styles.ligne}>
                <View style={{ flex: 1 }}>
                  <T style={{ fontWeight: '700' }}>
                    {m.nom || 'Sans nom'}
                    {m.role !== 'membre' ? '  · équipe' : ''}
                  </T>
                  <Discret>{m.telephone || 'Pas de téléphone'}</Discret>
                </View>
                <Pastille
                  texte={j > 0 ? `${j} j` : fin ? 'Expiré' : 'Aucun'}
                  couleur={j > 7 ? couleurs.ok : j > 0 ? couleurs.alerte : couleurs.erreur}
                />
              </View>
            </Pressable>

            {estOuvert && (
              <View style={{ marginTop: 12 }}>
                {fin ? <Discret>Fin d’abonnement : {dateCourte(fin)}</Discret> : null}
                <Text style={[styles.discret, { marginTop: 12, marginBottom: 6 }]}>Formule</Text>
                <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 8 }}>
                  {formules.map((f) => (
                    <Pressable key={f.id} onPress={() => setFormule(f.id)}>
                      <Pastille texte={`${f.nom} · ${fcfa(f.prix)}`} couleur={formule === f.id ? couleurs.accent : couleurs.discret} />
                    </Pressable>
                  ))}
                </View>
                <Text style={[styles.discret, { marginTop: 12, marginBottom: 6 }]}>Paiement</Text>
                <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 8 }}>
                  {Object.entries(moyens).map(([id, label]) => (
                    <Pressable key={id} onPress={() => setMoyen(id)}>
                      <Pastille texte={label} couleur={moyen === id ? couleurs.accent : couleurs.discret} />
                    </Pressable>
                  ))}
                </View>
                <Bouton titre="Encaisser et activer" onPress={() => encaisser(m)} chargement={enregistre} />
                {m.telephone ? <Bouton titre="Relancer sur WhatsApp" variante="contour" onPress={() => relancer(m, fin)} /> : null}
              </View>
            )}
          </Carte>
        );
      })}
    </Ecran>
  );
}
