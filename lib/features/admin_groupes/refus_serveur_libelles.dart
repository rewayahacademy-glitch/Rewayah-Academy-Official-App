/// C1 (02/11/2026, UX-019) : la phrase d'un echec venu du serveur dans les
/// feuilles de la page des classes (ajouter ou retirer un eleve, cloturer,
/// changer le seuil).
///
/// Avant, l'ecran montrait le texte brut de l'exception (« cet eleve
/// appartient deja a un groupe actif, code: P0001, details: Bad Request ») :
/// mot interne, code technique, sans accents, en francais meme dans
/// l'interface arabe. Desormais : une phrase par refus connu, qui dit quoi
/// faire (K-59) ; une phrase generique pour un refus inconnu ; jamais un
/// code, jamais le texte SQL.
library;

import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../core/admin/creneaux_classe.dart'
    show CreneauRefuse, MotifRefusCreneau;
import '../../core/i18n/strings.g.dart';

/// Les debuts des messages leves par `ajouter_eleve_groupe`,
/// `retirer_eleve_groupe` et `cloturer_groupe` (0019, 0067,
/// 20261024150000), avec leur phrase. Compares sans casse ; le prefixe
/// suffit.
List<(String, String Function())> get _refusConnus {
  final c1 = t.admin.groupes.c1;
  return <(String, String Function())>[
    ('cet eleve appartient deja a un groupe actif', () => c1.eleveDejaEnClasse),
    ('cet eleve n\'existe pas', () => c1.eleveInvalide),
    // AUDIT-FAMILLE-8 (22/11/2026) : freres et soeurs en classes differentes.
    ('deux enfants du meme foyer', () => c1.fratrieMemeClasse),
    // GESTION-ELEVES V1-S-PLACEMENT (29/11/2026) : refus de private.ge_placement_refus, rendus par
    // ajouter_eleve_groupe sous la forme « placement refuse : <code> ». Les autres codes gardent la phrase generique.
    ('placement refuse : photo_manquante', () => c1.photoManquante),
    ('placement refuse : genre_classe_a_regler', () => c1.genreClasseARegler),
    ('placement refuse : genre_eleve_inconnu', () => c1.genreEleveInconnu),
    ('placement refuse : mixite_enfants_fermee', () => c1.mixiteEnfantsFermee),
    // MIX-S1 (30/11/2026) : la mixite des enfants s'arrete a 13 ans.
    (
      'placement refuse : mixite_enfants_tranche',
      () => c1.mixiteEnfantsTranche,
    ),
    ('cet eleve n\'est pas membre actif', () => c1.eleveNonMembre),
    ('groupe introuvable ou deja cloture', () => c1.classeDejaClose),
    ('un motif est requis', () => c1.motifManquant),
    ('ajout d\'un eleve a un groupe reserve', () => c1.reservee),
    ('retrait d\'un eleve d\'un groupe reserve', () => c1.reservee),
    ('cloture de groupe reservee', () => c1.reservee),
  ];
}

/// La phrase de l'echec [erreur], a poser apres « L'ajout n'a pas abouti : ».
/// Un refus du serveur connu a sa phrase ; un refus inconnu, la phrase
/// generique ; toute autre erreur (reseau, delai) dit que le serveur n'a pas
/// repondu. Jamais le texte de l'exception.
String phraseEchecServeurClasse(Object erreur) {
  final c1 = t.admin.groupes.c1;
  if (erreur is CreneauRefuse &&
      erreur.motif == MotifRefusCreneau.rechargerApplication) {
    // Posee apres « ... n'a pas abouti : » : la phrase de la feuille des
    // creneaux, sans sa majuscule.
    final String phrase = t.admin.groupes.reglagesClasse.refusRecharger;
    return phrase.substring(0, 1).toLowerCase() + phrase.substring(1);
  }
  if (erreur is PostgrestException) {
    if (erreur.code == '42501') return c1.reservee;
    final String m = erreur.message.trim().toLowerCase();
    for (final (String prefixe, String Function() phrase) in _refusConnus) {
      if (m.startsWith(prefixe)) return phrase();
    }
    return c1.refusInconnu;
  }
  return c1.connexion;
}
