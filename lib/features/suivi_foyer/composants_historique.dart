import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/foyer/selection_eleve.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/mouvement/apparition_douce.dart';
import '../../core/photos/photo_personne.dart' show photoPersonneProvider;
import '../../core/planning/service_planning.dart';
import '../../core/router/etat_routeur_sur.dart';
import '../../core/router/routes.dart';
import '../../core/suivi/service_suivi.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/controle_segmente.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/menu_filtre.dart';
import '../../core/widgets/pastille_etat_seance.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/rangee_filtres.dart';
import '../../core/widgets/selecteur_profils.dart';
import '../../core/widgets/status_pill.dart';
import '../compte/carte_rubriques.dart';
import 'filtres_historique.dart';

// Composants de l'Historique du tuteur, composes d'apres la maquette V8 D2
// (`tuteur observation desktop light.png`, panneau 2) : titre, selecteur de
// profils, segment Seances / Observations, trois filtres, puis UNE carte dont
// les lignes sont separees par un filet.

/// Les deux vues de l'Historique, chacune sur sa route.
enum SegmentHistorique {
  /// `/tuteur/suivi`.
  seances,

  /// `/tuteur/suivi/observations`.
  observations,
}

/// La colonne de l'Historique : sur bureau, alignee au debut et bornee a la
/// largeur de lecture (manifeste section 7 : « desktop : selecteur aligne a
/// gauche, liste pleine largeur limitee a largeurLecture »).
class ColonneHistorique extends StatelessWidget {
  /// Cree la colonne.
  const ColonneHistorique({required this.child, super.key});

  /// Le contenu.
  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.topStart,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppPage.largeurLecture),
      child: child,
    ),
  );
}

/// La tete commune aux deux segments : selecteur de profils (contrat K1, meme
/// selection que l'Accueil) puis segment Seances / Observations.
///
/// L'item « Ajouter » du selecteur n'est **pas** rendu : ajouter un profil
/// eleve a sa place unique dans le Foyer.
class EnteteHistorique extends ConsumerWidget {
  /// Cree la tete.
  const EnteteHistorique({
    required this.segment,
    required this.maintenant,
    super.key,
  });

  /// Le segment affiche.
  final SegmentHistorique segment;

  /// L'instant de reference (compte des seances passees).
  final DateTime maintenant;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<ProfilEleveFoyer>> profils = ref.watch(
      profilsElevesFoyerProvider,
    );
    final AsyncValue<ProfilEleveFoyer?> retenu = ref.watch(
      eleveSelectionneProvider,
    );
    final AsyncValue<List<Seance>> seances = ref.watch(seancesDuSuiviProvider);
    final Map<String, int>? compte = seances.hasValue && !seances.hasError
        ? seancesPasseesParEleve(seances.requireValue, maintenant)
        : null;
    final List<ProfilEleveFoyer> liste = profils.hasValue && !profils.hasError
        ? profils.requireValue
        : const <ProfilEleveFoyer>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (liste.isNotEmpty) ...<Widget>[
          SelecteurProfils(
            profils: <ProfilSelectionnable>[
              for (final ProfilEleveFoyer p in liste)
                ProfilSelectionnable(
                  id: p.eleveId,
                  prenom: p.prenom,
                  // La photo de l'enfant, la meme partout.
                  urlPhoto: ref.watch(photoPersonneProvider(p.eleveId)).value,
                  etat: compte == null
                      ? ''
                      : nombreSeances(compte[p.eleveId] ?? 0),
                ),
            ],
            selectionId: retenu.hasValue ? retenu.value?.eleveId : null,
            onSelection: (String id) =>
                ref.read(selectionEleveProvider.notifier).choisir(id),
          ),
          Ecart.vLg,
        ],
        ControleSegmente<SegmentHistorique>(
          segments: <Segment<SegmentHistorique>>[
            Segment<SegmentHistorique>(
              valeur: SegmentHistorique.seances,
              libelle: t.historique.segments.seances,
            ),
            Segment<SegmentHistorique>(
              valeur: SegmentHistorique.observations,
              libelle: t.historique.segments.observations,
            ),
          ],
          valeur: segment,
          onChange: (SegmentHistorique vers) => GoRouter.of(context).go(
            vers == SegmentHistorique.seances
                ? Routes.tuteurSuivi
                : Routes.tuteurSuiviObservations,
          ),
        ),
      ],
    );
  }
}

/// Les trois filtres de la maquette : Classe, Periode, Statut. Un filtre
/// sans choix reel n'est pas rendu (aucune classe nommable : pas de menu
/// Classe ; aucune ligne : pas de menu Statut).
class BarreFiltresHistorique<S> extends StatelessWidget {
  /// Cree la barre.
  const BarreFiltresHistorique({
    required this.filtres,
    required this.classes,
    required this.statuts,
    required this.onFiltres,
    super.key,
  });

  /// Les filtres courants.
  final FiltresHistorique<S> filtres;

  /// Les classes nommables : identifiant vers libelle.
  final Map<String, String> classes;

  /// Les statuts presents dans la lecture, avec leur compte.
  final List<(S, int)> statuts;

  /// Rappele avec les nouveaux filtres.
  final ValueChanged<FiltresHistorique<S>> onFiltres;

  /// Le libelle d'un statut.
  static String libelleDe(Object? statut) => switch (statut) {
    final StatutHistorique s => s.libelle,
    final StatutObservation s => s.libelle,
    _ => '',
  };

  @override
  Widget build(BuildContext context) {
    final List<MapEntry<String, String>> classesTriees =
        classes.entries.toList()..sort(
          (MapEntry<String, String> a, MapEntry<String, String> b) =>
              a.value.compareTo(b.value),
        );
    return RangeeFiltres(
      filtres: <Widget>[
        if (classesTriees.isNotEmpty)
          MenuFiltre<String>(
            libelle: t.historique.filtres.classe,
            valeur: filtres.classeId,
            entrees: <EntreeFiltre<String>>[
              EntreeFiltre<String>(
                valeur: null,
                libelle: t.historique.filtres.toutesClasses,
              ),
              for (final MapEntry<String, String> c in classesTriees)
                EntreeFiltre<String>(valeur: c.key, libelle: c.value),
            ],
            onChoix: (String? c) => onFiltres(filtres.avecClasse(c)),
          ),
        MenuFiltre<PeriodeHistorique>(
          libelle: t.historique.filtres.periode,
          valeur: filtres.periode == PeriodeHistorique.toute
              ? null
              : filtres.periode,
          entrees: <EntreeFiltre<PeriodeHistorique>>[
            for (final PeriodeHistorique p in PeriodeHistorique.values)
              EntreeFiltre<PeriodeHistorique>(
                valeur: p == PeriodeHistorique.toute ? null : p,
                libelle: p.libelle,
              ),
          ],
          onChoix: (PeriodeHistorique? p) =>
              onFiltres(filtres.avecPeriode(p ?? PeriodeHistorique.toute)),
        ),
        if (statuts.isNotEmpty)
          MenuFiltre<S>(
            libelle: t.historique.filtres.statut,
            valeur: filtres.statut,
            entrees: <EntreeFiltre<S>>[
              EntreeFiltre<S>(
                valeur: null,
                libelle: t.historique.filtres.tousStatuts,
              ),
              for (final (S statut, int n) in statuts)
                EntreeFiltre<S>(
                  valeur: statut,
                  libelle: libelleDe(statut),
                  compteur: n,
                ),
            ],
            onChoix: (S? s) => onFiltres(filtres.avecStatut(s)),
          ),
      ],
    );
  }
}

/// UNE carte, des lignes separees par un filet fin (decision du directeur :
/// « carte groupee = un seul rectangle »).
class CarteLignes extends StatelessWidget {
  /// Cree la carte.
  const CarteLignes({required this.lignes, super.key, this.entete});

  /// Les lignes, dans l'ordre d'affichage.
  final List<Widget> lignes;

  /// Un en-tete de colonnes pose au-dessus de la premiere ligne, separe d'elle
  /// par un filet (table de l'Historique, L7).
  final Widget? entete;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return SurfaceCarte(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ?entete,
          // Les premieres lignes apparaissent en decale (au plus
          // Mouvement.maxEchelonnes), les suivantes sans animation.
          for (int i = 0; i < lignes.length; i++)
            ElementEchelonne(
              index: i,
              child: i == 0 && entete == null
                  ? lignes[i]
                  : DecoratedBox(
                      position: DecorationPosition.foreground,
                      decoration: BoxDecoration(
                        border: Border(
                          top: palette.contourCarte.asBorderSide(),
                        ),
                      ),
                      child: lignes[i],
                    ),
            ),
        ],
      ),
    );
  }
}

/// Une ligne d'historique (maquette V8 D2) : date en gras et meta a gauche,
/// filet vertical, classe et second libelle, pastille de statut, chevron.
///
/// Sur telephone a texte agrandi (>= 150 %), les trois blocs s'empilent au
/// lieu de couper les mots. Le lecteur d'ecran lit une phrase entiere
/// ([semantique]) ; la ligne entiere est la cible (>= 48 de haut).
class LigneHistorique extends StatelessWidget {
  /// Cree une ligne.
  const LigneHistorique({
    required this.date,
    required this.meta,
    required this.titre,
    required this.sousTitre,
    required this.statut,
    required this.ton,
    required this.semantique,
    required this.onPress,
    super.key,
    this.annulee = false,
    this.enTable = false,
    this.raison,
    this.correction,
  });

  /// Vrai : la ligne est une ligne de table, en colonnes alignees sur
  /// [EnteteTableHistorique] ; faux : la ligne de telephone.
  final bool enTable;

  /// Pourquoi la seance annulee n'a pas eu lieu, deja en mots (la phrase du
  /// detail, la meme partout), ou `null`. Posee sous la pastille, coupee a
  /// [lignesRaison] lignes : la ligne entiere ouvre le detail, ou elle se lit
  /// en entier (jamais un lien dans la ligne).
  final String? raison;

  /// Qui a corrige la presence (« corrigé par la direction »), en petit sous la
  /// pastille, ou `null`.
  final String? correction;

  /// Les lignes de [raison] au plus, dans la ligne : celles d'une portion de
  /// la regle 7 (`TexteToutLire.lignesPortion`), pour qu'une raison connue
  /// (une phrase) se lise en entier dans la colonne etroite du telephone ; un
  /// texte long de la direction se coupe, le detail le dit en entier.
  static const int lignesRaison = 4;

  /// La cle de la raison, dans la ligne.
  static const Key raisonKey = ValueKey<String>('historique-ligne-motif');

  /// Vrai quand la seance est annulee : pastille « Annulee » et horaire barre.
  final bool annulee;

  /// La date, en gras.
  final String date;

  /// La ligne sous la date : horaire ou resume des visites.
  final String meta;

  /// La classe.
  final String titre;

  /// L'enseignant (seances) ou l'eleve (observations).
  final String sousTitre;

  /// Le libelle de la pastille.
  final String statut;

  /// Le ton de la pastille.
  final TonEtat ton;

  /// Ce que lit le lecteur d'ecran.
  final String semantique;

  /// L'ouverture du detail.
  final VoidCallback onPress;

  @override
  Widget build(BuildContext context) => Pressable.selon(
    onPress: onPress,
    libelleSemantique: semantique,
    respecterCibleTactile: false,
    arrondiFocus: AppRadius.arrondiSm,
    constructeur: _contenu,
  );

  Widget _contenu(BuildContext context, EtatPression etat) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final bool empiler =
        MediaQuery.textScalerOf(context).scale(AppSpacing.lg) / AppSpacing.lg >=
        AppGabarit.seuilTexteColonne;
    final TextStyle fort = palette.inkStrong.applyTo(
      textes.titleSmall ?? const TextStyle(),
    );
    final TextStyle doux = palette.inkMuted.applyTo(
      textes.bodySmall ?? const TextStyle(),
    );

    final Widget blocDate = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(date, style: fort),
        Ecart.vXs,
        TexteHeureSeance(
          heure: meta,
          annulee: annulee,
          style: AppTypography.tabulaire(doux),
        ),
      ],
    );
    final Widget blocClasse = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(titre, style: fort),
        Ecart.vXs,
        Text(sousTitre, style: doux),
      ],
    );
    final Widget pastilleSeule = annulee
        ? PastilleEtatSeance(etat: EtatPastilleSeance.annulee, libelle: statut)
        : PastillePresenceFinie(
            libelle: statut,
            ton: ton,
            correction: correction,
          );
    // La raison d'une seance annulee, sous sa pastille, la ou elle est.
    final String? motif = raison;
    final Widget pastille = motif == null
        ? pastilleSeule
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              pastilleSeule,
              Ecart.vXs,
              LigneRaisonSeance(
                key: raisonKey,
                raison: motif,
                lignesMax: lignesRaison,
              ),
            ],
          );
    final Widget chevron = IconTheme(
      data: palette.inkMuted.asIconTheme(size: AppSpacing.xl),
      child: Icon(AppIcons.chevron.repos),
    );

    if (enTable) {
      return ColoredBox(
        color: etat.survole || etat.presse
            ? Color.alphaBlend(
                palette.calqueInteraction(presse: etat.presse),
                palette.surfaceRaised.background,
              )
            : palette.surfaceRaised.background,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTouchTarget.standard),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            child: ExcludeSemantics(
              child: Row(
                children: <Widget>[
                  Expanded(flex: _flexDate, child: blocDate),
                  Ecart.hLg,
                  Expanded(flex: _flexClasse, child: blocClasse),
                  Ecart.hLg,
                  Expanded(
                    flex: _flexStatut,
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: pastille,
                    ),
                  ),
                  Ecart.hXs,
                  chevron,
                ],
              ),
            ),
          ),
        ),
      );
    }

    return ColoredBox(
      color: etat.survole || etat.presse
          ? Color.alphaBlend(
              palette.calqueInteraction(presse: etat.presse),
              palette.surfaceRaised.background,
            )
          : palette.surfaceRaised.background,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppTouchTarget.standard),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          child: ExcludeSemantics(
            child: empiler
                ? Row(
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            blocDate,
                            Ecart.vSm,
                            blocClasse,
                            Ecart.vSm,
                            pastille,
                          ],
                        ),
                      ),
                      Ecart.hSm,
                      chevron,
                    ],
                  )
                : LayoutBuilder(
                    builder: (BuildContext _, BoxConstraints contraintes) {
                      // Sur un vrai telephone (la maquette est dessinee plus
                      // dense), la pastille passe sous la classe plutot que
                      // d'ecraser les deux colonnes de texte.
                      final bool pastilleADroite =
                          contraintes.maxWidth >= _largeurPastilleADroite;
                      return Row(
                        children: <Widget>[
                          // Une colonne de date de largeur fixe par ligne :
                          // les filets verticaux s'alignent d'une ligne a
                          // l'autre, quelle que soit la pastille.
                          SizedBox(
                            width:
                                contraintes.maxWidth *
                                (pastilleADroite ? 0.3 : 0.36),
                            child: blocDate,
                          ),
                          // Le filet vertical de la maquette, centre dans
                          // une gouttiere de 24.
                          SizedBox(
                            height: AppSpacing.section,
                            child: VerticalDivider(
                              width: AppSpacing.xxl,
                              thickness: palette.contourCarte
                                  .asBorderSide()
                                  .width,
                              color: palette.contourCarte.asBorderSide().color,
                            ),
                          ),
                          Expanded(
                            child: pastilleADroite
                                ? blocClasse
                                : Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      blocClasse,
                                      Ecart.vSm,
                                      pastille,
                                    ],
                                  ),
                          ),
                          if (pastilleADroite) ...<Widget>[
                            Ecart.hSm,
                            // Point 3 : « Presence partielle · 23 min · non
                            // confirmee » est long ; la pastille passe a la
                            // ligne dans sa colonne au lieu de pousser la ligne
                            // hors de l'ecran.
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth:
                                    contraintes.maxWidth * _partPastilleADroite,
                              ),
                              child: pastille,
                            ),
                          ],
                          Ecart.hXs,
                          chevron,
                        ],
                      );
                    },
                  ),
          ),
        ),
      ),
    );
  }

  /// Les parts des trois colonnes de la table (L7), communes aux lignes et a
  /// l'en-tete pour que tout reste aligne.
  ///
  /// L'etat a autant de place que la classe : « Presence partielle · 23 min »
  /// tient sur une ligne sur une tablette debout.
  static const int _flexDate = 2;
  static const int _flexClasse = 3;
  static const int _flexStatut = 3;

  /// La largeur de ligne a partir de laquelle la pastille tient a droite.
  static const double _largeurPastilleADroite = AppPage.largeurDialogue;

  /// La part de la ligne que la pastille peut prendre a droite.
  static const double _partPastilleADroite = 0.28;
}

/// Ce qu'une ligne d'Historique dit, sans dire comment elle se dessine : la
/// meme donnee devient une ligne de telephone ou une ligne de table
/// ([ListeHistorique]). Rien n'est calcule ici.
@immutable
class EntreeHistorique {
  /// Cree l'entree.
  const EntreeHistorique({
    required this.cle,
    required this.date,
    required this.meta,
    required this.titre,
    required this.sousTitre,
    required this.statut,
    required this.ton,
    required this.semantique,
    required this.onPress,
    this.correction,
    this.annulee = false,
    this.raison,
  });

  /// Voir [LigneHistorique.correction].
  final String? correction;

  /// Voir [LigneHistorique.raison].
  final String? raison;

  /// La cle de la ligne rendue (retrouvee par les tests et les robots).
  final Key cle;

  /// Voir [LigneHistorique.date].
  final String date;

  /// Voir [LigneHistorique.meta].
  final String meta;

  /// Voir [LigneHistorique.titre].
  final String titre;

  /// Voir [LigneHistorique.sousTitre].
  final String sousTitre;

  /// Voir [LigneHistorique.statut].
  final String statut;

  /// Voir [LigneHistorique.ton].
  final TonEtat ton;

  /// Voir [LigneHistorique.semantique].
  final String semantique;

  /// Voir [LigneHistorique.onPress].
  final VoidCallback onPress;

  /// Voir [LigneHistorique.annulee].
  final bool annulee;

  /// La ligne de telephone ou, [enTable], la ligne de table.
  LigneHistorique ligne({bool enTable = false}) => LigneHistorique(
    key: cle,
    date: date,
    meta: meta,
    titre: titre,
    sousTitre: sousTitre,
    statut: statut,
    ton: ton,
    semantique: semantique,
    onPress: onPress,
    annulee: annulee,
    enTable: enTable,
    raison: raison,
    correction: correction,
  );
}

/// Les trois libelles de colonne d'une table d'Historique.
typedef EntetesHistorique = ({String date, String classe, String statut});

/// La liste d'Historique : des lignes sur telephone, une table (en-tete de
/// colonnes, lignes alignees) des que la largeur le permet, jamais une colonne
/// de telephone etiree. Le texte tres agrandi garde les lignes (les colonnes
/// couperaient les mots). La page defile : la table n'est jamais un cadre a
/// defilement propre.
class ListeHistorique extends StatelessWidget {
  /// Cree la liste.
  const ListeHistorique({
    required this.entrees,
    required this.entetes,
    super.key,
  });

  /// Les lignes, dans l'ordre d'affichage.
  final List<EntreeHistorique> entrees;

  /// Les libelles des colonnes de la table.
  final EntetesHistorique entetes;

  /// La table de l'Historique.
  static const Key tableKey = Key('historique.table');

  /// La largeur a partir de laquelle les lignes deviennent une table.
  static const double seuilTable = 640;

  @override
  Widget build(BuildContext context) {
    final bool texteGrand =
        MediaQuery.textScalerOf(context).scale(AppSpacing.lg) / AppSpacing.lg >=
        AppGabarit.seuilTexteColonne;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints contraintes) {
        if (contraintes.maxWidth < seuilTable || texteGrand) {
          return CarteLignes(
            lignes: <Widget>[
              for (final EntreeHistorique e in entrees) e.ligne(),
            ],
          );
        }
        return CarteLignes(
          key: tableKey,
          entete: EnteteTableHistorique(entetes: entetes),
          lignes: <Widget>[
            for (final EntreeHistorique e in entrees) e.ligne(enTable: true),
          ],
        );
      },
    );
  }
}

/// L'en-tete des colonnes de la table : meme remplissage et memes parts que
/// [LigneHistorique] en table. Lu comme un en-tete, jamais comme une cible.
class EnteteTableHistorique extends StatelessWidget {
  /// Cree l'en-tete.
  const EnteteTableHistorique({required this.entetes, super.key});

  /// Les libelles.
  final EntetesHistorique entetes;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextStyle style = palette.inkMuted.applyTo(
      Theme.of(context).textTheme.labelMedium ?? const TextStyle(),
    );
    Widget colonne(int flex, String texte) => Expanded(
      flex: flex,
      child: Semantics(header: true, child: Text(texte, style: style)),
    );
    return ColoredBox(
      color: palette.surfaceRaised.background,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        child: Row(
          children: <Widget>[
            colonne(LigneHistorique._flexDate, entetes.date),
            Ecart.hLg,
            colonne(LigneHistorique._flexClasse, entetes.classe),
            Ecart.hLg,
            colonne(LigneHistorique._flexStatut, entetes.statut),
            // La place du chevron des lignes.
            const SizedBox(width: AppSpacing.xl + AppSpacing.xs),
          ],
        ),
      ),
    );
  }
}

/// La phrase de fuseau, en pied de liste ou de detail : l'heure affichee est
/// celle de l'appareil, et on le dit (mandat : fuseau explicite).
class NoteHistorique extends StatelessWidget {
  /// Cree la note.
  const NoteHistorique(this.texte, {super.key});

  /// Le texte.
  final String texte;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    return Text(
      texte,
      style: palette.inkMuted.applyTo(textes.bodySmall ?? const TextStyle()),
    );
  }
}

/// Un parametre de requete de l'adresse courante (`?eleve=`, `?classe=`),
/// ou `null` hors routeur.
String? parametreRequete(BuildContext context, String cle) {
  if (GoRouter.maybeOf(context) == null) {
    return null;
  }
  final String? valeur = parametreRouteurSur(context, cle);
  return valeur == null || valeur.isEmpty ? null : valeur;
}

/// « Afficher la suite » sous un historique de seances : une page de plus, vers
/// le plus ancien. Rien quand tout est deja montre.
class SuiteHistorique extends ConsumerWidget {
  /// Cree le lien ; [lues] : les seances lues, avant tout filtre.
  const SuiteHistorique({required this.lues, super.key});

  /// La lecture des seances.
  final AsyncValue<List<Seance>> lues;

  /// La cle du lien.
  static const Key lienKey = ValueKey<String>('historique-suite');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final int pages = ref.watch(pagesSuiviProvider);
    final int nombre = lues.value?.length ?? 0;
    // Pendant la lecture de la page suivante, la liste est encore celle d'avant.
    final bool enChemin =
        lues.isLoading &&
        pages > 1 &&
        nombre >= plafondSuiviFoyer * (pages - 1);
    if (nombre < plafondSuiviFoyer * pages && !enChemin) {
      return const SizedBox.shrink();
    }
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: LienFleche(
        key: lienKey,
        libelle: t.historique.suite,
        alignerEnDebut: true,
        enCours: lues.isLoading,
        onPress: ref.read(pagesSuiviProvider.notifier).suite,
      ),
    );
  }
}

/// La pastille de presence d'une seance finie et, dessous en petit, qui l'a
/// corrigee.
class PastillePresenceFinie extends StatelessWidget {
  /// Cree la pastille.
  const PastillePresenceFinie({
    required this.libelle,
    required this.ton,
    super.key,
    this.correction,
  });

  /// L'etat.
  final String libelle;

  /// Son ton.
  final TonEtat ton;

  /// « corrigé par la direction », ou nul.
  final String? correction;

  @override
  Widget build(BuildContext context) {
    final Widget pastille = StatusPill(libelle: libelle, ton: ton);
    if (correction == null) return pastille;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        pastille,
        Ecart.vXs,
        Text(
          correction!,
          style: AppPalette.of(context).inkMuted.applyTo(
            Theme.of(context).textTheme.bodySmall ?? const TextStyle(),
          ),
        ),
      ],
    );
  }
}
