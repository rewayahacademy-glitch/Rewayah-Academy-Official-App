import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/apprendre/corps_documents.dart';
import '../../core/apprendre/document_planche.dart';
import '../../core/apprendre/documents_apprendre.dart'
    show documentDuCatalogue, rayonDe, rayonsApprendreProvider, typeDocumentDe;
import '../../core/apprendre/livres_a_venir.dart';
import '../../core/apprendre/planche_documents.dart' show ouvrirDocument;
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/mouvement/reagencement.dart';
import '../../core/recherche/normalisation_recherche.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/tc_bibliotheque/capacite_lecture_coran.dart';
import '../../core/tc_bibliotheque/carnet_lecture.dart';
import '../../core/tc_bibliotheque/content_position.dart';
import '../../core/tc_bibliotheque/donnees_catalogue.dart';
import '../../core/tc_bibliotheque/library_resource.dart';
import '../../core/tc_bibliotheque/ouvrir_ressource.dart';
import '../../core/tc_bibliotheque/port_catalogue.dart';
import '../../core/tc_bibliotheque/recherche_catalogue.dart';
import '../../core/tc_bibliotheque/vue_catalogue.dart';
import '../../core/tc_telechargement/port_etat_offline.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/filter_pill.dart';
import '../../core/widgets/menu_filtre.dart';
import '../../core/widgets/page_shell.dart' show PreneuseDeTete;
import '../../core/widgets/rangee_filtres.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/skeleton.dart';
import '../livres_classe/libelles_livre_classe.dart' show pageEnMots;
import 'carte_reprendre.dart';
import 'carte_ressource.dart';
import 'document_habille.dart';
import 'jeux_bibliotheque.dart';
import 'libelles_bibliotheque.dart';

/// Ce qu'un appelant fait d'une ressource choisie.
///
/// [position] est non nulle quand la recherche portait un repere -- « 2:255 »,
/// « 40 » -- et que la ressource l'accepte : on ouvre alors directement au bon
/// endroit plutot qu'au debut.
typedef ChoixRessource = void Function(
  LibraryResource ressource,
  ContentPosition? position,
);

/// Un support range pendant la seance, sa position de reprise et la phrase qui
/// la dit sur sa carte.
@immutable
class RepriseEnSeance {
  /// Cree une reprise.
  const RepriseEnSeance({
    required this.resourceId,
    required this.position,
    required this.libelle,
  });

  /// La ressource rangee.
  final String resourceId;

  /// Ou la reprendre (sa page au moment du rangement).
  final ContentPosition position;

  /// Le point de reprise ecrit sur la carte.
  final String libelle;
}

/// La Bibliotheque, **la seule**.
///
/// Ce widget est le corps partage par l'ecran hors classe et par le
/// `ClassLibraryPicker`. Ce n'est pas une commodite : c'est la forme que prend
/// la decision D-20. Deux surfaces separees divergeraient en contenu, en etat
/// hors ligne et en droits, et personne ne le verrait avant la production.
///
/// L'**ordre de decouverte** change selon [contexte] (spec sections 6.1 et
/// 6.2) ; il est decide dans `VueCatalogue.depuis`, hors de tout widget. Hors
/// classe, les documents se montrent comme dans l'espace de l'eleve : les memes
/// couvertures, en grille ou en liste ([CorpsDocuments]) ; en classe, une liste
/// de cartes, avec le point de reprise de la seance.
///
/// **Aucune dependance a LiveKit, ni directe ni transitive.** Ce fichier
/// n'importe rien de `lib/core/video/` : c'est ce qui garantit qu'ouvrir la
/// Bibliotheque en classe ne peut pas toucher a la room. Un test le verifie en
/// relisant les imports du fichier.
///
/// La surface est un `CustomScrollView` : les cartes se construisent a la
/// demande. Un catalogue de plusieurs centaines de supports ne construit donc
/// que ce que l'ecran montre.
class SurfaceBibliotheque extends ConsumerStatefulWidget {
  /// Cree la surface.
  const SurfaceBibliotheque({
    required this.contexte,
    required this.onChoisir,
    super.key,
    this.groupeId,
    this.enTete,
    this.reprises = const <RepriseEnSeance>[],
    this.titreReprises,
    this.onDetails,
    this.enOuverture,
  });

  /// Ouvre la page d'un document que la carte, elle, ouvre directement ;
  /// `null` : aucune carte n'a ce second geste (la salle).
  final void Function(LibraryResource ressource)? onDetails;

  /// L'identifiant du document en train de s'ouvrir, ou `null`.
  final String? enOuverture;

  /// Les supports ranges pendant la seance. Leur section vient en tete (titre
  /// [titreReprises]) ; chacune de leurs cartes, dans toutes les sections,
  /// porte le point de reprise et s'ouvre a sa position. Vide hors seance.
  final List<RepriseEnSeance> reprises;

  /// Le titre de la section des supports ranges.
  final String? titreReprises;

  /// Ou la Bibliotheque est ouverte.
  final ContexteDecouverte contexte;

  /// Le groupe dont on montre les ressources epinglees. `null` hors contexte
  /// de groupe : la section « Pour ce groupe » disparait alors, elle ne se
  /// remplit pas d'autre chose.
  final String? groupeId;

  /// Ce qui se passe quand une ressource est choisie.
  final ChoixRessource onChoisir;

  /// Un bandeau pose au-dessus de la recherche, propre a l'appelant.
  final Widget? enTete;

  @override
  ConsumerState<SurfaceBibliotheque> createState() => _SurfaceEtat();
}

class _SurfaceEtat extends ConsumerState<SurfaceBibliotheque>
    with PreneuseDeTete<SurfaceBibliotheque> {
  final TextEditingController _recherche = TextEditingController();
  String _requete = '';
  FiltreCatalogue _filtre = const FiltreCatalogue();

  /// Vrai quand la personne n'a retenu que les jeux, ou les jeux avec d'autres
  /// types.
  bool _jeuxRetenus = false;

  @override
  void initState() {
    super.initState();
    // Ce qui a ete lu sur un autre appareil depuis.
    if (_commeEleve) {
      unawaited(ref.read(carnetLectureProvider.notifier).relire());
    }
  }

  @override
  void dispose() {
    _recherche.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<DonneesCatalogue> donnees = ref.watch(
      donneesCatalogueProvider(widget.groupeId),
    );
    // L'etat du reseau vient de la source unique du produit. Ouvrir un second
    // abonnement `Connectivity` ferait diverger cette surface du bandeau
    // `OfflineBanner` pose juste au-dessus.
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    final DonneesCatalogue? valeur = donnees.value;

    final VueCatalogue vue = VueCatalogue.depuis(
      contexte: widget.contexte,
      tous: valeur?.tous ?? const <LibraryResource>[],
      recents: valeur?.recents ?? const <LibraryResource>[],
      pourGroupe: valeur?.pourGroupe ?? const <LibraryResource>[],
      etatsOffline: valeur?.etatsOffline ?? const <String, EtatOffline>{},
      horsLigne: horsLigne,
      requete: _requete,
      filtre: _filtre,
      // Riverpod 3 relance un provider en echec tout seul : l'etat repasse par
      // `AsyncLoading` en conservant `hasError`. On lit donc `hasValue` et
      // `hasError`, jamais le type d'execution.
      chargement: !donnees.hasValue && !donnees.hasError,
      echec: donnees.hasError && !donnees.hasValue,
    );

    final Widget corps = CustomScrollView(
      slivers: <Widget>[
        if (tetePage != null) SliverToBoxAdapter(child: tetePage),
        if (widget.enTete != null)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.lg),
              child: widget.enTete,
            ),
          ),
        SliverToBoxAdapter(
          child: _barre(
            context,
            vue,
            valeur?.tous ?? const <LibraryResource>[],
          ),
        ),
        ..._corps(context, vue, valeur?.tous ?? const <LibraryResource>[]),
        const SliverToBoxAdapter(child: Ecart.vSection),
        // L'encart bas laisse au corps par `PageShell` (la barre flottante) ;
        // nul ailleurs.
        SliverToBoxAdapter(
          child: SizedBox(height: MediaQuery.paddingOf(context).bottom),
        ),
      ],
    );
    // Les couvertures qui changent de place ne sortent pas de la surface.
    return _commeEleve ? ClipRect(child: Reagencement(child: corps)) : corps;
  }

  /// Hors classe : la presentation de l'espace de l'eleve, la meme pour tous.
  bool get _commeEleve => widget.contexte == ContexteDecouverte.horsClasse;

  /// La recherche, puis les filtres.
  ///
  /// Le type est un axe **ferme**, il se rend en pastilles. La disponibilite en
  /// est un aussi, mais elle se rend en menu : cinq pastilles de plus sur la
  /// meme ligne repousseraient la liste sous le pli sur un telephone, et c'est
  /// exactement le defaut que `MenuFiltre` a ete ecrit pour corriger.
  Widget _barre(
    BuildContext context,
    VueCatalogue vue,
    List<LibraryResource> tous,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          label: t.tc.bibliotheque.rechercheLibelle,
          textField: true,
          child: TextField(
            controller: _recherche,
            onChanged: (String valeur) => setState(() => _requete = valeur),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              isDense: true,
              hint: texteAideSansCoupure(
                context,
                t.tc.bibliotheque.rechercheIndication,
              ),
              prefixIcon: Icon(AppIcons.recherche.repos),
            ),
          ),
        ),
        if (!_commeEleve) ...<Widget>[
          Ecart.vMd,
          // Une seule rangee de filtres, qui defile quand elle ne tient pas ;
          // sa barre de defilement dit qu'il y en a d'autres (`RangeeFiltres`).
          RangeeFiltres(
            filtres: <Widget>[
              for (final TypeRessource type in TypeRessource.values)
                FilterPill(
                  libelle: libelleTypeRessource(type),
                  retenue: _filtre.types?.contains(type) ?? false,
                  onPress: () => _basculerTypes(<TypeRessource>{type}),
                ),
              _disponibilite(),
            ],
          ),
        ] else if (vue.etat != EtatCatalogue.vide &&
            vue.etat != EtatCatalogue.indisponible) ...<Widget>[
          Ecart.vMd,
          _commandes(vue, tous),
        ],
        Ecart.vLg,
      ],
    );
  }

  /// Les filtres et le choix grille ou liste, comme dans l'espace de l'eleve.
  /// Un filtre qui ne peut rien changer n'est pas offert.
  Widget _commandes(VueCatalogue vue, List<LibraryResource> tous) {
    final Set<TypeRessource> types = _filtre.types ?? const <TypeRessource>{};
    return CommandesDocuments(
      presents: <TypeDocumentPlanche>[
        for (final TypeDocumentPlanche type in TypeDocumentPlanche.values)
          if (tous.any(
                (LibraryResource r) => typeDocumentDe(r.resourceType) == type,
              ) ||
              (type == TypeDocumentPlanche.jeu && _jeuxDe(tous).isNotEmpty))
            type,
      ],
      retenus: <TypeDocumentPlanche>{
        for (final TypeRessource type in types) typeDocumentDe(type),
        if (_jeuxRetenus) TypeDocumentPlanche.jeu,
      },
      onBasculer: (TypeDocumentPlanche type) => type == TypeDocumentPlanche.jeu
          ? setState(() => _jeuxRetenus = !_jeuxRetenus)
          : _basculerTypes(<TypeRessource>{
              for (final TypeRessource r in TypeRessource.values)
                if (typeDocumentDe(r) == type) r,
            }),
      autres: <Widget>[
        if (vue.etatsOffline.values.any(
          (EtatOffline e) => e != EtatOffline.indisponible,
        ))
          _disponibilite(),
      ],
    );
  }

  Widget _disponibilite() => MenuFiltre<EtatOffline>(
    libelle: t.tc.bibliotheque.filtre.disponibilite,
    valeur: _filtre.etatOffline,
    entrees: <EntreeFiltre<EtatOffline>>[
      EntreeFiltre<EtatOffline>(
        valeur: null,
        libelle: t.tc.bibliotheque.effacerRecherche,
      ),
      for (final EtatOffline e in EtatOffline.values)
        if (e != EtatOffline.indisponible)
          EntreeFiltre<EtatOffline>(valeur: e, libelle: libelleOffline(e)),
    ],
    onChoix: (EtatOffline? valeur) => setState(() {
      _filtre = valeur == null
          ? _filtre.avec(relacher: const <String>{'etatOffline'})
          : _filtre.avec(etatOffline: valeur);
    }),
  );

  List<Widget> _corps(
    BuildContext context,
    VueCatalogue vue,
    List<LibraryResource> tous,
  ) {
    final List<DocumentPlanche> jeux = _jeuxRetenusDe(tous);
    final bool jeuxSeuls = _jeuxRetenus && _filtre.types == null;
    switch (vue.etat) {
      case EtatCatalogue.chargement:
        return const <Widget>[
          // Tout de suite : un ecran vide, meme bref, se lit comme une panne.
          SliverToBoxAdapter(child: Skeleton.liste(lignes: 4, differe: false)),
        ];
      case EtatCatalogue.indisponible:
        return <Widget>[
          SliverToBoxAdapter(
            child: EmptyState(
              message: t.tc.bibliotheque.indisponible.message,
              invitation: t.tc.bibliotheque.indisponible.invitation,
              icone: AppIcons.avertissement,
              libelleAction: t.tc.bibliotheque.indisponible.action,
              onAction: () =>
                  ref.invalidate(donneesCatalogueProvider(widget.groupeId)),
            ),
          ),
        ];
      case EtatCatalogue.vide:
        // Un catalogue vide n'est pas une panne et ne propose rien : la
        // personne ne peut pas publier un support elle-meme.
        return <Widget>[
          SliverToBoxAdapter(
            child: EmptyState(
              message: t.tc.bibliotheque.vide.message,
              invitation: t.tc.bibliotheque.vide.invitation,
              registre: RegistreVide.subi,
            ),
          ),
        ];
      case EtatCatalogue.aucunResultat when jeux.isNotEmpty:
        return _rayonDesJeux(vue, jeux);
      case EtatCatalogue.contenu when jeuxSeuls && jeux.isNotEmpty:
        return _rayonDesJeux(vue, jeux);
      case EtatCatalogue.contenu when jeuxSeuls:
      case EtatCatalogue.aucunResultat:
        // Celui-la est actionnable : relacher la recherche depend d'elle.
        return <Widget>[
          SliverToBoxAdapter(
            child: EmptyState(
              message: t.tc.bibliotheque.aucunResultat.message,
              invitation: t.tc.bibliotheque.aucunResultat.invitation,
              libelleAction: t.tc.bibliotheque.effacerRecherche,
              onAction: _relacher,
            ),
          ),
        ];
      case EtatCatalogue.contenu:
        return <Widget>[
          if (_commeEleve && !vue.rechercheActive)
            SliverToBoxAdapter(child: _reprendre(vue, tous)),
          ..._sectionRanges(context, vue, tous),
          for (final SectionCatalogue section in vue.sections)
            if (!_commeEleve)
              ..._section(context, vue, section)
            else if (section.id == IdSectionCatalogue.tousLesSupports)
              ..._rayons(vue, section.ressources)
            else
              ..._rayon(
                vue,
                nom: section.id.name,
                titre: libelleSection(section.id),
                ressources: section.ressources,
              ),
          // Une recherche n'a pas de rayons : ses jeux suivent ses documents.
          if (vue.rechercheActive) ..._rayonDesJeux(vue, jeux),
        ];
    }
  }

  /// « Reprendre » : le dernier document lu, et chez un parent, avec qui il lit.
  Widget _reprendre(VueCatalogue vue, List<LibraryResource> tous) =>
      BlocReprendre(
        documents: <DocumentPlanche>[
          for (final LibraryResource r in tous) _document(vue, r),
        ],
        ouvrir: (DocumentPlanche d) async => widget.onChoisir(
          tous.firstWhere((LibraryResource r) => r.id == d.id),
          null,
        ),
      );

  /// Les supports ranges pendant la seance, avec leur point de reprise ;
  /// seulement ceux que le catalogue connait (une carte sans ressource n'aurait
  /// rien a presenter). Absente pendant une recherche.
  List<Widget> _sectionRanges(
    BuildContext context,
    VueCatalogue vue,
    List<LibraryResource> tous,
  ) {
    final List<LibraryResource> ranges = <LibraryResource>[
      for (final RepriseEnSeance reprise in widget.reprises)
        ...tous.where((LibraryResource r) => r.id == reprise.resourceId),
    ];
    final String? titre = widget.titreReprises;
    if (ranges.isEmpty || titre == null || vue.rechercheActive) {
      return const <Widget>[];
    }
    return <Widget>[
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: SectionHeader(titre: titre, compteur: ranges.length),
        ),
      ),
      SliverList.separated(
        itemCount: ranges.length,
        separatorBuilder: (BuildContext _, int _) => Ecart.vLg,
        itemBuilder: (BuildContext contexte, int index) =>
            _carte(contexte, vue, ranges[index], null),
      ),
      const SliverToBoxAdapter(child: Ecart.vSection),
    ];
  }

  /// La reprise d'une ressource rangee pendant la seance, ou `null`.
  RepriseEnSeance? _repriseDe(LibraryResource r) {
    for (final RepriseEnSeance reprise in widget.reprises) {
      if (reprise.resourceId == r.id) return reprise;
    }
    return null;
  }

  /// En classe : une section et ses cartes, l'une sous l'autre.
  List<Widget> _section(
    BuildContext context,
    VueCatalogue vue,
    SectionCatalogue section,
  ) => <Widget>[
    SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: SectionHeader(
          titre: libelleSection(section.id),
          compteur: section.ressources.length,
        ),
      ),
    ),
    SliverList.separated(
      itemCount: section.ressources.length,
      separatorBuilder: (BuildContext _, int _) => Ecart.vLg,
      itemBuilder: (BuildContext contexte, int index) {
        final LibraryResource r = section.ressources[index];
        return _carte(
          contexte,
          vue,
          r,
          RechercheCatalogue.positionDemandee(_requete, r),
        );
      },
    ),
    const SliverToBoxAdapter(child: Ecart.vSection),
  ];

  /// Les jeux des livres que la personne a ; aucun dans une salle, qui a les
  /// siens sur la page du livre.
  List<DocumentPlanche> _jeuxDe(List<LibraryResource> tous) => _commeEleve
      ? jeuxDeLaBibliotheque(<String>{
          for (final LibraryResource r in tous)
            if (r.publiee) r.id,
        })
      : const <DocumentPlanche>[];

  /// Ceux que la recherche et les filtres retiennent.
  List<DocumentPlanche> _jeuxRetenusDe(List<LibraryResource> tous) {
    if ((_filtre.types != null && !_jeuxRetenus) ||
        _filtre.etatOffline != null) {
      return const <DocumentPlanche>[];
    }
    final String cherche = normaliserPourRecherche(_requete);
    return <DocumentPlanche>[
      for (final DocumentPlanche d in _jeuxDe(tous))
        if (normaliserPourRecherche('${d.titre} ${d.description}')
            .contains(cherche))
          d,
    ];
  }

  /// Hors classe, toute la Bibliotheque : les deux rayons de l'eleve, avec les
  /// memes titres. Le second finit par les livres a venir.
  List<Widget> _rayons(VueCatalogue vue, List<LibraryResource> tous) {
    final List<RayonBibliotheque> titres =
        ref.watch(rayonsApprendreProvider).value ?? const <RayonBibliotheque>[];
    return <Widget>[
      for (final RayonPlanche rayon in const <RayonPlanche>[
        RayonPlanche.documentsDesCours,
        RayonPlanche.pourAllerPlusLoin,
      ]) ...<Widget>[
        if (rayon == RayonPlanche.pourAllerPlusLoin)
          ..._rayonDesJeux(vue, _jeuxRetenusDe(tous)),
        ..._rayon(
          vue,
          nom: rayon.name,
          titre: titreRayon(rayon, titres),
          ressources: <LibraryResource>[
            for (final LibraryResource r in tous)
              if (rayonDe(r.rayon) == rayon) r,
          ],
          puis: rayon == RayonPlanche.pourAllerPlusLoin
              ? livresAVenir()
              : const <DocumentPlanche>[],
        ),
      ],
    ];
  }

  /// « Jeux », a part des livres ; rien quand la personne n'en a pas.
  List<Widget> _rayonDesJeux(VueCatalogue vue, List<DocumentPlanche> jeux) =>
      _rayon(
        vue,
        nom: RayonPlanche.jeux.name,
        titre: titreRayon(RayonPlanche.jeux, const <RayonBibliotheque>[]),
        ressources: const <LibraryResource>[],
        puis: jeux,
        compteur: jeux.length,
      );

  /// Hors classe : un rayon et ses documents, comme chez l'eleve ; [puis], ce
  /// qui les suit sans etre du catalogue.
  List<Widget> _rayon(
    VueCatalogue vue, {
    required String nom,
    required String titre,
    required List<LibraryResource> ressources,
    List<DocumentPlanche> puis = const <DocumentPlanche>[],
    int? compteur,
  }) {
    if (ressources.isEmpty && puis.isEmpty) return const <Widget>[];
    LibraryResource de(DocumentPlanche d) =>
        ressources.firstWhere((LibraryResource r) => r.id == d.id);
    return <Widget>[
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: Glisse(
            nom: nom,
            child: SectionHeader(
              titre: titre,
              compteur:
                  compteur ?? (ressources.isEmpty ? null : ressources.length),
            ),
          ),
        ),
      ),
      CorpsDocuments.sliver(
        rayon: nom,
        documents: <DocumentPlanche>[
          for (final LibraryResource r in ressources) _document(vue, r),
          ...puis,
        ],
        gestes: GestesDocuments(
          ouvrir: (DocumentPlanche d) async {
            if (d.type == TypeDocumentPlanche.jeu) {
              return ouvrirDocument(context, ref, d, enOuverture: (_) {});
            }
            final LibraryResource r = de(d);
            widget.onChoisir(
              r,
              RechercheCatalogue.positionDemandee(_requete, r),
            );
          },
          details: (DocumentPlanche d) => widget.onDetails?.call(de(d)),
          enOuverture: widget.enOuverture,
        ),
      ),
      const SliverToBoxAdapter(child: Ecart.vSection),
    ];
  }

  /// La ressource, telle que toute la Bibliotheque la montre.
  DocumentPlanche _document(VueCatalogue vue, LibraryResource r) {
    final bool aSonLecteur = _aSonLecteur(r);
    final DocumentPlanche d = habillerDocument(
      documentDuCatalogue(r, RayonPlanche.documentsDesCours),
      aSonLecteur ? null : vue.etatsOffline[r.id],
      lecture: _commeEleve
          ? pageEnMots(ref, ref.watch(lectureProvider).places[r.id])
          : null,
    );
    return _ouvrable(vue, r, aSonLecteur: aSonLecteur)
        ? d
        : d.avec(raisonIndisponible: _raison(r));
  }

  /// Un document qui a son lecteur (un livre de classe, le Coran) s'ouvre aussi
  /// sans reseau : ses pages deja lues sont sur l'appareil, et le lecteur dit
  /// lui-meme quand elles n'y sont pas.
  bool _aSonLecteur(LibraryResource r) =>
      ref.watch(aSonLecteurProvider)(r.id) ||
      (r.resourceType == TypeRessource.quran &&
          ref.watch(capaciteLectureCoranProvider));

  static bool _ouvrable(
    VueCatalogue vue,
    LibraryResource r, {
    required bool aSonLecteur,
  }) => vue.ouvrable(r) || (aSonLecteur && r.publiee);

  static String _raison(LibraryResource r) => r.publiee
      ? t.tc.bibliotheque.message.horsLigneNonTelecharge
      : t.tc.bibliotheque.detail.sansVersion;

  Widget _carte(
    BuildContext context,
    VueCatalogue vue,
    LibraryResource r,
    ContentPosition? positionDemandee,
  ) {
    final bool aSonLecteur = _aSonLecteur(r);
    final bool ouvrable = _ouvrable(vue, r, aSonLecteur: aSonLecteur);
    // Un support range s'ouvre a son point de reprise, sauf si la recherche
    // demande un autre endroit.
    final RepriseEnSeance? reprise = _repriseDe(r);
    final ContentPosition? position = positionDemandee ?? reprise?.position;
    return CarteRessource(
      ressource: r,
      etatOffline: aSonLecteur ? null : vue.etatOffline(r.id),
      pointDeReprise: reprise?.libelle,
      enCours: widget.enOuverture == r.id,
      onDetails:
          widget.onDetails == null ||
              !ouvrable ||
              aSonLecteur ||
              !lisibleParLien(r.resourceType)
          ? null
          : () => widget.onDetails!(r),
      onPress: ouvrable ? () => widget.onChoisir(r, position) : null,
      raisonIndisponible: ouvrable ? null : _raison(r),
    );
  }

  void _basculerTypes(Set<TypeRessource> types) => setState(() {
    final Set<TypeRessource> retenus = Set<TypeRessource>.of(
      _filtre.types ?? const <TypeRessource>{},
    );
    if (retenus.containsAll(types)) {
      retenus.removeAll(types);
    } else {
      retenus.addAll(types);
    }
    _filtre = retenus.isEmpty
        ? _filtre.avec(relacher: const <String>{'types'})
        : _filtre.avec(types: retenus);
  });

  void _relacher() => setState(() {
    _recherche.clear();
    _requete = '';
    _filtre = const FiltreCatalogue();
    _jeuxRetenus = false;
  });
}
