import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/appairage/service_appairage.dart';
import '../../../core/domain/enums.dart';
import '../../../core/fluidite/bascule_anticipee.dart';
import '../../../core/foyer/selection_eleve.dart';
import '../../../core/i18n/elision.dart';
import '../../../core/i18n/strings.g.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/reseau/service_reseau.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/groupe_reglages.dart';
import '../fiche_eleve_page.dart';

/// La camera en cours d'un profil eleve (`/tuteur/foyer/:eleveId/camera`).
///
/// Rendu des lignes a interrupteur de l'Apparence haute fidelite (« Confort
/// visuel », manifeste visuel section 2) : titre, legende qui dit la
/// consequence avec le prenom, interrupteur. La valeur est
/// `student_profiles.camera_policy`, lue par le serveur a chaque entree en
/// seance (`autoriser_jeton_video`, `0033_tc_vues_rpc.sql:1723-1730`) : le
/// changement compte donc a la prochaine entree, et l'ecran le dit.
///
/// **Distinct de la permission camera de l'appareil** (celle que le scanner
/// de QR code demande, lot D) : l'ecran le dit aussi.
///
/// H11-SUITE (directeur, 18/12/2026 : « tout geste courant se voit tout de
/// suite ») : l'interrupteur et sa legende changent au toucher
/// (`BasculeAnticipee`) ; l'ecriture part ensuite. Si le serveur ne la
/// confirme pas, l'interrupteur revient a la valeur d'avant et l'avis en haut
/// de l'ecran dit la cause vraie. La relecture du foyer fait foi.
class CameraElevePage extends StatelessWidget {
  /// Cree la page.
  const CameraElevePage({required this.eleveId, super.key});

  /// L'eleve concerne.
  final String eleveId;

  /// L'interrupteur.
  static const Key interrupteurKey = Key('ficheEleve.camera.interrupteur');

  /// La phrase hors ligne.
  static const Key horsLigneKey = Key('ficheEleve.camera.horsLigne');

  @override
  Widget build(BuildContext context) {
    return PageFiche(
      eleveId: eleveId,
      titre: t.ficheEleve.camera.titre,
      onRetour: retourVersFiche(context, eleveId),
      construire: (BuildContext context, ProfilEleveFoyer profil) =>
          _ReglageCamera(profil: profil),
    );
  }
}

class _ReglageCamera extends ConsumerWidget {
  const _ReglageCamera({required this.profil});

  final ProfilEleveFoyer profil;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final bool autorisee = profil.camera == CameraPolicy.allowed;
    // Hors ligne, l'ecriture ne peut pas aboutir : l'interrupteur ne se
    // presse plus et une phrase dit pourquoi (comme l'editeur de photo).
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    final ServiceAppairage service = ref.read(serviceAppairageProvider);
    final String eleveId = profil.eleveId;
    final ProviderContainer conteneur = ProviderScope.containerOf(
      context,
      listen: false,
    );

    return ColonnesFiche(
      principal: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          BasculeAnticipee(
            valeur: autorisee,
            actif: !horsLigne,
            ecrire: (bool autoriser) => service.majReglages(
              eleveId: eleveId,
              camera: autoriser ? CameraPolicy.allowed : CameraPolicy.forbidden,
            ),
            siConfirme: () => conteneur.invalidate(elevesDuFoyerProvider),
            construire:
                (BuildContext _, bool affichee, ValueChanged<bool>? basculer) =>
                    GroupeReglages(
                      lignes: <LigneRubrique>[
                        LigneRubrique(
                          icone: AppIcons.camera,
                          libelle: t.ficheEleve.camera.ligne,
                          legende: affichee
                              ? t.ficheEleve.camera.autorisee(
                                  prenom: profil.prenom,
                                )
                              : t.ficheEleve.camera.interdite(
                                  prenom: profil.prenom,
                                ),
                          controle: Switch.adaptive(
                            key: CameraElevePage.interrupteurKey,
                            value: affichee,
                            onChanged: basculer,
                          ),
                        ),
                      ],
                    ),
          ),
          if (horsLigne) ...<Widget>[
            Ecart.vMd,
            Text(
              key: CameraElevePage.horsLigneKey,
              t.ficheEleve.camera.horsLigne,
              style: palette.inkMuted.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          ],
        ],
      ),
      annexe: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          NoteFiche(
            t.ficheEleve.camera.application(dePrenom: deDevant(profil.prenom)),
          ),
          NoteFiche(t.ficheEleve.camera.distincte),
        ],
      ),
    );
  }
}
