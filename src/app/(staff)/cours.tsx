// Gestion du planning : ajout et annulation de cours, liste des inscrits
import { router } from 'expo-router';
import { useCallback, useEffect, useState } from 'react';
import { Alert, Pressable, View } from 'react-native';

import { Bouton, Carte, Champ, Discret, Ecran, Pastille, T, Titre, couleurs, styles } from '@/components/ui';
import { useAuth } from '@/lib/auth';
import { jourHeure } from '@/lib/format';
import { messageErreur, supabase, type CoursPlanning } from '@/lib/supabase';

type Inscrit = { profiles: { nom: string; telephone: string | null } | null };

export default function Cours() {
  const { deconnexion } = useAuth();
  const [cours, setCours] = useState<CoursPlanning[]>([]);
  const [ouvert, setOuvert] = useState<string | null>(null);
  const [inscrits, setInscrits] = useState<Inscrit[]>([]);
  const [ajout, setAjout] = useState(false);
  const [form, setForm] = useState({ titre: '', coach: '', salle: '', date: '', heure: '18:00', duree: '60', capacite: '20' });
  const [rafraichit, setRafraichit] = useState(false);

  const charger = useCallback(async () => {
    setRafraichit(true);
    const { data } = await supabase.from('planning').select('*').order('debut').limit(100);
    setCours((data ?? []) as CoursPlanning[]);
    setRafraichit(false);
  }, []);

  useEffect(() => {
    charger();
  }, [charger]);

  const voirInscrits = async (id: string) => {
    if (ouvert === id) return setOuvert(null);
    setOuvert(id);
    const { data } = await supabase.from('reservations').select('profiles(nom, telephone)').eq('cours_id', id);
    setInscrits((data ?? []) as unknown as Inscrit[]);
  };

  const ajouter = async () => {
    // Saisie au format AAAA-MM-JJ et HH:MM, heure locale
    const debut = new Date(`${form.date}T${form.heure}:00`);
    if (!form.titre.trim() || Number.isNaN(debut.getTime())) {
      return Alert.alert('Vérifiez le titre, la date (AAAA-MM-JJ) et l’heure (HH:MM)');
    }
    const { error } = await supabase.from('cours').insert({
      titre: form.titre.trim(),
      coach: form.coach.trim() || null,
      salle: form.salle.trim() || null,
      debut: debut.toISOString(),
      duree_min: Number(form.duree) || 60,
      capacite: Number(form.capacite) || 20,
    });
    if (error) return Alert.alert('Erreur', messageErreur(error));
    setAjout(false);
    setForm({ ...form, titre: '', date: '' });
    charger();
  };

  const annuler = async (id: string) => {
    const { error } = await supabase.from('cours').update({ annule: true }).eq('id', id);
    if (error) Alert.alert('Erreur', messageErreur(error));
    charger();
  };

  const champ = (cle: keyof typeof form, label: string, placeholder?: string) => (
    <Champ label={label} value={form[cle]} placeholder={placeholder} onChangeText={(v) => setForm({ ...form, [cle]: v })} />
  );

  return (
    <Ecran onRefresh={charger} refreshing={rafraichit}>
      <Titre sous="Planning des cours collectifs">Cours</Titre>

      {ajout ? (
        <Carte>
          {champ('titre', 'Titre', 'Zumba, Cardio boxe…')}
          {champ('coach', 'Coach')}
          {champ('salle', 'Salle', 'Studio 1')}
          <View style={{ flexDirection: 'row', gap: 8 }}>
            <View style={{ flex: 1 }}>{champ('date', 'Date', '2026-10-20')}</View>
            <View style={{ flex: 1 }}>{champ('heure', 'Heure', '18:00')}</View>
          </View>
          <View style={{ flexDirection: 'row', gap: 8 }}>
            <View style={{ flex: 1 }}>{champ('duree', 'Durée (min)')}</View>
            <View style={{ flex: 1 }}>{champ('capacite', 'Places')}</View>
          </View>
          <Bouton titre="Ajouter le cours" onPress={ajouter} />
          <Bouton titre="Fermer" variante="contour" onPress={() => setAjout(false)} />
        </Carte>
      ) : (
        <Bouton titre="+ Nouveau cours" onPress={() => setAjout(true)} />
      )}

      <View style={{ height: 12 }} />
      {cours.map((c) => (
        <Carte key={c.id}>
          <Pressable onPress={() => voirInscrits(c.id)}>
            <View style={styles.ligne}>
              <View style={{ flex: 1 }}>
                <T style={{ fontWeight: '700' }}>{c.titre}</T>
                <Discret>
                  {jourHeure(c.debut)}
                  {c.coach ? ` · ${c.coach}` : ''}
                </Discret>
              </View>
              <Pastille
                texte={`${c.capacite - c.places_restantes}/${c.capacite}`}
                couleur={c.places_restantes > 0 ? couleurs.ok : couleurs.erreur}
              />
            </View>
          </Pressable>
          {ouvert === c.id && (
            <View style={{ marginTop: 10 }}>
              {inscrits.length === 0 && <Discret>Aucun inscrit.</Discret>}
              {inscrits.map((i, n) => (
                <T key={n}>
                  • {i.profiles?.nom ?? 'Membre'} {i.profiles?.telephone ? `· ${i.profiles.telephone}` : ''}
                </T>
              ))}
              <Bouton
                titre="Annuler ce cours"
                variante="danger"
                onPress={() =>
                  Alert.alert('Annuler ce cours ?', 'Il disparaîtra du planning des membres.', [
                    { text: 'Non', style: 'cancel' },
                    { text: 'Oui, annuler', style: 'destructive', onPress: () => annuler(c.id) },
                  ])
                }
              />
            </View>
          )}
        </Carte>
      ))}

      <Bouton titre="Mon espace membre" variante="contour" onPress={() => router.replace('/(membre)/carte')} />
      <Bouton
        titre="Se déconnecter"
        variante="danger"
        onPress={async () => {
          await deconnexion();
          router.replace('/');
        }}
      />
    </Ecran>
  );
}
