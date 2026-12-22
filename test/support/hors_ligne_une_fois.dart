import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/icons/app_icons.dart';
import 'package:rewayah_academy/core/reseau/etat_sans_donnees.dart';
import 'package:rewayah_academy/core/widgets/etat_systeme.dart';
import 'package:rewayah_academy/core/widgets/halo_compte.dart';

/// Hors ligne se dit une seule fois : le bandeau de `PageShell` est LE signal ;
/// aucun autre texte affiche ne redit « hors ligne », « pas de reseau » ni «
/// pas de connexion ».

/// Ce qui dit l'absence de reseau, sous toutes les formes rencontrees dans le
/// catalogue. Partage avec la garde du catalogue
/// (`test/core/reseau/etat_sans_donnees_test.dart`).
///
/// Reste permise la forme que `03` donne en exemple : ce qui ne peut pas se
/// faire et quand ce sera possible (« quand la connexion reviendra », « des le
/// retour du reseau »).
final RegExp motifHorsLigne = RegExp(
  r'hors ligne|hors-ligne|pas de réseau|sans réseau|pas de connexion|'
  r'sans connexion|connexion (est |a été )?(interrompue|perdue|coupée)|'
  r'réseau (est |a été )?(coupé|perdu)|vous êtes déconnecté|'
  r'(demande|nécessite|exige) une connexion|'
  r'vérifi(ez|e|er) (votre |ta |la )?(connexion|réseau)|'
  r'(connexion|réseau) impossible|'
  r'(connexion|réseau) ne (marche|fonctionne|revient) (pas|plus)|'
  r'(à cause|en raison) (de la connexion|du réseau|d.une coupure)|'
  r'coupure (de|du) (la )?(connexion|réseau)|'
  r'(connexion|réseau) ou (le |un |du |d.un )?(serveur|service)|'
  r'(connexion|réseau) (est |semble )?(instable|faible|lente?|mauvaise|'
  r'fragile|perturbée|défaillante)|(mauvaise|faible) (connexion|réseau)|'
  r'(problème|souci|incident|panne) (de connexion|de réseau|du réseau)|'
  r'besoin d.(internet|une connexion|un réseau)|reconnectez cet appareil',
  caseSensitive: false,
);

bool _ditHorsLigne(String texte) => motifHorsLigne.hasMatch(texte);

/// Ce qui affirme une cause cote service sur une lecture ou un envoi reste sans
/// reponse : « le serveur n'a pas repondu », « la salle n'a pas repondu », «
/// Service indisponible », « momentanement indisponible ». Hors ligne, c'est
/// l'appareil qui n'a rien envoye : la cause affirmee est inexacte. Le texte
/// dit ce qui n'a pas abouti et la cause probable sans l'affirmer, en une seule
/// formulation (« il est possible que la demande ne soit pas parvenue jusqu'a
/// Rewayah »).
///
/// Les synonymes de l'indisponibilite temporaire en sont aussi : « … n'est pas
/// disponible pour le moment », « … est indisponible pour l'instant », « Non
/// disponible pour le moment ».
///
/// Ne sont pas des causes affirmees : l'effet dit tel quel (« Roster
/// indisponible », « Information indisponible »). Une fonction fermee par le
/// serveur, fait connu (« La validation est indisponible pour le moment »,
/// `CapaciteIndisponible`), est permise nommement par la garde du catalogue,
/// cle par cle, jamais par le motif.
final RegExp motifCauseAffirmee = RegExp(
  r'n.a pas répondu|n.a pas pu répondre|ne répond (pas|plus)|'
  r'(service|serveur|bibliothèque|plateforme|salle) (est |semble )?'
  r'(momentanément |temporairement )?indisponible|'
  r'(momentanément|temporairement) indisponible|'
  r'(indisponible|(pas|non) disponible)s? pour (le moment|l.instant)',
  caseSensitive: false,
);

/// La formulation unique de la cause probable.
final RegExp formulationCauseProbable = RegExp(
  r'il est possible qu(.il|.elle|e la demande) ne soit pas parvenue? '
  r'jusqu.à Rewayah',
  caseSensitive: false,
);

/// Les textes affiches qui affirment une cause cote service.
Finder causesAffirmees() => find.byWidgetPredicate(
  (Widget w) =>
      w is Text &&
      motifCauseAffirmee.hasMatch(w.data ?? w.textSpan?.toPlainText() ?? ''),
  description: 'texte qui affirme une cause cote service',
);

/// Les textes affiches qui disent l'absence de reseau, bandeau compris.
Finder signauxHorsLigne() => find.byWidgetPredicate(
  (Widget w) =>
      w is Text && _ditHorsLigne(w.data ?? w.textSpan?.toPlainText() ?? ''),
  description: 'texte qui dit « hors ligne »',
);

/// Les icones « wifi barre » affichees, celle du bandeau comprise : une seconde
/// icone a cote du bandeau est un second signal.
Finder iconesHorsLigne() => find.byElementPredicate((Element e) {
  final Widget w = e.widget;
  if (w is! Icon || w.icon?.codePoint != AppIcons.horsLigne.repos.codePoint) {
    return false;
  }
  // La pastille du cercle Compte porte cette icone pendant la coupure ; ce
  // n'est pas un second bandeau.
  bool dansPastille = false;
  e.visitAncestorElements((Element a) {
    if (a.widget.key == HaloCompte.pastilleReglagesKey) {
      dansPastille = true;
      return false;
    }
    return true;
  });
  return !dansPastille;
}, description: 'icone « hors ligne » hors du cercle Compte');

/// Le bandeau de l'appareil ne prend plus aucune place ; la coupure se dit par
/// l'avis flottant de la racine (`BandeauAvisEphemere`) et par l'icone du
/// cercle Compte, absents d'une page montee seule. La page ne dit donc
/// l'absence de reseau ni en mots ni en icone, que [bandeau] soit vrai ou non
/// (le parametre garde la signature des appelants).
void expectHorsLigneUneFois({bool bandeau = true}) {
  expect(find.text(t.reseau.horsLigne), findsNothing);
  expect(signauxHorsLigne(), findsNothing);
  // Monte dans la coquille, l'icone du cercle Compte dit la coupure : un
  // seul signal, jamais deux ; la page elle-meme n'en ajoute aucun.
  expect(
    iconesHorsLigne().evaluate().length,
    lessThanOrEqualTo(bandeau ? 1 : 0),
  );
  // La phrase par defaut d'un etat hors ligne (« Verifiez votre connexion... »)
  // redit le bandeau sans contenir les mots du motif : elle ne s'affiche
  // jamais.
  expect(phraseHorsLigneParDefaut(), findsNothing);
}

/// La phrase par defaut de [NatureEtat.horsLigne], qui redit le bandeau.
Finder phraseHorsLigneParDefaut() =>
    find.text(EtatSysteme.textesPar(NatureEtat.horsLigne).phrase);

/// Le bloc « rien a afficher » dit [quoi], et rien d'autre ne le double.
void expectSansDonnees(String quoi, {bool bandeau = true}) {
  expectHorsLigneUneFois(bandeau: bandeau);
  expect(find.byType(EtatSansDonnees), findsOneWidget);
  expect(find.text(quoi), findsOneWidget);
}

/// Hors ligne avec donnees : le bandeau seul, aucun bloc, aucun echec.
void expectAvecDonnees() {
  expectHorsLigneUneFois();
  expect(find.byType(EtatSansDonnees), findsNothing);
  expect(
    find.byWidgetPredicate(
      (Widget w) => w is EtatSysteme && w.nature == NatureEtat.echecServeur,
    ),
    findsNothing,
  );
}
