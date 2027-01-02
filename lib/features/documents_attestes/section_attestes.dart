// « Autres documents », sous la carte de membre : les engagements signes de la
// personne et le certificat d'inscription d'un eleve (lui-meme s'il est adulte,
// son tuteur, la direction). Rien ne s'affiche quand il n'y a rien a imprimer.
// Puis les contrats complets, et les papiers qu'un enseignant demande pour ses
// demarches. La meme feuille sert au recu d'un paiement, depuis la page
// Paiements.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/capacites/port_paiements_foyer.dart' show PaiementFoyer;
import '../../core/contrats/contrats.dart';
import '../../core/documents/carte_membre.dart';
import '../../core/documents/documents_attestes.dart';
import '../../core/documents/impression.dart';
import '../../core/documents/sortie_papier.dart';
import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/tc_bibliotheque/contenu_arabe.dart' show contientArabe;
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/champ_date.dart' show horlogeFormulairesProvider;
import '../../core/widgets/choice_card_group.dart';
import '../../core/widgets/controle_segmente.dart';
import '../../core/widgets/groupe_reglages.dart';
import '../../core/widgets/section_header.dart';
import '../carte_membre/preparation_carte.dart' show motsCarteProvider;
import '../carte_membre/textes_carte.dart' show dateCarte;
import '../compte/donnees_compte.dart' show paiementsFoyerProvider;
import '../contrats/contrat_signe.dart' show aSesChamps, champsDuPapier;
import '../contrats/ligne_contrat.dart' show contratFermeEnMagasin;
import '../contrats/texte_contrat.dart' show nomPiece;
import '../exporter/papiers_prets.dart' show LienPapier;
// Le dessin (portes, QR, mise en pages) ne se charge qu'au moment de creer un
// document : la page Paiements et les fiches n'en portent pas le poids.
import 'dessin_attestes.dart' deferred as dessin;
import 'textes_attestes.dart';

/// Les cles de la section, pour les tests.
abstract final class ClesAttestes {
  /// La ligne de la fiche de l'eleve.
  static const Key fiche = ValueKey<String>('atteste-fiche');

  /// La ligne du certificat.
  static const Key certificat = ValueKey<String>('atteste-certificat');

  /// La ligne d'un engagement.
  static Key engagement(String sorte, String version) =>
      ValueKey<String>('atteste-$sorte-$version');

  /// La ligne d'un contrat complet, ou de l'une de ses annexes.
  static Key contrat(String version, PieceContrat piece) =>
      ValueKey<String>('atteste-contrat-$version-${piece.name}');

  /// La ligne d'un papier pour une demarche.
  static Key papier(PapierDemarche p) =>
      ValueKey<String>('atteste-papier-${p.name}');

  /// Une information ajoutee au papier.
  static Key champ(ChampPapier c) =>
      ValueKey<String>('atteste-champ-${c.valeurBase}');

  /// Une periode, en mois ; `null` : depuis le debut.
  static Key periode(int? mois) =>
      ValueKey<String>('atteste-periode-${mois ?? 'tout'}');

  /// « Télécharger le PDF ».
  static const Key pdf = ValueKey<String>('atteste-pdf');

  /// « Imprimer ».
  static const Key imprimer = ValueKey<String>('atteste-imprimer');
}

/// Ce que la personne a choisi avant de creer un document.
typedef ChoixDocument = ({
  LangueCarte langue,
  Set<ChampPapier> champs,
  DateTime? du,
  DateTime? au,
});

/// Ouvre la feuille d'un document : sa langue, ce que l'on peut y ajouter, puis
/// le PDF ou l'imprimante. [depuis] : le premier mois d'un releve, qui se cree
/// alors sur une periode. [suite] : ce qui suit le document dans la feuille (le
/// remboursement, sous le recu d'un paiement).
void ouvrirFeuilleDocument(
  BuildContext context, {
  required String titre,
  required List<LangueCarte> langues,
  required Future<DocumentAtteste> Function(ChoixDocument choix) emettre,
  Set<ChampPapier> Function(WidgetRef ref)? champsPossibles,
  DateTime? depuis,
  Widget? suite,
}) => unawaited(
  AppBottomSheet.ouvrir<void>(
    context,
    titre: titre,
    gardeSaisie: false,
    constructeur: (BuildContext _) => _FeuilleDocument(
      titre: titre,
      langues: langues,
      emettre: emettre,
      champsPossibles: champsPossibles,
      depuis: depuis,
      suite: suite,
    ),
  ),
);

/// Ce qui ouvre le recu de [paiement] ; `null` quand le serveur n'en a pas.
/// [suite] suit le recu dans la meme feuille.
VoidCallback? ouvertureDuRecu(
  BuildContext context,
  WidgetRef ref,
  PaiementFoyer paiement, {
  Widget? suite,
}) {
  final PortDocumentsAttestes? port = ref.watch(portDocumentsAttestesProvider);
  if (port == null || !paiement.justificatifDisponible) return null;
  return () => ouvrirFeuilleDocument(
    context,
    titre: t.documentsAttestes.recu.titre,
    langues: LangueCarte.values,
    emettre: (ChoixDocument c) =>
        port.recu(paiementId: paiement.id, langue: c.langue),
    suite: suite,
  );
}

/// Les recus des derniers paiements du foyer, pour la feuille « Exporter » :
/// ceux que le serveur a, du plus recent au plus ancien.
List<LienPapier> liensDesRecus(BuildContext context, WidgetRef ref) {
  final List<LienPapier> liens = <LienPapier>[];
  for (final PaiementFoyer p
      in ref.watch(paiementsFoyerProvider(null)).value?.lignes ??
          const <PaiementFoyer>[]) {
    if (ouvertureDuRecu(context, ref, p) case final VoidCallback ouvrir) {
      liens.add((
        cle: 'recu-${p.id}',
        libelle: t.exporter.recuDu(date: dateCarte(t, p.date.toLocal())),
        ouvrir: ouvrir,
      ));
      if (liens.length == 6) break;
    }
  }
  return liens;
}

/// Le certificat d'inscription de [personneId], pour la feuille « Exporter » :
/// seulement quand le serveur dit qu'il existe.
List<LienPapier> lienDuCertificat(
  BuildContext context,
  WidgetRef ref, {
  required String personneId,
  required String? demandee,
}) {
  final DocumentsPersonne? d = ref
      .watch(documentsPersonneProvider(demandee))
      .value;
  final PortDocumentsAttestes? port = ref.watch(portDocumentsAttestesProvider);
  if (d == null || port == null || !d.certificat || d.classe == null) {
    return const <LienPapier>[];
  }
  return <LienPapier>[
    (
      cle: 'certificat',
      libelle: t.documentsAttestes.certificat.titre,
      ouvrir: () => ouvrirFeuilleDocument(
        context,
        titre: t.documentsAttestes.certificat.titre,
        langues: LangueCarte.values,
        emettre: (ChoixDocument c) =>
            port.certificat(eleveId: personneId, langue: c.langue),
      ),
    ),
  ];
}

/// Les autres documents de [personneId] ; [demandee] est nulle pour soi.
class SectionDocumentsAttestes extends ConsumerWidget {
  /// Cree la section.
  const SectionDocumentsAttestes({
    required this.personneId,
    required this.demandee,
    this.fiche,
    super.key,
  });

  /// Ouvre la fiche de l'eleve, pour la direction ; `null` ailleurs.
  final VoidCallback? fiche;

  /// La personne.
  final String personneId;

  /// Ce que la page a demande au serveur.
  final String? demandee;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<LigneRubrique> documents = _documents(context, ref);
    final List<LigneRubrique> papiers = _papiers(context, ref);
    if (documents.isEmpty && papiers.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.section),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (documents.isNotEmpty) ...<Widget>[
            SectionHeader(titre: t.documentsAttestes.section),
            Ecart.vMd,
            GroupeReglages(lignes: documents),
          ],
          if (documents.isNotEmpty && papiers.isNotEmpty) Ecart.vXl,
          if (papiers.isNotEmpty) ...<Widget>[
            SectionHeader(titre: t.contrats.papiers.section),
            Ecart.vMd,
            GroupeReglages(lignes: papiers),
          ],
        ],
      ),
    );
  }

  List<LigneRubrique> _documents(BuildContext context, WidgetRef ref) {
    final DocumentsPersonne? d = ref
        .watch(documentsPersonneProvider(demandee))
        .value;
    final PortDocumentsAttestes? port = ref.watch(
      portDocumentsAttestesProvider,
    );
    final k = t.documentsAttestes;
    return <LigneRubrique>[
      if (fiche case final VoidCallback ouvrirFiche)
        LigneRubrique(
          cle: ClesAttestes.fiche,
          icone: AppIcons.personne,
          libelle: t.fichePartage.ligne,
          legende: t.fichePartage.ligneDetail,
          onPress: ouvrirFiche,
        ),
      // Le certificat se prend dans « Exporter », en haut ; sans classe, la
      // page dit quoi faire.
      if (d != null && port != null && d.certificat && d.classe == null)
        // Une ligne qui informe : rien a presser, rien de grise.
        LigneRubrique(
          cle: ClesAttestes.certificat,
          icone: AppIcons.dossiers,
          libelle: k.certificat.titre,
          legende: k.certificat.sansClasse,
        ),
      ..._contrats(context, ref),
      if (d != null && port != null)
        for (final EngagementSigne e in d.engagements)
          _ligneEngagement(context, e, port),
    ];
  }

  /// Les contrats complets : celui qui vaut avec ses annexes, puis ceux qu'il a
  /// remplaces.
  List<LigneRubrique> _contrats(BuildContext context, WidgetRef ref) {
    final PortContrats? port = ref.watch(portContratsProvider);
    if (port == null) return const <LigneRubrique>[];
    final List<ContratSigne> contrats =
        ref.watch(contratsPersonneProvider(demandee)).value?.contrats ??
        const <ContratSigne>[];
    return <LigneRubrique>[
      for (final ContratSigne c in contrats)
        if (!contratFermeEnMagasin(c.sorte))
          for (final PieceContrat p in c.pieces)
            if (p == PieceContrat.contrat ||
                c.etat != EtatContratSigne.remplace)
              _ligneContrat(context, port, c, p),
    ];
  }

  LigneRubrique _ligneContrat(
    BuildContext context,
    PortContrats port,
    ContratSigne c,
    PieceContrat piece,
  ) {
    final String titre = piece == PieceContrat.contrat
        ? titreEngagement(t, c.sorte.valeurBase)
        : nomPiece(piece);
    final String date = dateCarte(t, c.signeLe.toLocal());
    return LigneRubrique(
      cle: ClesAttestes.contrat(c.version, piece),
      icone: AppIcons.fichierPdf,
      libelle: titre,
      legende: piece == PieceContrat.contrat
          ? t.contrats.signe.detail(date: date, version: c.version)
          : t.contrats.signe.annexe(date: date),
      onPress: () => ouvrirFeuilleDocument(
        context,
        titre: titre,
        langues: c.langues,
        champsPossibles: aSesChamps(c, piece) ? _sesChamps : null,
        emettre: (ChoixDocument x) => port.imprimer(
          contratId: c.id,
          piece: piece,
          langue: x.langue,
          champs: x.champs,
        ),
      ),
    );
  }

  /// Seule la personne elle-meme choisit d'ajouter ses informations.
  Set<ChampPapier> Function(WidgetRef ref)? get _sesChamps =>
      demandee == null ? champsDuPapier : null;

  List<LigneRubrique> _papiers(BuildContext context, WidgetRef ref) {
    final PortContrats? port = ref.watch(portContratsProvider);
    if (port == null) return const <LigneRubrique>[];
    final ContratsPersonne? c = ref
        .watch(contratsPersonneProvider(demandee))
        .value;
    if (c == null) return const <LigneRubrique>[];
    final k = t.contrats.papiers;
    return <LigneRubrique>[
      for (final PapierDemarche p in c.papiers)
        switch (p) {
          PapierDemarche.attestation => _lignePapier(
            context,
            port,
            p,
            k.attestation,
            k.attestationDetail,
            null,
          ),
          PapierDemarche.activite => _lignePapier(
            context,
            port,
            p,
            k.activite,
            k.activiteDetail,
            c.activiteDepuis,
          ),
          PapierDemarche.versements => _lignePapier(
            context,
            port,
            p,
            k.versements,
            k.versementsDetail,
            c.versementsDepuis,
          ),
        },
    ];
  }

  LigneRubrique _lignePapier(
    BuildContext context,
    PortContrats port,
    PapierDemarche papier,
    String titre,
    String detail,
    DateTime? depuis,
  ) => LigneRubrique(
    cle: ClesAttestes.papier(papier),
    icone: AppIcons.fichierPdf,
    libelle: titre,
    legende: detail,
    onPress: () => ouvrirFeuilleDocument(
      context,
      titre: titre,
      langues: LangueCarte.values,
      champsPossibles: _sesChamps,
      depuis: depuis,
      emettre: (ChoixDocument x) => port.papier(
        personneId: personneId,
        papier: papier,
        langue: x.langue,
        du: x.du,
        au: x.au,
        champs: x.champs,
      ),
    ),
  );

  LigneRubrique _ligneEngagement(
    BuildContext context,
    EngagementSigne e,
    PortDocumentsAttestes port,
  ) {
    final k = t.documentsAttestes.engagement;
    final String titre = titreEngagement(t, e.sorte);
    final String date = dateCarte(t, e.signeLe.toLocal());
    if (e.langues.isEmpty) {
      return LigneRubrique(
        cle: ClesAttestes.engagement(e.sorte, e.version),
        icone: AppIcons.fichierPdf,
        libelle: titre,
        legende: k.sansTexte(date: date, version: e.version),
      );
    }
    return LigneRubrique(
      cle: ClesAttestes.engagement(e.sorte, e.version),
      icone: AppIcons.fichierPdf,
      libelle: titre,
      legende: k.detail(date: date, version: e.version),
      onPress: () => ouvrirFeuilleDocument(
        context,
        titre: titre,
        langues: e.langues,
        emettre: (ChoixDocument c) => port.engagement(
          personneId: personneId,
          sorte: e.sorte,
          version: e.version,
          langue: c.langue,
        ),
      ),
    );
  }
}

/// La langue du document, puis le PDF ou l'imprimante.
class _FeuilleDocument extends ConsumerStatefulWidget {
  const _FeuilleDocument({
    required this.titre,
    required this.langues,
    required this.emettre,
    required this.champsPossibles,
    required this.depuis,
    required this.suite,
  });

  final String titre;
  final List<LangueCarte> langues;
  final Future<DocumentAtteste> Function(ChoixDocument choix) emettre;
  final Set<ChampPapier> Function(WidgetRef ref)? champsPossibles;
  final DateTime? depuis;
  final Widget? suite;

  @override
  ConsumerState<_FeuilleDocument> createState() => _EtatFeuilleDocument();
}

class _EtatFeuilleDocument extends ConsumerState<_FeuilleDocument> {
  late LangueCarte _langue = widget.langues.firstWhere(
    (LangueCarte l) => l.name == LocaleSettings.currentLocale.languageCode,
    orElse: () => widget.langues.first,
  );
  Key? _enCours;
  final Set<ChampPapier> _champs = <ChampPapier>{};

  /// Les derniers mois d'un releve ; `null` : depuis le debut.
  int? _mois = _periodes.first;
  static const List<int?> _periodes = <int?>[3, 6, 12, null];

  ChoixDocument get _choix {
    final Set<ChampPapier> champs = <ChampPapier>{..._champs};
    final DateTime? depuis = widget.depuis;
    if (depuis == null) {
      return (langue: _langue, champs: champs, du: null, au: null);
    }
    final DateTime jour = ref.read(horlogeFormulairesProvider)();
    final DateTime voulu = switch (_mois) {
      final int m => DateTime(jour.year, jour.month - m + 1),
      null => depuis,
    };
    return (
      langue: _langue,
      champs: champs,
      du: voulu.isBefore(depuis) ? depuis : voulu,
      au: DateTime(jour.year, jour.month),
    );
  }

  Future<void> _sortir(Key geste) async {
    if (_enCours != null) return;
    setState(() => _enCours = geste);
    final AvisEphemereControleur avis = ref.read(avisEphemereProvider.notifier);
    final k = t.documentsAttestes;
    try {
      final DocumentAtteste d = await widget.emettre(_choix);
      final Traductions mots = await ref.read(
        motsCarteProvider((
          langue: d.langue,
          arabe:
              d.langue == LangueCarte.ar ||
              contientArabe('${d.nomComplet} ${d.texte ?? ''}'),
        )).future,
      );
      if (!mounted) return;
      await dessin.loadLibrary();
      if (!mounted) return;
      final PapierASortir papier = dessin.papierDe(
        d,
        mots,
        titre: '${widget.titre}, ${d.nomComplet}',
      );
      if (geste == ClesAttestes.pdf) {
        final bool fait = await enregistrerEnPdf(
          ref,
          papier,
          nom: 'rewayah-${d.fait('matricule')}-${d.codeLisible}.pdf',
        );
        if (fait) avis.reussite(k.fait.pdf);
      } else {
        await imprimerPapier(ref, papier);
        avis.reussite(k.fait.impression);
      }
    } on Object catch (e) {
      avis.echec(switch (e) {
        CarteRefusee(raison: RefusCarte.acces) => k.echec.acces,
        CarteRefusee(raison: RefusCarte.pasMembre) =>
          widget.depuis == null ? k.echec.introuvable : t.contrats.papiers.vide,
        CarteRefusee(raison: RefusCarte.tropDeCartes) => k.echec.trop,
        _ => k.echec.panne,
      });
    } finally {
      if (mounted) setState(() => _enCours = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = t.documentsAttestes;
    final TextTheme textes = Theme.of(context).textTheme;
    final langues = t.carteMembre.langues;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (widget.langues.length > 1) ...<Widget>[
          Text(k.langue, style: textes.titleSmall),
          Ecart.vSm,
          ControleSegmente<LangueCarte>(
            rectangle: true,
            valeur: _langue,
            segments: <Segment<LangueCarte>>[
              for (final LangueCarte l in widget.langues)
                Segment<LangueCarte>(
                  valeur: l,
                  libelle: switch (l) {
                    LangueCarte.fr => langues.fr,
                    LangueCarte.en => langues.en,
                    LangueCarte.ar => langues.ar,
                  },
                ),
            ],
            onChange: (LangueCarte l) => setState(() => _langue = l),
          ),
          Ecart.vXl,
        ],
        if (widget.depuis != null) ..._periode(textes),
        ..._ajouts(textes),
        ActionPrincipale(
          key: ClesAttestes.pdf,
          libelle: k.pdf,
          enCours: _enCours == ClesAttestes.pdf,
          onPress: () => unawaited(_sortir(ClesAttestes.pdf)),
        ),
        if (ref.watch(imprimerPagesProvider) != null) ...<Widget>[
          Ecart.vMd,
          ActionPrincipale(
            key: ClesAttestes.imprimer,
            libelle: k.imprimer,
            niveau: NiveauAction.secondaire,
            enCours: _enCours == ClesAttestes.imprimer,
            onPress: () => unawaited(_sortir(ClesAttestes.imprimer)),
          ),
        ],
        Ecart.vLg,
        Text(
          k.code,
          style: AppPalette.of(context).inkMuted
              .applyTo(textes.bodyMedium ?? const TextStyle()),
        ),
        if (widget.suite case final Widget suite) ...<Widget>[Ecart.vXl, suite],
      ],
    );
  }

  List<Widget> _periode(TextTheme textes) {
    final p = t.contrats.papiers;
    return <Widget>[
      Text(p.periode, style: textes.titleSmall),
      Ecart.vSm,
      ChoiceCardGroup(
        autoriserSaisieLibre: false,
        compacte: true,
        valeurInitiale: ReponseChoix(valeurs: <String>{'$_mois'}),
        options: <OptionChoix>[
          for (final int? m in _periodes)
            OptionChoix(
              cle: ClesAttestes.periode(m),
              valeur: '$m',
              libelle: switch (m) {
                3 => p.troisMois,
                6 => p.sixMois,
                12 => p.douzeMois,
                _ => p.tout,
              },
            ),
        ],
        onChange: (ReponseChoix r) =>
            setState(() => _mois = int.tryParse(r.valeurs.firstOrNull ?? '')),
      ),
      Ecart.vXl,
    ];
  }

  List<Widget> _ajouts(TextTheme textes) {
    final Set<ChampPapier> possibles =
        widget.champsPossibles?.call(ref) ?? const <ChampPapier>{};
    if (possibles.isEmpty) return const <Widget>[];
    final p = t.contrats.papiers;
    return <Widget>[
      Text(p.ajouter, style: textes.titleSmall),
      Ecart.vSm,
      GroupeReglages(
        lignes: <LigneRubrique>[
          for (final ChampPapier c in possibles)
            LigneRubrique(
              cle: ClesAttestes.champ(c),
              libelle: switch (c) {
                ChampPapier.pays => p.champs.pays,
                ChampPapier.naissance => p.champs.naissance,
                ChampPapier.nationalite => p.champs.nationalite,
                ChampPapier.adresse => p.champs.adresse,
                ChampPapier.pieceFin => p.champs.pieceFin,
              },
              cochee: _champs.contains(c),
              onPress: () => setState(
                () => _champs.contains(c) ? _champs.remove(c) : _champs.add(c),
              ),
            ),
        ],
      ),
      Ecart.vXl,
    ];
  }
}
