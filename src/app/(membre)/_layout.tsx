import { Onglets } from '@/components/onglets';

export default function MembreLayout() {
  return (
    <Onglets
      onglets={[
        { name: 'carte', title: 'Ma carte', icon: 'qr-code' },
        { name: 'planning', title: 'Planning', icon: 'calendar' },
        { name: 'profil', title: 'Profil', icon: 'person-circle' },
      ]}
    />
  );
}
