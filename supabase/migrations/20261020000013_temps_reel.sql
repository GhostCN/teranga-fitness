-- Mises à jour en direct dans l'app (Supabase Realtime) : un changement sur ces tables
-- est envoyé aux applications connectées, qui rechargent les écrans concernés.
-- Chaque utilisateur ne reçoit que les lignes qu'il a le droit de lire (RLS).
alter publication supabase_realtime add table
  public.passages,
  public.abonnements,
  public.demandes_formule,
  public.cours,
  public.reservations,
  public.profiles,
  public.formules,
  public.settings;
