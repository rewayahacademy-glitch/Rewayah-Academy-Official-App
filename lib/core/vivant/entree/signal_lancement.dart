// C6-CHARGEMENT, revue finale (04/12/2026, arbitrage du pilote) : l'ouverture
// HTML (`web/index.html`) ne compte une erreur levee par le code comme un
// echec du demarrage qu'une fois `runApp` appele. Avant, `main()` attend la
// supervision, la langue et `Supabase.initialize` (jusqu'a
// `AppDelais.demarrageMax`) : aucune image ne peut arriver, l'absence d'image
// ne prouve rien. [signalerLancement] previent la page juste avant `runApp`.
// Hors web : rien.
export 'signal_lancement_memoire.dart'
    if (dart.library.js_interop) 'signal_lancement_web.dart';
