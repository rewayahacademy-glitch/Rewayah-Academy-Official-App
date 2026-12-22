/// Les aides du Studio, rangees par tache : ce qui est ecrit dans l'application,
/// puis ce que la direction ajoute.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/marque/contact_academie.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/routes.dart';
import '../../core/studio/modeles_studio.dart';
import '../../core/studio/port_studio.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/carte_lignes.dart';
import '../../core/widgets/champ_recherche.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/setting_row.dart';
import '../../core/widgets/skeleton.dart';
import 'aides_studio.dart';

/// L'adresse publique du guide de l'enseignant, a envoyer a un candidat.
final Uri adresseGuideEnseignant = Uri.parse(
  'https://app.${ContactAcademie.site}/#${Routes.lettreEnseignants}',
);

/// Les aides du Studio.
class RessourcesStudioPage extends ConsumerStatefulWidget {
  /// Cree la page.
  const RessourcesStudioPage({super.key});

  /// Le champ de recherche (tests).
  static const Key cleRecherche = ValueKey<String>('studio-recherche');

  @override
  ConsumerState<RessourcesStudioPage> createState() => _RessourcesEtat();
}

String _simple(String texte) {
  const Map<String, String> sansAccent = <String, String>{
    'à': 'a', 'â': 'a', 'ä': 'a', 'ç': 'c', 'é': 'e', 'è': 'e', 'ê': 'e', //
    'ë': 'e', 'î': 'i', 'ï': 'i', 'ô': 'o', 'ö': 'o', 'ù': 'u', 'û': 'u',
  };
  return texte
      .toLowerCase()
      .split('')
      .map((String c) => sansAccent[c] ?? c)
      .join();
}

class _RessourcesEtat extends ConsumerState<RessourcesStudioPage> {
  final TextEditingController _recherche = TextEditingController();

  @override
  void dispose() {
    _recherche.dispose();
    super.dispose();
  }

  Future<void> _copierLeGuide() async {
    final AvisEphemereControleur avis = ref.read(avisEphemereProvider.notifier);
    try {
      await Clipboard.setData(
        ClipboardData(text: adresseGuideEnseignant.toString()),
      );
      avis.reussite(t.studio.aides.copie);
    } on Object {
      avis.echec(t.studio.aides.copieEchec);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(horsLigneProvider);
    final a = t.studio.aides;
    final AsyncValue<MonStudio> studio = ref.watch(monStudioProvider);
    // Les aides de la direction s'ajoutent quand elles arrivent ; celles de
    // l'application n'attendent rien.
    final List<RessourceStudio> ajoutees =
        ref.watch(ressourcesStudioProvider).value ?? const <RessourceStudio>[];
    final List<TravailStudio> travaux =
        studio.value?.travaux ?? const <TravailStudio>[];
    final String cherche = _simple(_recherche.text.trim());
    bool garde(String titre, String? utilite) =>
        cherche.isEmpty || _simple('$titre ${utilite ?? ''}').contains(cherche);
    List<Widget> deLaDirection(TravailStudio? travail) => <Widget>[
      for (final RessourceStudio r in ajoutees)
        if (r.travail == travail && garde(r.titre, r.utilite))
          LigneRessource(ressource: r),
    ];
    final List<(String, List<Widget>)> groupes = <(String, List<Widget>)>[
      for (final TravailStudio travail in travaux)
        (
          travail == TravailStudio.etudier ? a.pourEtudier : a.pourPlanifier,
          <Widget>[
            ...deLaDirection(travail),
            for (final AideEcrite aide in aidesDe(travail))
              if (garde(titreAide(aide), utiliteAide(aide)))
                LigneAideEcrite(aide: aide),
            if (travail == TravailStudio.etudier &&
                garde(t.studio.lettre.titre, t.studio.lettre.utilite))
              SettingRow(
                icon: AppIcons.lien,
                title: t.studio.lettre.titre,
                description: t.studio.lettre.utilite,
                value: a.copier,
                onPress: _copierLeGuide,
              ),
          ],
        ),
      (a.pourTous, deLaDirection(null)),
    ];
    final bool rien = groupes.every(((String, List<Widget>) g) => g.$2.isEmpty);
    return PageShell(
      titre: t.studio.onglets.ressources,
      sousTitre: a.sousTitre,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ChampRecherche(
            cleChamp: RessourcesStudioPage.cleRecherche,
            controleur: _recherche,
            libelle: a.chercher,
            aide: a.chercher,
            onChange: (String _) => setState(() {}),
          ),
          Ecart.vXl,
          if (studio.isLoading && !studio.hasValue)
            const Skeleton(hauteur: 240)
          else if (rien)
            EmptyState(
              icone: AppIcons.recherche,
              message: cherche.isEmpty
                  ? t.studio.mission.aucune
                  : a.rien(mot: _recherche.text.trim()),
              invitation: cherche.isEmpty
                  ? t.studio.mission.aucuneDetail
                  : a.rienDetail,
            )
          else
            for (final (String titre, List<Widget> lignes) in groupes)
              if (lignes.isNotEmpty) ...<Widget>[
                Semantics(
                  header: true,
                  child: Text(
                    titre,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                Ecart.vSm,
                CarteLignes(lignes: lignes),
                Ecart.vXxl,
              ],
        ],
      ),
    );
  }
}
