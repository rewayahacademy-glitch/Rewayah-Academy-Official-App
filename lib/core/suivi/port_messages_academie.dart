/// Les messages de l'academie sur un eleve, ceux que la direction a transmis a
/// la famille (ou a l'eleve adulte) apres le signalement d'un enseignant.
///
/// Le serveur decide de tout (`concern_famille_v`, migration 20261107200000) :
/// seulement ce qui a ete transmis, le resume ecrit pour la famille et jamais
/// la note interne, jamais la securite d'un enfant, et seulement pour un tuteur
/// du foyer, son titulaire ou l'eleve adulte lui-meme ; un mineur ne lit rien.
/// L'ecran ne filtre rien de plus, sauf l'Interface guidee, ou la carte n'est
/// jamais posee.
///
/// Le modele est `ResumeFamilleSignalement` : il ne porte aucun champ capable
/// de transporter la note interne.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;

import '../gestion_eleves/page_curseur.dart';
import '../tc_parcours/student_concern.dart';

/// Le port.
abstract interface class PortMessagesAcademie {
  /// Les messages transmis sur [eleveId], du plus recent au plus ancien : la
  /// page qui suit [curseur], trois a la fois. Sans eleve : ceux de la
  /// personne connectee (l'eleve adulte), jamais ceux de ses enfants.
  Future<PageCurseur<ResumeFamilleSignalement>> page({
    String? eleveId,
    String? curseur,
  });
}

/// Le port : absent tant que `main.dart` ne le pose pas ; sans lui, la carte
/// n'est pas posee.
final Provider<PortMessagesAcademie?> portMessagesAcademieProvider =
    Provider<PortMessagesAcademie?>((Ref _) => null);

/// Une page des messages d'un eleve (nul : les siens) ; `curseur` nul : la
/// premiere.
typedef PageDeMessages = ({String? eleveId, String? curseur});

/// Les messages d'un eleve ; aucun sans port. La premiere page reste une fois
/// lue : la page qu'on rouvre la montre tout de suite. Les suivantes sont
/// oubliees des qu'elles ne sont plus montrees.
final FutureProviderFamily<
  PageCurseur<ResumeFamilleSignalement>,
  PageDeMessages
>
messagesAcademieProvider = FutureProvider.autoDispose
    .family<PageCurseur<ResumeFamilleSignalement>, PageDeMessages>((
      Ref ref,
      PageDeMessages page,
    ) {
      final PortMessagesAcademie? port = ref.watch(
        portMessagesAcademieProvider,
      );
      final Future<PageCurseur<ResumeFamilleSignalement>> lecture =
          port?.page(eleveId: page.eleveId, curseur: page.curseur) ??
          Future<PageCurseur<ResumeFamilleSignalement>>.value(
            const PageCurseur<ResumeFamilleSignalement>.vide(),
          );
      return page.curseur == null
          ? gardeeUneFoisLue(ref, messagesAcademieProvider(page), lecture)
          : lecture;
    }, retry: (int _, Object _) => null);
