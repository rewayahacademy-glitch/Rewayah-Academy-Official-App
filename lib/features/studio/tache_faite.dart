import 'package:flutter/material.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/studio/modeles_studio.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import 'aides_studio.dart';
import 'libelles_studio.dart';
import 'portes_objectif.dart';
import 'tache_page.dart';

/// « C'est fait » : ce qui a ete decide, le compte du jour, la suite.
class TacheFaite extends StatelessWidget {
  /// Cree la fin d'une tache.
  const TacheFaite({
    required this.studio,
    required this.nom,
    required this.reponse,
    required this.suivante,
    required this.onSuivante,
    required this.onArreter,
    super.key,
  });

  /// Ou en est la personne, cette reponse comprise.
  final MonStudio studio;

  /// Le candidat.
  final String nom;

  /// Ce qui vient d'etre decide.
  final ReponseStudio reponse;

  /// La tache suivante, ou `null`.
  final TacheStudio? suivante;

  /// Ouvre la tache suivante.
  final void Function(TacheStudio) onSuivante;

  /// Revient a l'accueil du Studio.
  final VoidCallback onArreter;

  @override
  Widget build(BuildContext context) {
    final f = t.studio.fait;
    final TextTheme textes = Theme.of(context).textTheme;
    final int? but = studio.objectif?.jour;
    final int jour = studio.fait.jour;
    final bool atteint = but != null && jour >= but;
    final TacheStudio? suite = suivante;
    final bool arreter = suite == null || atteint;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppPage.largeurFormulaire),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Ecart.vLg,
            if (but != null) ...<Widget>[
              PortesObjectif(
                fait: jour,
                objectif: but,
                centrees: true,
                libelle: f.sur(fait: jour, objectif: but),
              ),
              Ecart.vXl,
            ],
            Semantics(
              header: true,
              liveRegion: true,
              child: Text(
                atteint ? t.studio.avancement.objectifJour : f.titre,
                textAlign: TextAlign.center,
                style: textes.headlineSmall,
              ),
            ),
            Ecart.vXs,
            Text(
              libelleFait(reponse, nom),
              textAlign: TextAlign.center,
              style: textes.bodyLarge,
            ),
            Ecart.vXs,
            Text(
              but == null
                  ? f.compte(fait: jour)
                  : f.sur(fait: jour, objectif: but),
              textAlign: TextAlign.center,
              style: textes.titleSmall,
            ),
            Ecart.vXxl,
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (suite == null)
                    Text(t.studio.toutFait.phrase, style: textes.bodyLarge)
                  else if (atteint)
                    Text(f.pause, style: textes.bodyLarge)
                  else ...<Widget>[
                    TexteDiscret(f.ensuite),
                    Ecart.vXs,
                    Text(libelleTache(suite), style: textes.titleMedium),
                    if (libelleAttente(suite.depuis, DateTime.now())
                        case final String attente)
                      TexteDiscret(attente),
                  ],
                  Ecart.vLg,
                  // Un seul bouton plein : s'arreter quand l'objectif est
                  // atteint ou la file vide, sinon continuer.
                  ActionPrincipale(
                    key: arreter ? null : TacheStudioPage.cleContinuer,
                    libelle: arreter ? f.maJournee : f.continuer,
                    onPress: arreter ? onArreter : () => onSuivante(suite),
                  ),
                  if (suite != null) ...<Widget>[
                    Ecart.vSm,
                    ActionPrincipale(
                      key: arreter ? TacheStudioPage.cleContinuer : null,
                      libelle: arreter ? f.quandMeme : f.arreter,
                      niveau: NiveauAction.tertiaire,
                      onPress: arreter ? () => onSuivante(suite) : onArreter,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
