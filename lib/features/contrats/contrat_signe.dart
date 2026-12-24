// Un contrat signe : quand, sous quel nom, son texte tel qu'il a ete garde, et
// l'exemplaire a imprimer. Dessous, ce que la personne a signe avant.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/contrats/contrats.dart';
import '../../core/documents/carte_membre.dart' show LangueCarte;
import '../../core/domain/enums.dart';
import '../../core/i18n/dates_appareil.dart' show heureDeLAppareil;
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/profil/service_acceptations.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/groupe_reglages.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../carte_membre/textes_carte.dart' show dateCarte;
import '../documents_attestes/section_attestes.dart';
import 'identite_papiers.dart';
import 'texte_contrat.dart';

/// Les cles d'un contrat signe, pour les tests.
abstract final class ClesContratSigne {
  /// La carte « Vous avez signé ».
  static const Key carte = ValueKey<String>('contrat-signe');

  /// « Télécharger ou imprimer ».
  static const Key exemplaire = ValueKey<String>('contrat-exemplaire');

  /// Un texte garde.
  static Key piece(PieceContrat p) =>
      ValueKey<String>('contrat-signe-piece-${p.name}');

  /// Un contrat signe avant.
  static Key precedent(String version) =>
      ValueKey<String>('contrat-precedent-$version');

  /// « Mes informations pour les papiers ».
  static const Key identite = ValueKey<String>('contrat-identite');
}

/// Ouvre l'exemplaire de [piece] : la langue, puis le PDF ou l'imprimante.
void ouvrirExemplaire(
  BuildContext context,
  WidgetRef ref,
  ContratSigne contrat, {
  PieceContrat piece = PieceContrat.contrat,
}) {
  final PortContrats? port = ref.read(portContratsProvider);
  if (port == null) return;
  ouvrirFeuilleDocument(
    context,
    titre: nomPiece(piece),
    langues: contrat.langues,
    champsPossibles: aSesChamps(contrat, piece) ? champsDuPapier : null,
    emettre: (ChoixDocument c) => port.imprimer(
      contratId: contrat.id,
      piece: piece,
      langue: c.langue,
      champs: c.champs,
    ),
  );
}

/// Seul le contrat de l'enseignant porte le bloc ou ses informations s'ajoutent ;
/// une annexe n'en a pas.
bool aSesChamps(ContratSigne contrat, PieceContrat piece) =>
    contrat.sorte == SorteContratComplet.enseignant &&
    piece == PieceContrat.contrat;

/// Les informations que la personne connectee peut ajouter a un papier : celles
/// qu'elle a donnees.
Set<ChampPapier> champsDuPapier(WidgetRef ref) =>
    ref.watch(identitePapiersProvider).value?.remplis ?? const <ChampPapier>{};

/// Le contrat signe de la personne connectee.
class VueContratSigne extends ConsumerStatefulWidget {
  /// Cree la vue.
  const VueContratSigne({
    required this.contrat,
    this.vientDeSigner = false,
    super.key,
  });

  /// Le contrat.
  final ContratSigne contrat;

  /// Vrai juste apres la signature : la page remonte a ce qui vient de changer.
  final bool vientDeSigner;

  @override
  ConsumerState<VueContratSigne> createState() => _EtatVueContratSigne();
}

class _EtatVueContratSigne extends ConsumerState<VueContratSigne> {
  late LangueCarte _langue = widget.contrat.langues.firstWhere(
    (LangueCarte l) => l == langueDeLecture(),
    orElse: () => widget.contrat.langues.firstOrNull ?? LangueCarte.fr,
  );
  final GlobalKey _tete = GlobalKey();

  @override
  void initState() {
    super.initState();
    if (!widget.vientDeSigner) return;
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      final BuildContext? c = _tete.currentContext;
      if (c != null && c.mounted) unawaited(Scrollable.ensureVisible(c));
    });
  }

  @override
  Widget build(BuildContext context) {
    final ContratSigne c = widget.contrat;
    final s = t.contrats.signe;
    final TextTheme textes = Theme.of(context).textTheme;
    final DateTime quand = c.signeLe.toLocal();
    final String date = dateCarte(t, quand);
    final String heure = heureDeLAppareil(quand);
    final List<ContratSigne> precedents = <ContratSigne>[
      for (final ContratSigne x
          in ref.watch(contratsPersonneProvider(null)).value?.contrats ??
              const <ContratSigne>[])
        if (x.id != c.id) x,
    ];
    final List<Widget> etat = <Widget>[
      AppCard(
        key: ClesContratSigne.carte,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(s.titre, style: textes.titleMedium),
                  ),
                ),
                if (_pastille(c.etat) case final String mot) ...<Widget>[
                  Ecart.hSm,
                  StatusPill(libelle: mot, ton: TonEtat.neutre),
                ],
              ],
            ),
            Ecart.vXs,
            Text(switch (c.nom) {
              final String nom => s.phrase(
                date: date,
                heure: heure,
                nom: isolerSens(nom),
              ),
              null => s.phraseSansNom(date: date, heure: heure),
            }, style: textes.bodyLarge),
            if (c.academie case final SignatureAcademie a) ...<Widget>[
              Ecart.vSm,
              Text(
                s.academie(
                  nom: isolerSens(a.nom),
                  fonction: nomFonction(a.fonction),
                  date: dateCarte(t, a.le.toLocal()),
                ),
                style: AppPalette.of(context).inkMuted
                    .applyTo(textes.bodyMedium ?? const TextStyle()),
              ),
            ],
            Ecart.vLg,
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: ActionPrincipale(
                key: ClesContratSigne.exemplaire,
                libelle: s.exemplaire,
                pleineLargeur: false,
                onPress: () => ouvrirExemplaire(context, ref, c),
              ),
            ),
          ],
        ),
      ),
      if (c.sorte == SorteContratComplet.enseignant) ...<Widget>[
        Ecart.vLg,
        GroupeReglages(
          lignes: <LigneRubrique>[
            LigneRubrique(
              cle: ClesContratSigne.identite,
              icone: AppIcons.profil,
              libelle: t.contrats.identite.ligne,
              legende: t.contrats.identite.ligneDetail,
              onPress: () => unawaited(ouvrirIdentitePapiers(context)),
            ),
          ],
        ),
      ],
    ];
    final List<Widget> lecture = <Widget>[
      if (c.langues.length > 1) ...<Widget>[
        ChoixLangueContrat(
          langues: c.langues,
          valeur: _langue,
          onChange: (LangueCarte l) => setState(() => _langue = l),
        ),
        Ecart.vXl,
      ],
      SectionHeader(titre: t.contrats.texte),
      Ecart.vMd,
      GroupeReglages(
        lignes: <LigneRubrique>[
          for (final PieceContrat p in c.pieces)
            LigneRubrique(
              cle: ClesContratSigne.piece(p),
              icone: AppIcons.document,
              libelle: nomPiece(p),
              onPress: () => _relire(c, p, _langue),
            ),
        ],
      ),
      if (precedents.isNotEmpty) ...<Widget>[
        Ecart.vXl,
        SectionHeader(titre: t.contrats.precedents),
        Ecart.vMd,
        GroupeReglages(
          lignes: <LigneRubrique>[
            for (final ContratSigne x in precedents)
              LigneRubrique(
                cle: ClesContratSigne.precedent(x.version),
                icone: AppIcons.document,
                libelle: t.contrats.pieces.contrat,
                legende: s.detail(
                  date: dateCarte(t, x.signeLe.toLocal()),
                  version: x.version,
                ),
                onPress: () => _relire(
                  x,
                  PieceContrat.contrat,
                  x.langues.contains(_langue)
                      ? _langue
                      : x.langues.firstOrNull ?? LangueCarte.fr,
                ),
              ),
          ],
        ),
      ],
    ];
    Widget pile(List<Widget> enfants) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: enfants,
    );
    return LayoutBuilder(
      key: _tete,
      builder: (BuildContext _, BoxConstraints place) =>
          place.maxWidth < largeurColonnesContrat
          ? pile(<Widget>[...etat, Ecart.vXl, ...lecture])
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(child: pile(etat)),
                Ecart.hXxl,
                Expanded(child: pile(lecture)),
              ],
            ),
    );
  }

  static String? _pastille(EtatContratSigne e) => switch (e) {
    EtatContratSigne.enCours => null,
    EtatContratSigne.remplace => t.contrats.signe.remplace,
    EtatContratSigne.fini => t.contrats.signe.fini,
  };

  void _relire(ContratSigne c, PieceContrat piece, LangueCarte langue) =>
      unawaited(
        ouvrirTexteContrat(
          context,
          titre: nomPiece(piece),
          version: piece == PieceContrat.contrat ? c.version : null,
          texte: (BuildContext _) => TexteDeServeur(
            lecture: (WidgetRef ref) =>
                ref.watch(texteSigneProvider((c.id, langue))),
            relire: (WidgetRef ref) =>
                ref.invalidate(texteSigneProvider((c.id, langue))),
            piece: piece,
            langue: langue,
          ),
          actions: (BuildContext _) => Consumer(
            builder: (BuildContext contexte, WidgetRef ref, Widget? _) {
              final AsyncValue<List<PieceLue>> textes = ref.watch(
                texteSigneProvider((c.id, langue)),
              );
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (piece == PieceContrat.contrat &&
                      !textes.hasError) ...<Widget>[
                    CopierContrat(pieces: textes.value),
                    Ecart.vSm,
                  ],
                  ActionPrincipale(
                    libelle: t.contrats.signe.exemplaire,
                    niveau: NiveauAction.secondaire,
                    onPress: () =>
                        ouvrirExemplaire(contexte, ref, c, piece: piece),
                  ),
                ],
              );
            },
          ),
        ),
      );
}

/// Un texte de contrat que le serveur rend a l'ouverture.
class TexteDeServeur extends ConsumerWidget {
  /// Cree le texte.
  const TexteDeServeur({
    required this.lecture,
    required this.relire,
    required this.piece,
    required this.langue,
    super.key,
  });

  /// Lit les textes.
  final AsyncValue<List<PieceLue>> Function(WidgetRef ref) lecture;

  /// Relit apres une panne.
  final void Function(WidgetRef ref) relire;

  /// Le texte a montrer.
  final PieceContrat piece;

  /// Sa langue.
  final LangueCarte langue;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      BlocAsynchrone<List<PieceLue>>(
        valeur: lecture(ref),
        squelette: const Skeleton.texte(lignes: 12),
        titreEchec: t.contrats.erreur,
        onReessayer: () => relire(ref),
        construire: (List<PieceLue> l) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (final PieceLue p in l)
              if (p.piece == piece)
                TexteContrat(texte: p.texte, langue: langue),
          ],
        ),
      );
}

/// Les accords signes un par un, avant les contrats complets : en lecture seule
/// et pour toujours.
class AccordsSignesAvant extends ConsumerWidget {
  /// Cree la section.
  const AccordsSignesAvant({required this.seuls, super.key});

  /// Vrai quand la page n'a rien d'autre a montrer : l'absence d'accord se dit
  /// alors.
  final bool seuls;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = t.enseignant.profil;
    final AsyncValue<List<Acceptation>> lecture = ref.watch(
      acceptationsProvider,
    );
    final Widget corps;
    if (lecture.hasError) {
      corps = EmptyState(
        message: p.contratErreur,
        icone: AppIcons.avertissement,
        libelleAction: t.commun.reessayer,
        onAction: () => ref.invalidate(acceptationsProvider),
      );
    } else if (!lecture.hasValue) {
      corps = const Skeleton.liste(lignes: 2);
    } else if (lecture.requireValue.isEmpty) {
      if (!seuls) return const SizedBox.shrink();
      corps = EmptyState(
        message: p.contratAucun,
        invitation: p.contratAucunDetail,
        icone: AppIcons.dossiers,
        registre: RegistreVide.subi,
      );
    } else {
      corps = GroupeReglages(
        lignes: <LigneRubrique>[
          for (final Acceptation a in lecture.requireValue)
            LigneRubrique(
              libelle: _libelle(a.sorte),
              legende: p.contratDetail(
                version: a.version,
                date: _date(a.accepteeLe),
              ),
              icone: AppIcons.dossiers,
            ),
        ],
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.section),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SectionHeader(titre: p.contratSection),
          Ecart.vMd,
          corps,
        ],
      ),
    );
  }

  static String _libelle(SorteContrat sorte) => switch (sorte) {
    SorteContrat.contratEnseignant => t.enseignant.profil.contratEnseignant,
    SorteContrat.conditionsTuteur => t.enseignant.profil.contratConditions,
    SorteContrat.accuseEnregistrementControle =>
      t.enseignant.profil.contratAccuse,
    SorteContrat.codeConduiteEnseignant =>
      t.enseignant.profil.contratCodeConduite,
    SorteContrat.cadreReligieuxEnseignant => t.recrutement.portail.elementCadre,
  };

  static String _date(DateTime quand) =>
      '${quand.day.toString().padLeft(2, '0')}/'
      '${quand.month.toString().padLeft(2, '0')}/${quand.year}';
}
