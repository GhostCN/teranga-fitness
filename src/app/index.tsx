// Vitrine : présentation de la salle, tarifs, horaires et cours à venir.
// Visible sans compte, sur mobile comme sur le web.
import { router } from 'expo-router';
import { useEffect, useState } from 'react';
import { Linking, Text, View } from 'react-native';

import { Bouton, Carte, Discret, Ecran, Pastille, T, couleurs, styles } from '@/components/ui';
import { estStaff, useAuth } from '@/lib/auth';
import { fcfa, heure, jour } from '@/lib/format';
import { isConfigured, supabase, type CoursPlanning, type Formule, type Settings } from '@/lib/supabase';

const reglagesParDefaut: Settings = {
  nom_salle: 'Dakar Fit',
  slogan: 'Ta salle, ton rythme.',
  whatsapp: '221770000000',
  adresse: null,
  horaires: ['Lun – Ven : 6 h – 22 h', 'Sam : 8 h – 20 h', 'Dim : 9 h – 14 h'],
};

export default function Vitrine() {
  const { session, profil } = useAuth();
  const [reglages, setReglages] = useState<Settings>(reglagesParDefaut);
  const [formules, setFormules] = useState<Formule[]>([]);
  const [cours, setCours] = useState<CoursPlanning[]>([]);

  useEffect(() => {
    if (!isConfigured) return;
    supabase.from('settings').select('*').single().then(({ data }) => data && setReglages(data as Settings));
    supabase.from('formules').select('*').eq('actif', true).order('ordre').then(({ data }) => setFormules((data ?? []) as Formule[]));
    supabase
      .from('planning')
      .select('*')
      .order('debut')
      .limit(6)
      .then(({ data }) => setCours((data ?? []) as CoursPlanning[]));
  }, []);

  const ouvrirEspace = () => {
    if (!session) router.push('/connexion');
    else router.replace(estStaff(profil) ? '/(staff)/scanner' : '/(membre)/carte');
  };

  return (
    <Ecran>
      <View style={{ paddingVertical: 32 }}>
        <Pastille texte="Salle de sport" couleur={couleurs.accent} />
        <Text style={[styles.titre, { fontSize: 40, marginTop: 12 }]}>{reglages.nom_salle}</Text>
        <Text style={[styles.texte, { fontSize: 20, color: couleurs.discret, marginTop: 6 }]}>{reglages.slogan}</Text>
        <Bouton titre={session ? 'Mon espace' : 'Se connecter / S’inscrire'} onPress={ouvrirEspace} />
        <Bouton
          titre="Nous écrire sur WhatsApp"
          variante="contour"
          onPress={() => Linking.openURL(`https://wa.me/${reglages.whatsapp}`)}
        />
      </View>

      {!isConfigured && (
        <Carte style={{ borderColor: couleurs.alerte }}>
          <T style={{ color: couleurs.alerte, fontWeight: '700' }}>Mode démo</T>
          <Discret>Renseignez EXPO_PUBLIC_SUPABASE_URL et EXPO_PUBLIC_SUPABASE_ANON_KEY dans .env pour charger les vraies données.</Discret>
        </Carte>
      )}

      <Text style={styles.sousTitre}>Nos formules</Text>
      {formules.length === 0 && <Discret>Les formules s’afficheront ici.</Discret>}
      {formules.map((f) => (
        <Carte key={f.id}>
          <View style={styles.ligne}>
            <T style={{ fontSize: 17, fontWeight: '700' }}>{f.nom}</T>
            <T style={{ color: couleurs.accent, fontWeight: '800' }}>{fcfa(f.prix)}</T>
          </View>
          {f.description ? <Discret>{f.description}</Discret> : null}
        </Carte>
      ))}

      <Text style={styles.sousTitre}>Prochains cours</Text>
      {cours.length === 0 && <Discret>Le planning s’affichera ici.</Discret>}
      {cours.map((c) => (
        <Carte key={c.id}>
          <View style={styles.ligne}>
            <View style={{ flex: 1 }}>
              <T style={{ fontWeight: '700' }}>{c.titre}</T>
              <Discret>
                {jour(c.debut)} · {heure(c.debut)} · {c.coach ?? 'Coach'}
              </Discret>
            </View>
            <Pastille
              texte={c.places_restantes > 0 ? `${c.places_restantes} places` : 'Complet'}
              couleur={c.places_restantes > 0 ? couleurs.ok : couleurs.erreur}
            />
          </View>
        </Carte>
      ))}

      <Text style={styles.sousTitre}>Horaires</Text>
      <Carte>
        {reglages.horaires.map((h) => (
          <T key={h}>{h}</T>
        ))}
        {reglages.adresse ? <Discret>{reglages.adresse}</Discret> : null}
      </Carte>
    </Ecran>
  );
}
