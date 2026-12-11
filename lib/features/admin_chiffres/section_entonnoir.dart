/// INSCRIPTION-MESURE : la section « Où s'arrêtent les inscriptions » de la
/// page « Les chiffres de l'académie » (P2-F de l'audit A1, 11/12/2026).
///
/// Pour chaque étape du parcours : combien de personnes distinctes l'ont
/// atteinte sur 7 et sur 30 jours, et de combien l'étape d'avant en comptait de
/// plus (l'endroit où l'on s'arrête). Des nombres, jamais un nom ni une
/// adresse. Rien n'est inventé : sans port serveur (tests, démonstration),
/// la section n'est pas rendue.
///
/// La page défile seule : chaque groupe est une carte de lignes, sans défilement
/// propre. Une ligne = le nom de l'étape, une barre pleine (sa part du plus
/// grand nombre du groupe, sur 30 jours), les deux nombres, et la perte sur
/// l'étape précédente quand il y en a une.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/mesure/entonnoir_lecture.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';

/// La lecture de l'entonnoir, relue à chaque ouverture de la page.
final FutureProvider<EntonnoirInscription?> entonnoirInscriptionProvider =
    FutureProvider.autoDispose<EntonnoirInscription?>((Ref ref) async {
      final PortEntonnoirInscription? port = ref.watch(
        portEntonnoirInscriptionProvider,
      );
      return port?.lire();
    });

/// Le libellé d'une étape du serveur (`accueil_vue`, `q_pour_qui`...). Une
/// étape que l'application ne connaît pas se lit telle quelle.
String libelleEtapeEntonnoir(String etape) {
  final l = t.admin.chiffres.entonnoirEtapes;
  return switch (etape) {
    'accueil_vue' => l.accueilVue,
    'mode_courriel' => l.modeCourriel,
    'mode_google' => l.modeGoogle,
    'courriel_envoye' => l.courrielEnvoye,
    'code_saisi' => l.codeSaisi,
    'code_refuse' => l.codeRefuse,
    'connexion_reussie' => l.connexionReussie,
    'q_accueil' => l.qAccueil,
    'q_garde' => l.qGarde,
    'q_enseigner' => l.qEnseigner,
    'q_pour_qui' => l.qPourQui,
    'q_prenom' => l.qPrenom,
    'q_age' => l.qAge,
    'q_genre' => l.qGenre,
    'q_famille' => l.qFamille,
    'q_niveau' => l.qNiveau,
    'q_lecture' => l.qLecture,
    'q_memorise' => l.qMemorise,
    'q_detail' => l.qDetail,
    'q_objectif' => l.qObjectif,
    'q_depart' => l.qDepart,
    'q_langue' => l.qLangue,
    'q_langue_secours' => l.qLangueSecours,
    'q_chemin' => l.qChemin,
    'q_recap' => l.qRecap,
    'i_usage' => l.iUsage,
    'i_identite' => l.iIdentite,
    'i_genre' => l.iGenre,
    'i_telephone' => l.iTelephone,
    'i_recapitulatif' => l.iRecapitulatif,
    'profil_cree' => l.profilCree,
    'creneau_choisi' => l.creneauChoisi,
    _ => etape,
  };
}

String _libelleGroupe(GroupeEntonnoir g) {
  final l = t.admin.chiffres.entonnoirGroupes;
  return switch (g) {
    GroupeEntonnoir.entree => l.entree,
    GroupeEntonnoir.questionnaire => l.questionnaire,
    GroupeEntonnoir.inscription => l.inscription,
    GroupeEntonnoir.suite => l.suite,
  };
}

/// La section de l'entonnoir. Ne rend rien sans port serveur.
class SectionEntonnoir extends ConsumerWidget {
  /// Crée la section.
  const SectionEntonnoir({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(portEntonnoirInscriptionProvider) == null) {
      return const SizedBox.shrink();
    }
    final l = t.admin.chiffres;
    final AppPalette p = AppPalette.of(context);
    return Column(
      key: const ValueKey<String>('chiffres-entonnoir'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Ecart.vXxxl,
        SectionHeader(titre: l.sectionEntonnoir),
        Ecart.vXs,
        Text(
          l.entonnoirPhrase,
          style: p.inkMuted.applyTo(Theme.of(context).textTheme.bodySmall!),
        ),
        Ecart.vMd,
        BlocAsynchrone<EntonnoirInscription?>(
          key: const ValueKey<String>('entonnoir-bloc'),
          valeur: ref.watch(entonnoirInscriptionProvider),
          squelette: const Skeleton.liste(lignes: 4),
          titreEchec: l.entonnoirErreur,
          onReessayer: () => ref.invalidate(entonnoirInscriptionProvider),
          estVide: (EntonnoirInscription? e) => e == null || e.estVide,
          vide: EmptyState(
            key: const ValueKey<String>('entonnoir-vide'),
            message: l.entonnoirVide,
            invitation: l.entonnoirVideDetail,
            icone: AppIcons.tableauDeBord,
            registre: RegistreVide.subi,
          ),
          construire: (EntonnoirInscription? e) => e == null
              ? const SizedBox.shrink()
              : _Groupes(entonnoir: e),
        ),
      ],
    );
  }
}

class _Groupes extends StatelessWidget {
  const _Groupes({required this.entonnoir});

  final EntonnoirInscription entonnoir;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    // Sur ordinateur, jamais une carte de telephone etiree sur toute la largeur.
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.lg,
        children: <Widget>[
          for (final GroupeEntonnoir g in GroupeEntonnoir.values)
            if (entonnoir.du(g).isNotEmpty)
              _CarteGroupe(groupe: g, etapes: entonnoir.du(g)),
        ],
      ),
    ),
  );
}

class _CarteGroupe extends StatelessWidget {
  const _CarteGroupe({required this.groupe, required this.etapes});

  final GroupeEntonnoir groupe;
  final List<EtapeLue> etapes;

  @override
  Widget build(BuildContext context) {
    final l = t.admin.chiffres;
    final AppPalette p = AppPalette.of(context);
    final TextTheme styles = Theme.of(context).textTheme;
    final int plusGrand = etapes.fold<int>(
      0,
      (int m, EtapeLue e) => e.visites30j > m ? e.visites30j : m,
    );
    return AppCard(
      key: ValueKey<String>('entonnoir-groupe-${groupe.name}'),
      marge: AppSpacing.lg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    _libelleGroupe(groupe),
                    style: p.inkStrong.applyTo(styles.titleSmall!),
                  ),
                ),
              ),
              _EnteteNombre(texte: l.entonnoirColonne7),
              _EnteteNombre(texte: l.entonnoirColonne30),
            ],
          ),
          Ecart.vSm,
          for (int i = 0; i < etapes.length; i++)
            _LigneEtape(
              etape: etapes[i],
              // Le groupe d'entree n'est pas une file (courriel OU Google) :
              // une « perte » y serait fausse, on n'y compare pas.
              precedente: i == 0 || groupe == GroupeEntonnoir.entree
                  ? null
                  : etapes[i - 1],
              plusGrand: plusGrand,
            ),
        ],
      ),
    );
  }
}

/// La largeur d'une colonne de nombre : « 1 234 » tient sur une ligne.
const double _largeurNombre = 64;

class _EnteteNombre extends StatelessWidget {
  const _EnteteNombre({required this.texte});

  final String texte;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: _largeurNombre,
    child: Text(
      texte,
      textAlign: TextAlign.end,
      style: AppPalette.of(
        context,
      ).inkMuted.applyTo(Theme.of(context).textTheme.labelSmall!),
    ),
  );
}

class _LigneEtape extends StatelessWidget {
  const _LigneEtape({
    required this.etape,
    required this.precedente,
    required this.plusGrand,
  });

  final EtapeLue etape;
  final EtapeLue? precedente;
  final int plusGrand;

  @override
  Widget build(BuildContext context) {
    final l = t.admin.chiffres;
    final AppPalette p = AppPalette.of(context);
    final TextTheme styles = Theme.of(context).textTheme;
    final double part = plusGrand <= 0 ? 0 : etape.visites30j / plusGrand;
    final int? perte = precedente == null
        ? null
        : precedente!.visites30j - etape.visites30j;
    final TextStyle nombre = AppTypography.tabulaire(
      p.inkStrong.applyTo(styles.bodyMedium!),
    );
    final TextStyle discret = p.inkMuted.applyTo(styles.bodySmall!);
    final List<String> precisions = <String>[
      if (etape.integre30j > 0) l.entonnoirIntegre(n: etape.integre30j),
      if (etape.comptes30j > 0) l.entonnoirConnectes(n: etape.comptes30j),
    ];
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text(
                      libelleEtapeEntonnoir(etape.etape),
                      style: p.inkStrong.applyTo(styles.bodyMedium!),
                    ),
                    if (perte != null && perte > 0)
                      StatusPill(
                        libelle: l.entonnoirPerdus(n: perte),
                        ton: TonEtat.avertissement,
                      ),
                  ],
                ),
              ),
              SizedBox(
                width: _largeurNombre,
                child: Text(
                  '${etape.visites7j}',
                  textAlign: TextAlign.end,
                  style: nombre,
                ),
              ),
              SizedBox(
                width: _largeurNombre,
                child: Text(
                  '${etape.visites30j}',
                  textAlign: TextAlign.end,
                  style: nombre,
                ),
              ),
            ],
          ),
          Ecart.vXs,
          ExcludeSemantics(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppSpacing.xs),
              child: Container(
                height: AppSpacing.xs,
                color: p.surfaceCanvas.background,
                alignment: AlignmentDirectional.centerStart,
                child: FractionallySizedBox(
                  widthFactor: part.clamp(0, 1).toDouble(),
                  child: ColoredBox(
                    color: p.surfacePrimary.background,
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            ),
          ),
          if (precisions.isNotEmpty) ...<Widget>[
            Ecart.vXs,
            Text(precisions.join(' · '), style: discret),
          ],
        ],
      ),
    );
  }
}
