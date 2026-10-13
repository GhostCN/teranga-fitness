// Configuration Supabase, fournie au lancement :
//   fvm flutter run --dart-define-from-file=env.json
import 'package:supabase_flutter/supabase_flutter.dart';

const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabaseKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

// Sans configuration, l'application démarre en mode démo (vitrine seule)
const estConfigure = supabaseUrl != '' && supabaseKey != '';

SupabaseClient get sb => Supabase.instance.client;

String messageErreur(Object e) {
  if (e is PostgrestException) {
    if (e.code == '23505' && e.message.contains('telephone')) return 'Ce numéro est déjà utilisé par un autre compte';
    return e.message;
  }
  if (e is AuthException) {
    return switch (e.message) {
      'Invalid login credentials' => 'E-mail ou mot de passe incorrect',
      'User already registered' => 'Un compte existe déjà avec cet e-mail',
      // Le numéro de téléphone est unique : l'inscription échoue côté base
      'Database error saving new user' => 'Ce numéro de téléphone est déjà associé à un compte',
      _ => e.message,
    };
  }
  return 'Une erreur est survenue';
}
