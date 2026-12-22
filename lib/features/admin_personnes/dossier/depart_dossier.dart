// Le depart d'un eleve, depuis son dossier (LG-13) : l'enregistrer a une date,
// ou l'annuler tant qu'il n'est pas reinscrit. Le serveur le savait faire
// depuis le 28/11, aucun ecran ne le proposait : un eleve parti restait dans
// les listes.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/admin/fiche_eleve_direction.dart';
import '../../../core/gestion_eleves/capacites_direction.dart';
import '../../../core/gestion_eleves/modeles_eleves_familles.dart';
import '../../../core/gestion_eleves/port_placement.dart';
import '../../../core/i18n/strings.g.dart';
import '../../../core/reseau/service_reseau.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/champ_date.dart';
import '../../../core/widgets/controle_segmente.dart';
import '../../../core/widgets/lien_fleche.dart';
import 'feuille_confirmation.dart';
import 'fournisseurs_dossier.dart';

/// « Enregistrer un départ » ou « Annuler le départ ». Rien sans la capacite,
/// ni hors ligne (un geste qui ne peut pas aboutir n'est pas propose).
class LienDepart extends ConsumerWidget {
  /// Cree le lien.
  const LienDepart({
    required this.eleveId,
    required this.prenom,
    required this.depart,
    super.key,
  });

  /// L'eleve.
  final String eleveId;

  /// Son depart enregistre, prevu ou passe ; `null` : aucun.
  final DepartEleve? depart;

  /// Son prenom.
  final String prenom;

  /// La cle du lien.
  static const Key cle = ValueKey<String>('dossier-depart');

  /// La cle de la date.
  static const Key cleDate = ValueKey<String>('dossier-depart-date');

  /// Le plus loin qu'un depart s'enregistre : trois mois, comme au serveur.
  static const int joursMax = 92;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final CapacitesDirection caps =
        ref.watch(capacitesDirectionProvider).value ??
        CapacitesDirection.aucune;
    if (!caps.a(CapaciteDirection.elevesEnregistrerDepart) ||
        (ref.watch(horsLigneProvider).value ?? false)) {
      return const SizedBox.shrink();
    }
    final k = t.ge.eleves.dossier.depart;
    return LienFleche(
      key: cle,
      libelle: depart == null ? k.enregistrer : k.annuler,
      fleche: false,
      alignerEnDebut: true,
      onPress: () => unawaited(
        depart == null ? _enregistrer(context, ref) : _annuler(context, ref),
      ),
    );
  }

  void _relire(WidgetRef ref) => ref
    ..invalidate(dossierEleveProvider(eleveId))
    ..invalidate(ficheEleveDirectionProvider(eleveId));

  Future<void> _enregistrer(BuildContext context, WidgetRef ref) async {
    final k = t.ge.eleves.dossier.depart;
    final DateTime jour = DateUtils.dateOnly(
      ref.read(horlogeFormulairesProvider)(),
    );
    final ValueNotifier<(DateTime, NatureDepart)> choix =
        ValueNotifier<(DateTime, NatureDepart)>((
          jour,
          NatureDepart.departFamille,
        ));
    await FeuilleConfirmation.ouvrir(
      context,
      titre: k.enregistrerTitre(prenom: prenom),
      phrase: k.enregistrerPhrase(prenom: prenom),
      libelleAction: k.enregistrer,
      fait: k.enregistreFait(prenom: prenom),
      details: <Widget>[
        ValueListenableBuilder<(DateTime, NatureDepart)>(
          valueListenable: choix,
          builder: (BuildContext _, (DateTime, NatureDepart) v, Widget? _) =>
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Ecart.vLg,
                  ChampDate(
                    key: cleDate,
                    libelle: k.date,
                    valeur: v.$1,
                    aujourdhui: jour,
                    dernier: jour.add(const Duration(days: joursMax)),
                    aide: k.dateAide,
                    onChoix: (DateTime d) => choix.value = (d, v.$2),
                  ),
                  Ecart.vLg,
                  ControleSegmente<NatureDepart>(
                    rectangle: true,
                    valeur: v.$2,
                    segments: <Segment<NatureDepart>>[
                      Segment<NatureDepart>(
                        valeur: NatureDepart.departFamille,
                        libelle: k.nature.famille,
                      ),
                      Segment<NatureDepart>(
                        valeur: NatureDepart.finParcours,
                        libelle: k.nature.fin,
                      ),
                      Segment<NatureDepart>(
                        valeur: NatureDepart.autre,
                        libelle: k.nature.autre,
                      ),
                    ],
                    onChange: (NatureDepart n) => choix.value = (v.$1, n),
                  ),
                ],
              ),
        ),
      ],
      onConfirmer: (String motif, String cle) async {
        final (DateTime date, NatureDepart nature) = choix.value;
        await ref
            .read(portPlacementProvider)
            .enregistrerDepart(eleveId, date, nature, motif: motif, cle: cle);
        if (context.mounted) _relire(ref);
      },
    );
    choix.dispose();
  }

  Future<void> _annuler(BuildContext context, WidgetRef ref) async {
    final k = t.ge.eleves.dossier.depart;
    await FeuilleConfirmation.ouvrir(
      context,
      titre: k.annulerTitre(prenom: prenom),
      phrase: k.annulerPhrase(prenom: prenom),
      libelleAction: k.annuler,
      fait: k.annuleFait(prenom: prenom),
      onConfirmer: (String motif, String cle) async {
        await ref
            .read(portPlacementProvider)
            .annulerDepart(eleveId, motif: motif, cle: cle);
        if (context.mounted) _relire(ref);
      },
    );
  }
}
