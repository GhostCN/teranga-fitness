// Configuration Supabase, fournie au lancement :
//   fvm flutter run --dart-define-from-file=env.json
import 'package:supabase_flutter/supabase_flutter.dart';

const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabaseKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

// Sans configuration, l'application démarre en mode démo (vitrine seule)
const estConfigure = supabaseUrl != '' && supabaseKey != '';

SupabaseClient get sb => Supabase.instance.client;

String messageErreur(Object e) {
  if (e is PostgrestException) return e.message;
  if (e is AuthException) {
    return switch (e.message) {
      'Invalid login credentials' => 'E-mail ou mot de passe incorrect',
      'User already registered' => 'Un compte existe déjà avec cet e-mail',
      _ => e.message,
    };
  }
  return 'Une erreur est survenue';
}
