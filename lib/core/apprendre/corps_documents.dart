/// Le corps de la Bibliotheque, **le meme pour l'eleve, le parent et
/// l'enseignant** : les documents d'un rayon en grille de couvertures (par
/// defaut) ou en liste, et la rangee de commandes qui choisit.
///
/// - Une couverture, un titre, une description : ni le type d'un document
///   ordinaire (« Document », « Leçon » ne disent rien a personne), ni un etat
///   qui ne sert pas. Un audio, une video et un lien se disent, eux : on
///   s'attend a entendre, a voir ou a sortir de l'application.
/// - En liste, une description longue s'arrete a deux lignes : la ligne ouvre
///   deja le document, jamais un bouton dans un bouton ; la grille et le
///   lecteur d'ecran la donnent entiere.
/// - Passer de l'une a l'autre fait **glisser** les couvertures a leur nouvelle
///   place ([Reagencement]).
/// - Ici, rien ne defile : ces rangees se posent dans la page.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show SliverConstraints;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../accessibilite/texte_sans_coupure.dart';
import '../fraicheur/avis_ephemere.dart' show avisEphemereProvider;
import '../i18n/strings.g.dart';
import '../icons/app_icons.dart';
import '../mouvement/apparition_douce.dart';
import '../mouvement/reagencement.dart';
import '../tc_bibliotheque/contenu_arabe.dart';
import '../tc_bibliotheque/library_resource.dart'
    show RayonBibliotheque, codeRayonCours, codeRayonPlusLoin;
import '../tc_bibliotheque/ouvrir_ressource.dart' show aSonLecteurProvider;
import '../theme/app_gabarit.dart';
import '../theme/app_metriques.dart';
import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../widgets/app_card.dart';
import '../widgets/bouton_icone.dart';
import '../widgets/controle_segmente.dart';
import '../widgets/couverture_support.dart' show CouvertureSupport;
import '../widgets/filter_pill.dart';
import '../widgets/pile_cartes.dart';
import '../widgets/pressable.dart';
import '../widgets/rangee_filtres.dart';
import '../widgets/skeleton.dart';
import '../widgets/status_pill.dart';
import 'affichage_planche.dart';
import 'document_planche.dart';
import 'vignette_document.dart';

/// Le libelle d'un type de document, pour le filtre.
String libelleTypeDocument(TypeDocumentPlanche type) {
  final c = t.apprendre.bibliotheque.type;
  return switch (type) {
    TypeDocumentPlanche.document => c.document,
    TypeDocumentPlanche.audio => c.audio,
    TypeDocumentPlanche.video => c.video,
    TypeDocumentPlanche.lienExterne => c.lienExterne,
    TypeDocumentPlanche.jeu => t.livresClasse.niveaux.catalogue.type,
  };
}

/// Le titre d'un rayon : celui du serveur quand il est connu (donnee, jamais un
/// ecran), sinon le texte ecrit (les memes mots). Le serveur ne porte que le
/// francais et l'arabe : les autres langues lisent les textes de l'application.
String titreRayon(RayonPlanche rayon, List<RayonBibliotheque> duServeur) {
  final c = t.apprendre.bibliotheque;
  final (String? code, String ecrit) = switch (rayon) {
    RayonPlanche.pourCetteClasse => (null, c.rayonClasse),
    RayonPlanche.documentsDesCours => (codeRayonCours, c.rayonCours),
    RayonPlanche.jeux => (null, t.livresClasse.niveaux.catalogue.rayon),
    RayonPlanche.pourAllerPlusLoin => (codeRayonPlusLoin, c.rayonPlusLoin),
  };
  final String langue = LocaleSettings.currentLocale.languageCode;
  if (code == null || (langue != 'fr' && langue != 'ar')) return ecrit;
  return duServeur
          .where((RayonBibliotheque r) => r.code == code)
          .map((RayonBibliotheque r) => r.titrePour(langue))
          .where((String titre) => titre.isNotEmpty)
          .firstOrNull ??
      ecrit;
}

/// Le type quand il aide a choisir, `null` pour un document ordinaire.
String? _typeUtile(TypeDocumentPlanche type) =>
    type == TypeDocumentPlanche.document ? null : libelleTypeDocument(type);

/// Les types presents dans [documents], dans l'ordre du filtre.
List<TypeDocumentPlanche> typesPresents(Iterable<DocumentPlanche> documents) =>
    <TypeDocumentPlanche>[
      for (final TypeDocumentPlanche type in TypeDocumentPlanche.values)
        if (documents.any((DocumentPlanche d) => d.type == type)) type,
    ];

/// Les cles du corps commun.
abstract final class ClesDocuments {
  /// Le choix « Grille ».
  static const Key grille = ValueKey<String>('planche-affichage-grille');

  /// Le choix « Liste ».
  static const Key liste = ValueKey<String>('planche-affichage-liste');

  /// Une tuile, une ligne ou une carte de lien.
  static Key document(String id) => ValueKey<String>('planche-doc-$id');
}

/// Ce que font les documents quand on les touche.
@immutable
class GestesDocuments {
  /// Cree les gestes.
  const GestesDocuments({
    required this.ouvrir,
    required this.details,
    this.enOuverture,
  });

  /// Ouvre un document.
  final Future<void> Function(DocumentPlanche) ouvrir;

  /// Ouvre la page d'un document que sa couverture, elle, ouvre directement.
  final void Function(DocumentPlanche) details;

  /// L'identifiant du document en train de s'ouvrir, ou `null`.
  final String? enOuverture;
}

/// Grille ou liste : l'option choisie est pleine, l'autre au repos.
class BasculeAffichage extends ConsumerWidget {
  /// Cree la bascule.
  const BasculeAffichage({super.key});

  /// Deux cibles de 48, et la marge de la piste.
  static const double largeur = AppPage.hauteurChoix;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = t.apprendre.bibliotheque.affichage;
    return Semantics(
      container: true,
      label: c.libelle,
      child: SizedBox(
        width: largeur,
        child: ControleSegmente<AffichagePlanche>(
          iconesSeules: true,
          segments: <Segment<AffichagePlanche>>[
            Segment<AffichagePlanche>(
              cle: ClesDocuments.grille,
              valeur: AffichagePlanche.grille,
              libelle: c.grille,
              icone: AppIcons.grille,
            ),
            Segment<AffichagePlanche>(
              cle: ClesDocuments.liste,
              valeur: AffichagePlanche.liste,
              libelle: c.liste,
              icone: AppIcons.liste,
            ),
          ],
          valeur: ref.watch(affichagePlancheProvider),
          onChange: (AffichagePlanche choix) => Reagencement.autour(
            context,
            () => ref.read(affichagePlancheProvider.notifier).choisir(choix),
          ),
        ),
      ),
    );
  }
}

/// La rangee de commandes : les filtres par type quand il y a au moins deux
/// types, [autres], puis grille ou liste.
class CommandesDocuments extends StatelessWidget {
  /// Cree la rangee.
  const CommandesDocuments({
    required this.presents,
    required this.retenus,
    required this.onBasculer,
    super.key,
    this.autres = const <Widget>[],
  });

  /// Les types presents ; un seul n'est pas un choix.
  final List<TypeDocumentPlanche> presents;

  /// Les types retenus.
  final Set<TypeDocumentPlanche> retenus;

  /// Retient ou relache un type.
  final ValueChanged<TypeDocumentPlanche> onBasculer;

  /// D'autres filtres, apres les types.
  final List<Widget> autres;

  @override
  Widget build(BuildContext context) {
    final List<Widget> filtres = <Widget>[
      if (presents.length >= 2)
        for (final TypeDocumentPlanche type in presents)
          FilterPill(
            libelle: libelleTypeDocument(type),
            retenue: retenus.contains(type),
            onPress: () => onBasculer(type),
          ),
      ...autres,
    ];
    const Widget bascule = BasculeAffichage();
    if (filtres.isEmpty) {
      return const Align(
        alignment: AlignmentDirectional.centerEnd,
        child: bascule,
      );
    }
    final Widget rangee = Semantics(
      container: true,
      label: t.apprendre.bibliotheque.filtres.libelle,
      child: RangeeFiltres(filtres: filtres),
    );
    // Au telephone, les filtres gardent toute la largeur (a cote de la bascule
    // il ne resterait de place que pour une puce) ; la bascule passe au-dessus,
    // a la fin de la ligne. Des la tablette, tout tient sur une rangee.
    if (AppGabarit.de(context) == Gabarit.mobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Align(
            alignment: AlignmentDirectional.centerEnd,
            child: bascule,
          ),
          Ecart.vSm,
          rangee,
        ],
      );
    }
    return Row(
      children: <Widget>[
        Expanded(child: rangee),
        Ecart.hMd,
        bascule,
      ],
    );
  }
}

/// Les documents d'un rayon, en rangees : une ligne par document, ou des
/// rangees de couvertures puis les petites cartes des liens.
class CorpsDocuments extends ConsumerWidget {
  /// Le corps d'un rayon, d'un seul bloc.
  const CorpsDocuments({
    required this.documents,
    required this.rayon,
    required this.gestes,
    super.key,
    this.premierRang = 0,
  }) : enSliver = false,
       apercu = false,
       attente = false,
       sousLeTitre = null;

  /// Une seule rangee de couvertures et leurs titres, autant qu'il en tient : un
  /// apercu de la Bibliotheque, pose dans une carte de l'accueil. Toujours en
  /// couvertures, quel que soit le choix grille ou liste.
  const CorpsDocuments.apercu({
    required this.documents,
    required this.rayon,
    required this.gestes,
    super.key,
    this.attente = false,
    this.sousLeTitre,
  }) : premierRang = 0,
       enSliver = false,
       apercu = true;

  /// Le meme corps dans une page en `slivers` : seules les rangees qui se voient
  /// montent a l'ecran, et le defilement n'en recalcule aucune (un catalogue peut
  /// compter des centaines de documents).
  const CorpsDocuments.sliver({
    required this.documents,
    required this.rayon,
    required this.gestes,
    super.key,
    this.premierRang = 0,
  }) : enSliver = true,
       apercu = false,
       attente = false,
       sousLeTitre = null;

  /// Les documents du rayon.
  final List<DocumentPlanche> documents;

  /// Le nom du rayon : un document peut etre dans deux rayons, chacun y a sa
  /// place.
  final String rayon;

  /// Ce que font les documents.
  final GestesDocuments gestes;

  /// Le rang du premier document dans la page.
  final int premierRang;

  /// Vrai dans une page en `slivers`.
  final bool enSliver;

  /// Vrai pour une seule rangee de couvertures ([CorpsDocuments.apercu]).
  final bool apercu;

  /// Vrai pendant la lecture : la forme des couvertures qui arrivent finit la
  /// rangee.
  final bool attente;

  /// Ce qui suit le titre d'un document de l'apercu (le haut-parleur du Coran).
  final Widget? Function(DocumentPlanche)? sousLeTitre;

  /// La largeur minimale d'une couverture d'un apercu : trois au telephone.
  static const double largeurMiniApercu = 88;

  /// La meme dans l'Interface guidee, ou les cibles sont plus grandes.
  static const double largeurMiniApercuGuide = 136;

  /// Les couvertures d'un apercu, au plus.
  static const int colonnesMaxApercu = 5;

  /// La largeur minimale d'une couverture au telephone : a 320, deux tiennent.
  static const double largeurMiniTuile = 128;

  /// Des la tablette, une couverture reste une couverture : elle ne remplit pas
  /// l'ecran.
  static const double largeurMiniTuileLarge = 200;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (apercu) return _Apercu(this);
    final AffichagePlanche affichage = ref.watch(affichagePlancheProvider);
    final TextScaler texte = MediaQuery.textScalerOf(context);
    final bool telephone = AppGabarit.de(context) == Gabarit.mobile;
    List<_Rangee> pour(double largeur) =>
        _rangees(affichage, largeur, texte: texte, telephone: telephone);
    if (enSliver) return _RangeesEnSliver(pour);
    return LayoutBuilder(
      builder: (BuildContext _, BoxConstraints c) {
        final List<_Rangee> rangees = pour(c.maxWidth);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (final (int i, _Rangee r) in rangees.indexed) ...<Widget>[
              r.cartes,
              if (i < rangees.length - 1) SizedBox(height: r.ensuite),
            ],
          ],
        );
      },
    );
  }

  List<_Rangee> _rangees(
    AffichagePlanche affichage,
    double largeur, {
    required TextScaler texte,
    required bool telephone,
  }) {
    int rang = premierRang;
    // Autant de cartes par rangee qu'il en tient (`AppGabarit.colonnes`).
    List<_Rangee> rangees(
      List<DocumentPlanche> groupe, {
      double minimum = AppGabarit.largeurMinCarte,
      int maximum = AppGabarit.colonnesMaxCartes,
      double ensuite = AppSpacing.xl,
      bool suitTexte = true,
    }) {
      final int colonnes = AppGabarit.colonnes(
        largeur,
        suitTexte ? texte : TextScaler.noScaling,
        minimum: minimum,
        maximum: maximum,
      );
      return <_Rangee>[
        for (int i = 0; i < groupe.length; i += colonnes)
          _Rangee(
            GrilleCartes(
              largeurMinimale: minimum,
              colonnesMax: maximum,
              suitTexte: suitTexte,
              children: <Widget>[
                for (final DocumentPlanche d in groupe.skip(i).take(colonnes))
                  _Element(
                    key: ClesDocuments.document(d.id),
                    document: d,
                    rayon: rayon,
                    gestes: gestes,
                    affichage: affichage,
                    rang: rang++,
                  ),
              ],
            ),
            ensuite,
          ),
      ];
    }

    if (affichage == AffichagePlanche.liste) {
      // Deux au plus : a trois, les descriptions se coupent.
      return rangees(documents, maximum: 2, ensuite: AppSpacing.lg);
    }
    final List<DocumentPlanche> tuiles = <DocumentPlanche>[];
    final List<DocumentPlanche> liens = <DocumentPlanche>[];
    final List<DocumentPlanche> aVenir = <DocumentPlanche>[];
    for (final DocumentPlanche d in documents) {
      (d.ouverture is Bientot
              ? aVenir
              : d.type == TypeDocumentPlanche.lienExterne
              ? liens
              : tuiles)
          .add(d);
    }
    // Les livres a venir finissent le rayon, sur leurs propres rangees : les
    // quatre ensemble, ou deux et deux ; jamais un seul a la ligne.
    final bool lesQuatre =
        !telephone &&
        AppGabarit.colonnes(
              largeur,
              TextScaler.noScaling,
              minimum: largeurMiniTuile,
              maximum: 4,
            ) ==
            4;
    return <_Rangee>[
      ...rangees(
        tuiles,
        minimum: telephone ? largeurMiniTuile : largeurMiniTuileLarge,
        maximum: telephone ? 2 : 4,
        suitTexte: false,
      ),
      ...rangees(liens),
      ...rangees(
        aVenir,
        minimum: largeurMiniTuile,
        maximum: lesQuatre ? 4 : 2,
        suitTexte: false,
      ),
    ];
  }
}

/// La rangee de [CorpsDocuments.apercu].
class _Apercu extends StatelessWidget {
  const _Apercu(this.corps);

  final CorpsDocuments corps;

  @override
  Widget build(BuildContext context) {
    final double minimum = AppMetriques.of(context).estEnfant
        ? CorpsDocuments.largeurMiniApercuGuide
        : CorpsDocuments.largeurMiniApercu;
    return LayoutBuilder(
      builder: (BuildContext _, BoxConstraints c) {
        final int colonnes = AppGabarit.colonnes(
          c.maxWidth,
          TextScaler.noScaling,
          minimum: minimum,
          maximum: CorpsDocuments.colonnesMaxApercu,
        );
        final List<DocumentPlanche> vus = corps.documents
            .take(colonnes)
            .toList();
        return GrilleCartes(
          largeurMinimale: minimum,
          colonnesMax: CorpsDocuments.colonnesMaxApercu,
          suitTexte: false,
          children: <Widget>[
            for (final DocumentPlanche d in vus)
              _TuileApercu(
                key: ClesDocuments.document(d.id),
                document: d,
                gestes: corps.gestes,
                dessous: corps.sousLeTitre?.call(d),
              ),
            if (corps.attente)
              for (int i = vus.length; i < colonnes; i++)
                // La rangee est aussi haute que le Coran et son titre : la forme
                // reste celle d'une couverture.
                Align(
                  alignment: Alignment.topCenter,
                  heightFactor: 1,
                  child: AspectRatio(
                    aspectRatio: CouvertureSupport.rapport,
                    child: LayoutBuilder(
                      builder: (BuildContext _, BoxConstraints c) =>
                          Skeleton(hauteur: c.maxHeight),
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }
}

/// Une couverture de l'apercu et son titre, sans la description ni la page du
/// document : elles sont dans la Bibliotheque.
class _TuileApercu extends StatelessWidget {
  const _TuileApercu({
    required this.document,
    required this.gestes,
    super.key,
    this.dessous,
  });

  final DocumentPlanche document;
  final GestesDocuments gestes;
  final Widget? dessous;

  @override
  Widget build(BuildContext context) {
    final Widget tuile = _TuileDocument(
      document,
      couverture: VignetteDocument(document: document),
      ouvrir: gestes.ouvrir,
      courte: true,
    );
    final Widget? dessous = this.dessous;
    if (dessous == null) return tuile;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[tuile, dessous],
    );
  }
}

/// Les rangees d'une page en `slivers`. Le defilement change les contraintes a
/// chaque image : elles ne se recalculent que si la largeur change, ou si le
/// corps se refait (d'autres documents, l'autre affichage).
class _RangeesEnSliver extends StatefulWidget {
  const _RangeesEnSliver(this.pour);

  /// Les rangees d'une largeur.
  final List<_Rangee> Function(double largeur) pour;

  @override
  State<_RangeesEnSliver> createState() => _RangeesEnSliverEtat();
}

class _RangeesEnSliverEtat extends State<_RangeesEnSliver> {
  double? _largeur;
  Widget? _liste;

  @override
  void didUpdateWidget(_RangeesEnSliver ancien) {
    super.didUpdateWidget(ancien);
    _liste = null;
  }

  Widget _listeDe(BuildContext _, SliverConstraints c) {
    final Widget? faite = _liste;
    if (faite != null && _largeur == c.crossAxisExtent) return faite;
    _largeur = c.crossAxisExtent;
    final List<_Rangee> rangees = widget.pour(c.crossAxisExtent);
    return _liste = SliverList.separated(
      itemCount: rangees.length,
      separatorBuilder: (BuildContext _, int i) =>
          SizedBox(height: rangees[i].ensuite),
      itemBuilder: (BuildContext _, int i) => rangees[i].cartes,
    );
  }

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(builder: _listeDe);
}

/// Une rangee de cartes, et l'espace avant la suivante.
class _Rangee {
  const _Rangee(this.cartes, this.ensuite);

  final Widget cartes;
  final double ensuite;
}

/// Un document, dans sa forme : une tuile, une ligne, ou la carte d'un lien.
class _Element extends ConsumerWidget {
  const _Element({
    required this.document,
    required this.rayon,
    required this.gestes,
    required this.affichage,
    required this.rang,
    super.key,
  });

  final DocumentPlanche document;
  final String rayon;
  final GestesDocuments gestes;
  final AffichagePlanche affichage;
  final int rang;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DocumentPlanche d = document;
    final Future<void> Function(DocumentPlanche) ouvrir = d.ouverture is Bientot
        ? (DocumentPlanche _) async => ref
              .read(avisEphemereProvider.notifier)
              .dire(t.apprendre.bibliotheque.aVenir.phrase)
        : gestes.ouvrir;
    final Widget contenu;
    if (d.type == TypeDocumentPlanche.lienExterne) {
      contenu = _CarteLien(document: d, ouvrir: ouvrir);
    } else {
      final bool enGrille = affichage == AffichagePlanche.grille;
      final Widget couverture = Glisse(
        nom: (rayon, d.id),
        child: VignetteDocument(document: d, compacte: !enGrille),
      );
      contenu = _AvecDetails(
        document: d,
        gestes: gestes,
        surCouverture: enGrille,
        carte: (bool placeDuBouton) => enGrille
            ? _TuileDocument(d, couverture: couverture, ouvrir: ouvrir)
            : LigneDocument(
                d,
                couverture: couverture,
                ouvrir: ouvrir,
                placeDuBouton: placeDuBouton,
              ),
      );
    }
    return FonduDePlace(
      // L'apparition en decale ne se joue qu'a l'arrivee sur la page.
      child: Reagencement.dejaFait(context)
          ? contenu
          : ElementEchelonne(index: rang, child: contenu),
    );
  }
}

String _semantiqueDocument(DocumentPlanche d) {
  final String? type = _typeUtile(d.type);
  return <String>[
    type == null
        ? d.titre
        : t.apprendre.bibliotheque.carte.document(titre: d.titre, type: type),
    ?d.description,
    ?d.lecture,
    ?d.horsLigne?.libelle,
    ?d.raisonIndisponible,
  ].join('. ');
}

/// Un document qui s'ouvre d'un toucher garde sa page (son niveau, sa copie,
/// hors ligne) derriere un petit bouton : pose sur la couverture d'une tuile, au
/// bout d'une ligne, dans sa carte. Les autres documents n'en ont pas : leur
/// carte y mene deja.
class _AvecDetails extends ConsumerWidget {
  const _AvecDetails({
    required this.document,
    required this.gestes,
    required this.surCouverture,
    required this.carte,
  });

  final DocumentPlanche document;
  final GestesDocuments gestes;
  final bool surCouverture;

  /// La carte ; vrai quand le bouton se pose dessus : son texte lui garde la
  /// place.
  final Widget Function(bool placeDuBouton) carte;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool direct = switch (document.ouverture) {
      OuvrirDansLApplication(:final String? version) => version != null,
      Bientot() => false,
    };
    if (!direct ||
        document.raisonIndisponible != null ||
        ref.watch(aSonLecteurProvider)(document.id)) {
      return carte(false);
    }
    final Widget bouton = BoutonIcone(
      icone: AppIcons.info,
      forme: surCouverture ? FormeBoutonIcone.disque : FormeBoutonIcone.nue,
      enCours: gestes.enOuverture == document.id,
      libelle: t.tc.bibliotheque.action.details(titre: document.titre),
      infobulle: t.tc.bibliotheque.action.detailsCourt,
      onPress: () => gestes.details(document),
    );
    return Stack(
      fit: StackFit.passthrough,
      children: <Widget>[
        carte(true),
        if (surCouverture)
          PositionedDirectional(
            top: AppSpacing.xs,
            end: AppSpacing.xs,
            child: bouton,
          )
        else
          PositionedDirectional(
            top: 0,
            bottom: 0,
            end: AppSpacing.xs,
            child: Center(child: bouton),
          ),
      ],
    );
  }
}

/// Une tuile de la grille : la couverture, puis le titre et la description.
class _TuileDocument extends StatelessWidget {
  const _TuileDocument(
    this.document, {
    required this.couverture,
    required this.ouvrir,
    this.courte = false,
  });

  final DocumentPlanche document;
  final Widget couverture;
  final Future<void> Function(DocumentPlanche) ouvrir;

  /// La couverture et le titre, rien d'autre ([CorpsDocuments.apercu]).
  final bool courte;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final Widget contenu = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        couverture,
        Ecart.vSm,
        TexteContenu(
          document.titre,
          deLApplication: document.motsDeLApplication,
          style: palette.inkStrong.applyTo(
            textes.titleSmall ?? const TextStyle(),
          ),
        ),
        if (!courte) ...<Widget>[
          if (document.description case final String description) ...<Widget>[
            Ecart.vXs,
            TexteContenu(
              description,
              deLApplication: document.motsDeLApplication,
              style: palette.inkMuted.applyTo(
                textes.bodySmall ?? const TextStyle(),
              ),
            ),
          ],
          _EnPlus(document),
        ],
      ],
    );
    return document.raisonIndisponible == null
        ? Pressable(
            onPress: () => unawaited(ouvrir(document)),
            libelleSemantique: _semantiqueDocument(document),
            respecterCibleTactile: false,
            child: ExcludeSemantics(child: contenu),
          )
        : MergeSemantics(child: contenu);
  }
}

/// Une ligne de la liste : la petite couverture, le titre et la description. La
/// carte « Reprendre » a la meme forme.
class LigneDocument extends StatelessWidget {
  /// Cree la ligne de [document].
  const LigneDocument(
    this.document, {
    required this.couverture,
    required this.ouvrir,
    super.key,
    this.placeDuBouton = false,
  });

  /// Garde, a la fin de la ligne, la place du bouton pose sur la carte.
  final bool placeDuBouton;

  /// Le document.
  final DocumentPlanche document;

  /// Sa petite couverture.
  final Widget couverture;

  /// L'ouvre.
  final Future<void> Function(DocumentPlanche) ouvrir;

  /// Une description longue s'arrete la, dans une ligne.
  static const int lignesDescription = 2;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final double largeurCouverture = AppMetriques.of(context).estEnfant
        ? AppSpacing.respiration + AppSpacing.lg
        : AppSpacing.respiration;
    final bool ouvrable = document.raisonIndisponible == null;
    return AppCard(
      onPress: ouvrable ? () => unawaited(ouvrir(document)) : null,
      libelleSemantique: _semantiqueDocument(document),
      child: ExcludeSemantics(
        excluding: ouvrable,
        child: Row(
          children: <Widget>[
            SizedBox(width: largeurCouverture, child: couverture),
            Ecart.hLg,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  TexteContenu(
                    document.titre,
                    deLApplication: document.motsDeLApplication,
                    style: palette.surfaceRaised.applyTo(
                      textes.titleMedium ?? const TextStyle(),
                    ),
                  ),
                  if (document.description
                      case final String description) ...<Widget>[
                    Ecart.vXs,
                    TexteContenu(
                      description,
                      deLApplication: document.motsDeLApplication,
                      lignes: lignesDescription,
                      style: palette.inkMuted.applyTo(
                        textes.bodyMedium ?? const TextStyle(),
                      ),
                    ),
                  ],
                  _EnPlus(document),
                ],
              ),
            ),
            if (placeDuBouton)
              // Sa cible, moins la marge de la carte qu'il recouvre deja.
              SizedBox(
                width: AppMetriques.of(context).cibleTactile - AppSpacing.xl,
              ),
          ],
        ),
      ),
    );
  }
}

/// Ce qui se dit en plus, seulement quand cela sert : ou l'on en est, le type
/// d'un audio ou d'une video, la copie gardee sur l'appareil, pourquoi un
/// document ne s'ouvre pas maintenant.
class _EnPlus extends StatelessWidget {
  const _EnPlus(this.document);

  final DocumentPlanche document;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextStyle petit =
        Theme.of(context).textTheme.bodySmall ?? const TextStyle();
    final String? type = _typeUtile(document.type);
    final HorsLigneDocument? horsLigne = document.horsLigne;
    final String? raison = document.raisonIndisponible;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (document.lecture case final String lecture) ...<Widget>[
          Ecart.vXs,
          Text(
            lecture,
            style: palette.inkAccent.applyTo(AppTypography.tabulaire(petit)),
          ),
        ],
        if (type != null) ...<Widget>[
          Ecart.vXs,
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              IconTheme(
                data: palette.inkMuted.asIconTheme(size: AppSpacing.lg),
                child: Icon(VignetteDocument.iconeDe(document.type).repos),
              ),
              Ecart.hXs,
              Flexible(
                child: TexteSansCoupure(
                  type,
                  style: palette.inkMuted.applyTo(petit),
                ),
              ),
            ],
          ),
        ],
        if (horsLigne != null) ...<Widget>[
          Ecart.vSm,
          StatusPill(libelle: horsLigne.libelle, ton: horsLigne.ton),
        ],
        if (raison != null) ...<Widget>[
          Ecart.vSm,
          TexteSansCoupure(raison, style: palette.inkWarning.applyTo(petit)),
        ],
      ],
    );
  }
}

/// La petite carte d'un lien externe : l'icone, le titre et la description ;
/// elle s'ouvre par sa fiche, qui demande la confirmation.
class _CarteLien extends StatelessWidget {
  const _CarteLien({required this.document, required this.ouvrir});

  final DocumentPlanche document;
  final Future<void> Function(DocumentPlanche) ouvrir;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final String? description = document.description;
    final bool ouvrable = document.raisonIndisponible == null;
    return AppCard(
      lien: ouvrable,
      onPress: ouvrable ? () => unawaited(ouvrir(document)) : null,
      libelleSemantique: <String>[
        t.apprendre.bibliotheque.carte.lien(titre: document.titre),
        ?description,
        ?document.raisonIndisponible,
      ].join('. '),
      child: ExcludeSemantics(
        excluding: ouvrable,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                IconTheme(
                  data: palette.inkAccent.asIconTheme(size: AppSpacing.xxl),
                  child: Icon(AppIcons.lienExterne.repos),
                ),
                Ecart.hMd,
                Expanded(
                  child: TexteContenu(
                    document.titre,
                    style: palette.surfaceRaised.applyTo(
                      textes.titleMedium ?? const TextStyle(),
                    ),
                  ),
                ),
              ],
            ),
            if (description != null) ...<Widget>[
              Ecart.vSm,
              TexteContenu(
                description,
                style: palette.inkMuted.applyTo(
                  textes.bodyMedium ?? const TextStyle(),
                ),
              ),
            ],
            if (document.raisonIndisponible case final String r) ...<Widget>[
              Ecart.vSm,
              TexteSansCoupure(
                r,
                style: palette.inkWarning.applyTo(
                  textes.bodySmall ?? const TextStyle(),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
