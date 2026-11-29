/// VT-D, VT-11 : « Publier ce créneau » sur un regroupement repris par au
/// moins deux familles.
///
/// Rien de nouveau côté serveur : les deux fonctions de la direction qui
/// existent déjà, `creer_offre_horaire` puis `publier_offre_horaire`
/// ([PortOffresAdmin]). Le serveur refuse un créneau déjà proposé (doublon),
/// un nombre de jours hors règle, un fuseau inconnu : sa phrase est dite telle
/// quelle. Si la création réussit et pas la publication, l'écran le dit : le
/// créneau existe en brouillon dans Offres.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/offres/port_offres_admin.dart';
import '../../core/offres/port_regroupements_admin.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import 'regroupements_libelles.dart';

/// Le créneau d'un regroupement peut-il être publié tel quel ? Au moins deux
/// familles, aucune classe déjà créée, et une seule heure pour tous les jours
/// (une offre n'a qu'une heure). Le reste est la règle du serveur.
bool peutPublierCreneau(RegroupementDemandes g) =>
    g.classe == null &&
    !g.aCompleter &&
    g.nombreEleves >= 2 &&
    g.heuresToutesEgales &&
    g.occurrences.first.minute == 0;

/// La feuille de publication.
class FeuillePublierCreneau extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuillePublierCreneau({required this.regroupement, super.key});

  /// Le regroupement dont on publie le créneau.
  final RegroupementDemandes regroupement;

  /// La cle du bouton de publication.
  static const Key clePublier = ValueKey<String>('publier-creneau-action');

  /// Ouvre la feuille.
  static Future<void> ouvrir(BuildContext context, RegroupementDemandes g) =>
      AppBottomSheet.ouvrir<void>(
        context,
        titre: t.ge.vitrine.publier.titre,
        constructeur: (BuildContext _) =>
            FeuillePublierCreneau(regroupement: g),
      );

  @override
  ConsumerState<FeuillePublierCreneau> createState() => _PublierEtat();
}

class _PublierEtat extends ConsumerState<FeuillePublierCreneau> {
  bool _enCours = false;
  String? _retour;
  bool _erreur = false;
  bool _fait = false;

  Future<void> _publier() async {
    final k = t.ge.vitrine.publier;
    final RegroupementDemandes g = widget.regroupement;
    final PortOffresAdmin port = ref.read(portOffresAdminProvider);
    setState(() {
      _enCours = true;
      _retour = null;
    });
    String? offre;
    try {
      offre = await port.creer(
        typePublic: g.public.valeurSql,
        langueCode: g.langueCode,
        fuseauIana: g.fuseau,
        jours: g.jours,
        heureLocale: g.occurrences.first.heure,
      );
      await port.publier(offre);
      ref.invalidate(offresAdminProvider);
      if (mounted) {
        setState(() {
          _retour = k.fait;
          _erreur = false;
          _fait = true;
        });
      }
    } on OffreAdminRefusee catch (e) {
      if (mounted) {
        setState(() {
          // Le serveur dit « deja » dans sa phrase : on la garde ; un
          // brouillon cree dont la publication echoue est dit a part.
          _retour = offre != null
              ? k.creeSansPublier
              : k.refus(message: e.message);
          _erreur = true;
        });
      }
    } on Object {
      if (mounted) {
        setState(() {
          _retour = offre != null ? k.creeSansPublier : k.nonConfirme;
          _erreur = true;
        });
      }
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = t.ge.vitrine.publier;
    final RegroupementDemandes g = widget.regroupement;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          k.phrase(n: '${g.nombreEleves}', creneau: libelleCreneau(g)),
          style: textes.bodyMedium,
        ),
        if (_retour case final String r) ...<Widget>[
          Ecart.vMd,
          Semantics(
            liveRegion: true,
            child: Text(
              r,
              key: const ValueKey<String>('publier-creneau-retour'),
              style: (_erreur ? palette.inkAlert : palette.inkStrong).applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          ),
        ],
        if (!_fait) ...<Widget>[
          Ecart.vLg,
          ActionPrincipale(
            key: FeuillePublierCreneau.clePublier,
            libelle: k.confirmer,
            enCours: _enCours,
            onPress: _enCours ? null : () => unawaited(_publier()),
          ),
        ],
      ],
    );
  }
}
