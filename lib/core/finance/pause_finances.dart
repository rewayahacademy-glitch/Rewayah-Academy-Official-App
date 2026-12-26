// Ce qu'un mois en pause change aux finances d'un eleve, dit de la meme facon
// au Foyer, dans la fiche Finances et dans les pages d'acces. Le serveur donne
// les mois en pause, le mois ou passe une somme deja payee et la dette
// d'avant ; rien n'est calcule ici. Pour le tuteur ou l'adulte autonome, jamais
// pour l'enfant.

import '../calendrier/libelles_calendrier.dart' show moisEnMots;
import '../i18n/jour_du_mois.dart';
import '../i18n/strings.g.dart';
import '../magasin/version_magasin.dart';
import 'finances_profil.dart';
import 'format_montant.dart';

/// « En pause du 1er janvier 2027 au 31 janvier 2027. Rien à payer pour ce mois,
/// la place est gardée. », puis ou passe la somme deja payee. `null` sans mois
/// en pause.
String? phrasePauseFinances(FinancesProfil? f) {
  final MoisEnPause? p = f?.pause;
  if (p == null) return null;
  final String du = _jour(p.debut);
  final String au = _jour(p.fin);
  final k = t.argent.pause;
  // La version des magasins ne parle jamais d'argent.
  if (VersionMagasin.active) return k.sansArgent(du: du, au: au);
  final DateTime? reporteAu = p.reporteAu;
  return <String>[
    p.unSeulMois ? k.unMois(du: du, au: au) : k.plusieursMois(du: du, au: au),
    if (reporteAu != null) k.reporte(mois: moisEnMots(reporteAu)),
  ].join(' ');
}

String _jour(DateTime d) => '${jourDuMois(d.day)} ${moisEnMots(d)}';

/// « Il reste à payer 55 $ pour un mois d'avant la pause. » : la dette ancienne,
/// a cote de « Rien à payer pour ce mois ». `null` hors pause ou sans dette.
String? phraseDetteAvantPause(FinancesProfil? f) {
  final manque = f?.manque;
  if (manque == null || f!.etat != EtatFinancier.pause) return null;
  if (VersionMagasin.active) return null;
  return t.argent.pause.dette(montant: formaterMontant(manque));
}

/// Les deux phrases a la suite, `null` quand il n'y a rien a dire.
String? messagePauseFinances(FinancesProfil? f) {
  final String message = <String?>[
    phrasePauseFinances(f),
    phraseDetteAvantPause(f),
  ].nonNulls.join(' ');
  return message.isEmpty ? null : message;
}
