// VIVANT (20/11/2026) : le dernier message non lu, pour la case des messages
// de l'accueil de la direction. Meme lecture que le compteur
// (`nonLusMessagesProvider` : `fils()` de la messagerie existante, jamais un
// second circuit), relue a chaque signal de la veille des messages.
//
// Sans lecture (capacite indisponible, echec) ou sans apercu : rien, la case
// garde son seul nombre.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/communications/veille_messages.dart';
import '../com_messages/entete_fil_contexte.dart' show titreFil;
import '../com_messages/non_lus_messages.dart';
import '../com_messages/port_messages_metier.dart';

/// Qui a ecrit, puis la premiere ligne de son message : la conversation non
/// lue la plus recente.
final FutureProvider<(String, String)?> dernierNonLuProvider =
    FutureProvider.autoDispose<(String, String)?>((Ref ref) async {
      ref.watch(
        etatVeilleMessagesProvider.select((EtatVeilleMessages e) => e.rang),
      );
      try {
        final PortMessagesMetier port = ref.watch(portMessagesMetierProvider);
        // PERF-C (30/11/2026) : la liste se lit par pages, de l'activite la
        // plus recente a la plus ancienne. Les fils non lus sont tous connus
        // par la lecture legere (`com_non_lus_par_objet`) ; le plus recent
        // d'entre eux est le premier rencontre : les pages se lisent jusqu'a
        // lui, puis s'arretent. Meme fil qu'avant, sans lire toute la liste.
        if (port is PortPagesFils) {
          // H7 : la lecture des non-lus du compteur de la barre, partagee
          // (une seule lecture au chargement).
          final List<NonLusFil> lus = await ref.watch(
            nonLusFilsProvider.future,
          );
          final Set<String> nonLus = <String>{
            for (final NonLusFil n in lus) n.filId,
          };
          if (nonLus.isEmpty) return null;
          ResumeFil? premier;
          void chercher(PageFils page) {
            for (final ResumeFil f in page.fils) {
              if (premier == null && estFilMetier(f) && nonLus.contains(f.id)) {
                premier = f;
              }
            }
          }

          final PageFils page = await (port as PortPagesFils).pageFils();
          chercher(page);
          await lirePagesJusqua(
            port as PortPagesFils,
            depuis: page.suivante,
            assez: () => premier != null,
            aChaquePage: chercher,
          );
          final ResumeFil? trouve = premier;
          final String? apercu = trouve?.apercu?.trim();
          if (trouve == null || apercu == null || apercu.isEmpty) return null;
          return (
            titreFil(trouve.interlocuteurs, trouve.objet.libelle),
            apercu,
          );
        }
        ResumeFil? dernier;
        for (final ResumeFil f in await port.fils()) {
          if (!estFilMetier(f) || f.attention.nonLus <= 0) continue;
          final DateTime? le = f.dernierMessageLe;
          final DateTime? leDernier = dernier?.dernierMessageLe;
          if (dernier == null ||
              (le != null && (leDernier == null || le.isAfter(leDernier)))) {
            dernier = f;
          }
        }
        final String? apercu = dernier?.apercu?.trim();
        if (dernier == null || apercu == null || apercu.isEmpty) return null;
        return (
          titreFil(dernier.interlocuteurs, dernier.objet.libelle),
          apercu,
        );
      } on Object {
        return null;
      }
    }, retry: (int retryCount, Object error) => null);
