/// La carte « Messages de l'académie sur `prénom` », en tete de l'Historique du
/// tuteur pour l'enfant choisi, et « Messages de l'académie » dans le Suivi de
/// l'eleve adulte.
///
/// Ce que la direction a transmis apres le signalement d'un enseignant : le
/// message ecrit pour la famille, sa nature et sa date, jamais la note interne
/// (le modele ne la porte pas), jamais la securite d'un enfant (le serveur
/// l'exclut). La carte n'est posee que s'il y a au moins un message ; jamais en
/// Interface guidee (le resume est ecrit pour la famille, pas pour l'enfant) ;
/// jamais sans port. Une lecture en echec le dit, avec « Reessayer » (K-59) ;
/// pendant la lecture, rien ne bouge la page. Trois messages a la fois, avec le
/// pied des listes : l'Historique ne s'allonge pas message apres message.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/gestion_eleves/page_curseur.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/suivi/port_messages_academie.dart';
import '../../core/tc_parcours/libelles_parcours.dart';
import '../../core/tc_parcours/student_concern.dart';
import '../../core/theme/app_metriques.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/carte_lignes.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/liste_par_pages.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/setting_row.dart';
import '../../core/widgets/skeleton.dart';
import 'filtres_historique.dart' show dateLongueHistorique;

/// La carte, ou rien.
class CarteMessagesAcademie extends ConsumerWidget {
  /// Cree la carte pour [eleveId] et [prenom] (le tuteur, l'enfant choisi),
  /// ou, sans eux, pour l'eleve adulte qui lit ses propres messages.
  const CarteMessagesAcademie({this.eleveId, this.prenom, super.key});

  /// L'eleve concerne ; nul : les messages de la personne connectee.
  final String? eleveId;

  /// Le prenom de l'enfant, ou nul quand l'eleve lit pour lui-meme.
  final String? prenom;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Interface guidee : jamais de carte, quel que soit le compte.
    if (AppMetriques.of(context).estEnfant) return const SizedBox.shrink();
    final m = t.d1ter.messages;
    final TextTheme textes = Theme.of(context).textTheme;
    final AsyncValue<PageCurseur<ResumeFamilleSignalement>> lecture = ref.watch(
      messagesAcademieProvider((eleveId: eleveId, curseur: null)),
    );
    if (lecture.hasError && !lecture.hasValue) {
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.xl),
        child: EtatSysteme(
          key: const ValueKey<String>('messages-academie-erreur'),
          nature: NatureEtat.echecServeur,
          phrase: m.erreur,
          onAction: () => ref.invalidate(messagesAcademieProvider),
        ),
      );
    }
    final PageCurseur<ResumeFamilleSignalement>? premiere = lecture.value;
    // Le total du serveur decide : un message que l'appareil ne sait pas lire ne
    // fait pas disparaitre la carte.
    if (premiere == null || premiere.total == 0) {
      return const SizedBox.shrink();
    }
    final String? p = prenom;
    return Padding(
      key: const ValueKey<String>('messages-academie'),
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: ListeParPages<PageCurseur<ResumeFamilleSignalement>>(
        // Un enfant, ses pages.
        key: ValueKey<String>('messages-academie-$eleveId'),
        lecture: (String? curseur) =>
            messagesAcademieProvider((eleveId: eleveId, curseur: curseur)),
        tete: (PageCurseur<ResumeFamilleSignalement>? lue) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              SectionHeader(
                titre: p == null ? m.titreSoi : m.titre(prenom: p),
                compteur: (lue ?? premiere).total,
              ),
              Ecart.vXs,
              TexteSansCoupure(
                p == null ? m.introSoi : m.intro(prenom: p),
                style: textes.bodyMedium,
              ),
            ],
          ),
        ),
        titreEchec: m.echec,
        squelette: const Skeleton.liste(lignes: 3),
        vide: EtatSysteme(
          nature: NatureEtat.echecServeur,
          titre: m.echec,
          phrase: '',
        ),
        construire: (PageCurseur<ResumeFamilleSignalement> page) => CarteLignes(
          lignes: <Widget>[
            for (final ResumeFamilleSignalement r in page.lignes)
              SettingRow(
                key: ValueKey<String>('message-academie-${r.concernId}'),
                title: libelleCategorieSignalement(r.categorie),
                description: <String>[
                  if (r.transmisLeUtc case final DateTime le)
                    m.transmisLe(date: dateLongueHistorique(le.toLocal())),
                  r.message,
                ].join('\n'),
              ),
          ],
        ),
      ),
    );
  }
}
