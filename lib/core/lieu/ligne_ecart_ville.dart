// H20 (directeur, 18/12/2026 : « [un candidat] que je pense Gambien mais le
// systeme lit son pays "Costa-Rica" ») : la ligne de l'accueil (candidat,
// enseignant) qui dit l'ecart entre la ville et le pays declare.
//
// Regarder n'ecrit jamais (regle 3) : la ligne ne corrige rien a la place de la
// personne. Deux gestes, chacun avec son verbe : « Corriger ma ville » ouvre la
// page de la ville et revient ici ; « Oui, c'est ma ville » ecrit la reponse
// sur le lieu, avec la date (regle 4). La ligne disparait quand la ville et le
// pays s'accordent ou quand la personne a repondu ; une reponse donnee n'est
// jamais redemandee. Une famille n'a aucun pays declare : rien ne s'affiche.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../i18n/pays_iso.dart';
import '../i18n/strings.g.dart';
import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';
import '../widgets/action_principale.dart';
import '../widgets/lien_fleche.dart';
import 'ville_pays.dart';

/// Le nom de la ville de l'ecart dans la langue de l'interface.
String nomDeLaVilleEcart(EcartVillePays e) =>
    LocaleSettings.currentLocale == AppLocale.ar && e.villeAr != null
    ? e.villeAr!
    : (e.ville ?? '');

/// La ligne de l'ecart, sur l'accueil de la personne.
class LigneEcartVille extends ConsumerStatefulWidget {
  /// Cree la ligne ; [onCorriger] ouvre la page de la ville et se termine au
  /// retour.
  const LigneEcartVille({required this.onCorriger, super.key});

  /// Ouvre la page de la ville ; la ligne se relit au retour.
  final Future<void> Function() onCorriger;

  /// Cle de la ligne.
  static const Key cle = ValueKey<String>('ligne-ecart-ville');

  /// Cle de « Corriger ma ville » (ou « Choisir ma ville »).
  static const Key cleCorriger = ValueKey<String>('ligne-ecart-corriger');

  /// Cle de « Oui, c'est ma ville ».
  static const Key cleOui = ValueKey<String>('ligne-ecart-oui');

  /// Cle du message d'echec.
  static const Key cleEchec = ValueKey<String>('ligne-ecart-echec');

  @override
  ConsumerState<LigneEcartVille> createState() => _EtatLigneEcartVille();
}

class _EtatLigneEcartVille extends ConsumerState<LigneEcartVille> {
  bool _enCours = false;
  bool _echec = false;

  Future<void> _corriger() async {
    await widget.onCorriger();
    if (!mounted) return;
    ref.invalidate(monEcartVillePaysProvider);
  }

  Future<void> _oui(EcartVillePays e) async {
    final int? ville = e.villeId;
    if (_enCours || ville == null) return;
    setState(() {
      _enCours = true;
      _echec = false;
    });
    try {
      await ref
          .read(portVillePaysProvider)
          .confirmer(ville, paysDeclare: e.paysDeclare);
      if (!mounted) return;
      // La verite est sur le lieu : la ligne se relit, et disparait.
      ref.invalidate(monEcartVillePaysProvider);
      await ref.read(monEcartVillePaysProvider.future);
      if (!mounted) return;
      setState(() => _enCours = false);
    } on Object {
      if (!mounted) return;
      setState(() {
        _enCours = false;
        _echec = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final EcartVillePays? e = ref.watch(monEcartVillePaysProvider).value;
    final String? declare = e?.paysDeclare;
    final String? pays = e?.paysVille;
    if (e == null || !e.aCorriger || declare == null || pays == null) {
      return const SizedBox.shrink();
    }
    final h = t.lieu;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final bool parLaVille = e.parLaVille && e.villeId != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        key: LigneEcartVille.cle,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            parLaVille
                ? h.ecartLigne(
                    ville: nomDeLaVilleEcart(e),
                    paysVille: nomDuPays(pays),
                    paysDeclare: nomDuPays(declare),
                  )
                : h.ecartLigneFuseau(
                    paysVille: nomDuPays(pays),
                    paysDeclare: nomDuPays(declare),
                  ),
            style: textes.bodyMedium,
          ),
          if (_echec) ...<Widget>[
            Ecart.vSm,
            Semantics(
              liveRegion: true,
              child: Text(
                h.echec,
                key: LigneEcartVille.cleEchec,
                style: palette.inkAlert.applyTo(
                  textes.bodyMedium ?? const TextStyle(),
                ),
              ),
            ),
          ],
          Ecart.vXs,
          // Les deux gestes sur une ligne, au bord de debut, alignes sur la
          // phrase : corriger (une page s'ouvre), ou repondre « oui » sur place.
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              LienFleche(
                key: LigneEcartVille.cleCorriger,
                libelle: parLaVille ? h.ecartCorriger : h.ecartChoisir,
                alignerEnDebut: true,
                onPress: _enCours ? null : () => unawaited(_corriger()),
              ),
              if (parLaVille)
                ActionPrincipale(
                  key: LigneEcartVille.cleOui,
                  libelle: h.ecartOui,
                  niveau: NiveauAction.tertiaire,
                  pleineLargeur: false,
                  enCours: _enCours,
                  onPress: () => unawaited(_oui(e)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
