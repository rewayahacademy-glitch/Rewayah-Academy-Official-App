/// La planche de documents de l'espace Apprendre : des [DocumentPlanche] en deux
/// rayons (« Documents des cours », puis « Pour aller plus loin »), avec un
/// filtre par type ([typesRetenusPlancheProvider]). Les couvertures, les lignes
/// et le choix grille ou liste sont ceux de toute la Bibliotheque
/// ([CorpsDocuments], [CommandesDocuments]).
///
/// - **Pas un faux controle** : le filtre par type n'existe que si au moins
/// deux types sont presents ; une puce n'existe que pour un type qui a au moins
/// un document. Un filtre qui ne laisse rien le dit, avec « Tout effacer ».
/// - **Le second rayon n'est jamais un titre au-dessus de rien** : ses
/// documents, puis les emplacements des livres a venir ([livresAVenir]).
/// - **Un lien externe** est une petite carte avec sa description ; il s'ouvre
/// par **sa fiche** : la fiche relit l'adresse et demande la confirmation avant
/// de quitter l'application. La planche n'a aucun chemin de sortie qui lui soit
/// propre.
/// - **La page defile, la planche ne defile pas** : un seul defilement par
/// ecran.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../i18n/strings.g.dart';
import '../icons/app_icons.dart';
import '../mouvement/reagencement.dart';
import '../tc_bibliotheque/library_resource.dart' show RayonBibliotheque;
import '../tc_bibliotheque/ouvrir_ressource.dart'
    show aSonLecteurProvider, ouvrirVersion;
import '../theme/app_spacing.dart';
import '../widgets/empty_state.dart';
import '../widgets/puce_filtre_actif.dart';
import '../widgets/section_header.dart';
import 'affichage_planche.dart';
import 'corps_documents.dart';
import 'document_planche.dart';
import 'documents_apprendre.dart' show cheminFicheDocument, idDocumentCoran;
import 'livres_a_venir.dart';

/// La planche. Se pose dans une colonne de la page : elle ne defile pas.
class PlancheDocuments extends ConsumerStatefulWidget {
  /// Cree la planche pour [documents].
  const PlancheDocuments({
    required this.documents,
    super.key,
    this.surOuvrir,
    this.rubriqueClasse,
    this.rayons = const <RayonBibliotheque>[],
    this.tete,
  });

  /// Ce qui se pose avant les documents (« Reprendre »), avec le geste qui en
  /// ouvre un.
  final Widget Function(Future<void> Function(DocumentPlanche) ouvrir)? tete;

  /// Les rayons du serveur, avec leurs intitules (`PortCatalogue.rayons()`).
  /// Vide : la planche garde ses intitules ecrits.
  final List<RayonBibliotheque> rayons;

  /// L'etat de la rubrique « Pour cette classe » quand elle n'est pas encore
  /// des documents : sa place reservee pendant la lecture (pas de saut de mise
  /// en page), ou sa phrase d'echec. Nul : rien a dire.
  final Widget? rubriqueClasse;

  /// Les documents, dans l'ordre voulu (le Coran en premier).
  final List<DocumentPlanche> documents;

  /// Ce qui se passe quand un document est ouvert. Par defaut : l'adresse du
  /// routeur (sa fiche, ou le lecteur du Coran).
  final ValueChanged<DocumentPlanche>? surOuvrir;

  /// Les cles des tests.
  static const Key cleAffichageGrille = ClesDocuments.grille;

  /// Idem, pour la liste.
  static const Key cleAffichageListe = ClesDocuments.liste;

  /// La cle d'une cellule, d'une ligne ou d'une carte de lien.
  static Key cleDocument(String id) => ClesDocuments.document(id);

  /// La cle du rayon d'un rang.
  static Key cleRayon(RayonPlanche rayon) =>
      ValueKey<String>('planche-rayon-${rayon.name}');

  /// La cle de « aucun resultat ».
  static const Key cleAucunResultat = ValueKey<String>(
    'planche-aucun-resultat',
  );

  @override
  ConsumerState<PlancheDocuments> createState() => _PlancheEtat();
}

class _PlancheEtat extends ConsumerState<PlancheDocuments> {
  @override
  Widget build(BuildContext context) {
    final Set<TypeDocumentPlanche> retenusBruts = ref.watch(
      typesRetenusPlancheProvider,
    );
    final List<DocumentPlanche> tous = widget.documents;
    final List<TypeDocumentPlanche> presents = typesPresents(tous);
    // Un type retenu qui n'existe plus ne filtre plus rien.
    final Set<TypeDocumentPlanche> retenus = <TypeDocumentPlanche>{
      for (final TypeDocumentPlanche type in retenusBruts)
        if (presents.contains(type)) type,
    };
    final bool filtreOffert = presents.length >= 2;
    final bool filtreActif = filtreOffert && retenus.isNotEmpty;
    final List<DocumentPlanche> visibles = <DocumentPlanche>[
      for (final DocumentPlanche d in tous)
        if (!filtreActif || retenus.contains(d.type)) d,
    ];

    final c = t.apprendre.bibliotheque;
    final bool rienDuTout = tous.isEmpty;
    final bool aucunResultat = !rienDuTout && visibles.isEmpty;

    final List<Widget> rayons = <Widget>[];
    if (!aucunResultat) {
      int rang = 0;
      for (final RayonPlanche rayon in RayonPlanche.values) {
        final List<DocumentPlanche> dansCeRayon = <DocumentPlanche>[
          for (final DocumentPlanche d in visibles)
            if (d.rayon == rayon) d,
        ];
        rayons.addAll(
          _rayon(
            context,
            rayon: rayon,
            dansCeRayon: dansCeRayon,
            existeDansCeRayon: tous.any(
              (DocumentPlanche d) => d.rayon == rayon,
            ),
            filtreActif: filtreActif,
            premierRang: rang,
          ),
        );
        rang += dansCeRayon.length;
      }
    }
    return Reagencement(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ?widget.tete?.call(_ouvrir),
          if (!rienDuTout)
            CommandesDocuments(
              presents: presents,
              retenus: retenus,
              onBasculer: ref
                  .read(typesRetenusPlancheProvider.notifier)
                  .basculer,
            ),
          if (filtreActif) ...<Widget>[
            Ecart.vSm,
            FiltresActifs(
              filtres: <FiltreActif>[
                for (final TypeDocumentPlanche type in presents)
                  if (retenus.contains(type))
                    FiltreActif(
                      libelle: libelleTypeDocument(type),
                      onRetirer: () => ref
                          .read(typesRetenusPlancheProvider.notifier)
                          .basculer(type),
                    ),
              ],
              onToutEffacer: () =>
                  ref.read(typesRetenusPlancheProvider.notifier).toutEffacer(),
            ),
          ],
          Ecart.vLg,
          if (aucunResultat)
            EmptyState(
              key: PlancheDocuments.cleAucunResultat,
              message: c.aucunResultat.message,
              invitation: c.aucunResultat.invitation,
              libelleAction: t.commun.listes.toutEffacer,
              onAction: () =>
                  ref.read(typesRetenusPlancheProvider.notifier).toutEffacer(),
            ),
          if (widget.rubriqueClasse != null) ...<Widget>[
            widget.rubriqueClasse!,
            Ecart.vSection,
          ],
          ...rayons,
        ],
      ),
    );
  }

  List<Widget> _rayon(
    BuildContext context, {
    required RayonPlanche rayon,
    required List<DocumentPlanche> dansCeRayon,
    required bool existeDansCeRayon,
    required bool filtreActif,
    required int premierRang,
  }) {
    final c = t.apprendre.bibliotheque;
    // Le second rayon finit par les livres a venir. Un filtre pose, ou une
    // Bibliotheque vide, ne les montre pas.
    final List<DocumentPlanche> montres = <DocumentPlanche>[
      ...dansCeRayon,
      if (rayon == RayonPlanche.pourAllerPlusLoin &&
          !filtreActif &&
          widget.documents.isNotEmpty)
        ...livresAVenir(),
    ];
    // Un rayon sans rien a montrer n'est pas sur la page : ni son titre, ni une
    // place vide. Seuls les documents des cours disent qu'ils arriveront.
    if (montres.isEmpty &&
        (existeDansCeRayon || rayon != RayonPlanche.documentsDesCours)) {
      return const <Widget>[];
    }

    final Widget corps = montres.isNotEmpty
        ? CorpsDocuments(
            documents: montres,
            rayon: rayon.name,
            premierRang: premierRang,
            gestes: GestesDocuments(
              ouvrir: _ouvrir,
              details: _details,
              enOuverture: _enOuverture,
            ),
          )
        : EmptyState(
            message: c.rayonCoursVide.message,
            invitation: c.rayonCoursVide.invitation,
            icone: AppIcons.bibliotheque,
            registre: RegistreVide.subi,
          );
    return <Widget>[
      KeyedSubtree(
        key: PlancheDocuments.cleRayon(rayon),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Glisse(
              nom: rayon,
              child: SectionHeader(
                titre: titreRayon(rayon, widget.rayons),
                compteur: existeDansCeRayon ? dansCeRayon.length : null,
              ),
            ),
            Ecart.vMd,
            corps,
          ],
        ),
      ),
      Ecart.vSection,
    ];
  }

  /// L'identifiant du document en train de s'ouvrir.
  String? _enOuverture;

  /// La page du document : son niveau, sa copie, hors ligne.
  void _details(DocumentPlanche document) {
    if (document.ouverture case OuvrirDansLApplication(:final String chemin)) {
      context.go(chemin);
    }
  }

  Future<void> _ouvrir(DocumentPlanche document) async {
    final ValueChanged<DocumentPlanche>? surOuvrir = widget.surOuvrir;
    if (surOuvrir != null) {
      surOuvrir(document);
      return;
    }
    if (_enOuverture != null) return;
    await ouvrirDocument(
      context,
      ref,
      document,
      enOuverture: (String? id) => setState(() => _enOuverture = id),
    );
  }
}

/// Ouvre [document] : d'un seul toucher quand il se lit tel quel, sinon par son
/// adresse. [enOuverture] recoit son identifiant pendant qu'il s'ouvre, puis
/// `null`. [retour] : l'ecran ou ramene le retour de sa fiche, la Bibliotheque
/// par defaut. Le meme geste sur la planche et sur l'accueil.
Future<void> ouvrirDocument(
  BuildContext context,
  WidgetRef ref,
  DocumentPlanche document, {
  required ValueChanged<String?> enOuverture,
  String? retour,
}) async {
  switch (document.ouverture) {
    // Un livre a venir : le corps commun l'a deja dit.
    case Bientot():
      return;
    case OuvrirDansLApplication(:final String chemin, :final String? version):
      // Toucher la couverture ouvre le document ; sa page prend la suite
      // quand il ne s'ouvre pas, et dit pourquoi.
      if (version != null && !ref.read(aSonLecteurProvider)(document.id)) {
        enOuverture(document.id);
        final bool ouvert = await ouvrirVersion(
          ref,
          version,
          ressource: document.id,
        );
        if (!context.mounted) return;
        enOuverture(null);
        if (ouvert) return;
      }
      if ((document.ouverture as OuvrirDansLApplication).pardessus) {
        unawaited(context.push(chemin));
        return;
      }
      // `go`, comme la Bibliotheque d'origine et l'accueil : l'adresse
      // change, le retour est celui de la fiche (`?retour=`). Un lien
      // externe s'ouvre aussi par SA fiche : elle relit l'adresse et
      // demande la confirmation avant de quitter l'application (le chemin
      // de la Bibliotheque une, un seul).
      context.go(
        retour == null || document.id == idDocumentCoran
            ? chemin
            : cheminFicheDocument(document.id, retour: retour),
      );
  }
}
