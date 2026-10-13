// Planning des cours collectifs : réservation et annulation de place
import { useCallback, useEffect, useState } from 'react';
import { Alert, Text, View } from 'react-native';

import { Bouton, Carte, Discret, Ecran, Pastille, T, Titre, couleurs, styles } from '@/components/ui';
import { useAuth } from '@/lib/auth';
import { heure, jour } from '@/lib/format';
import { messageErreur, supabase, type CoursPlanning } from '@/lib/supabase';

export default function Planning() {
  const { profil } = useAuth();
  const [cours, setCours] = useState<CoursPlanning[]>([]);
  const [mesResa, setMesResa] = useState<Set<string>>(new Set());
  const [enCours, setEnCours] = useState<string | null>(null);
  const [rafraichit, setRafraichit] = useState(false);

  const charger = useCallback(async () => {
    if (!profil) return;
    setRafraichit(true);
    const [p, r] = await Promise.all([
      supabase.from('planning').select('*').gte('debut', new Date().toISOString()).order('debut').limit(100),
      supabase.from('reservations').select('cours_id').eq('membre_id', profil.id),
    ]);
    setCours((p.data ?? []) as CoursPlanning[]);
    setMesResa(new Set((r.data ?? []).map((x: { cours_id: string }) => x.cours_id)));
    setRafraichit(false);
  }, [profil]);

  useEffect(() => {
    charger();
  }, [charger]);

  const basculer = async (c: CoursPlanning) => {
    setEnCours(c.id);
    const { error } = await supabase.rpc(mesResa.has(c.id) ? 'annuler_reservation' : 'reserver_cours', { p_cours: c.id });
    setEnCours(null);
    if (error) Alert.alert('Réservation impossible', messageErreur(error));
    charger();
  };

  // Regroupement par jour
  const parJour = cours.reduce<Record<string, CoursPlanning[]>>((acc, c) => {
    const j = jour(c.debut);
    (acc[j] ??= []).push(c);
    return acc;
  }, {});

  return (
    <Ecran onRefresh={charger} refreshing={rafraichit}>
      <Titre sous="Réservez votre place dans les cours collectifs">Planning</Titre>
      {cours.length === 0 && !rafraichit && <Discret>Aucun cours programmé pour le moment.</Discret>}
      {Object.entries(parJour).map(([j, liste]) => (
        <View key={j}>
          <Text style={[styles.sousTitre, { textTransform: 'capitalize' }]}>{j}</Text>
          {liste.map((c) => {
            const reserve = mesResa.has(c.id);
            const complet = c.places_restantes <= 0 && !reserve;
            return (
              <Carte key={c.id} style={reserve ? { borderColor: couleurs.accent } : undefined}>
                <View style={styles.ligne}>
                  <View style={{ flex: 1 }}>
                    <T style={{ fontSize: 17, fontWeight: '700' }}>
                      {heure(c.debut)} · {c.titre}
                    </T>
                    <Discret>
                      {c.duree_min} min{c.coach ? ` · ${c.coach}` : ''}
                      {c.salle ? ` · ${c.salle}` : ''}
                    </Discret>
                  </View>
                  <Pastille
                    texte={reserve ? 'Réservé' : complet ? 'Complet' : `${c.places_restantes}/${c.capacite}`}
                    couleur={reserve ? couleurs.accent : complet ? couleurs.erreur : couleurs.ok}
                  />
                </View>
                {!complet && (
                  <Bouton
                    titre={reserve ? 'Annuler ma place' : 'Réserver'}
                    variante={reserve ? 'contour' : 'plein'}
                    chargement={enCours === c.id}
                    onPress={() => basculer(c)}
                  />
                )}
              </Carte>
            );
          })}
        </View>
      ))}
    </Ecran>
  );
}
