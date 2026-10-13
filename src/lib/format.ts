export const fcfa = (n: number) => `${n.toLocaleString('fr-FR')} FCFA`;

export const dateCourte = (iso: string) =>
  new Date(iso).toLocaleDateString('fr-FR', { day: 'numeric', month: 'long', year: 'numeric' });

export const jourHeure = (iso: string) =>
  new Date(iso).toLocaleString('fr-FR', { weekday: 'long', day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit' });

export const heure = (iso: string) =>
  new Date(iso).toLocaleTimeString('fr-FR', { hour: '2-digit', minute: '2-digit' });

export const jour = (iso: string) =>
  new Date(iso).toLocaleDateString('fr-FR', { weekday: 'long', day: 'numeric', month: 'long' });

// Nombre de jours restants jusqu'à une date (incluse), 0 si dépassée
export function joursRestants(fin: string | null): number {
  if (!fin) return 0;
  const aujourdhui = new Date();
  aujourdhui.setHours(0, 0, 0, 0);
  const f = new Date(`${fin}T00:00:00`);
  return Math.max(0, Math.round((f.getTime() - aujourdhui.getTime()) / 86_400_000) + 1);
}

export const moyens: Record<string, string> = {
  especes: 'Espèces',
  wave: 'Wave',
  orange_money: 'Orange Money',
  carte: 'Carte',
};
