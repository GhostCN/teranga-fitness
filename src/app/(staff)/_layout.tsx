import { Onglets } from '@/components/onglets';

export default function StaffLayout() {
  return (
    <Onglets
      equipe
      onglets={[
        { name: 'scanner', title: 'Accueil', icon: 'scan' },
        { name: 'membres', title: 'Membres', icon: 'people' },
        { name: 'cours', title: 'Cours', icon: 'barbell' },
      ]}
    />
  );
}
