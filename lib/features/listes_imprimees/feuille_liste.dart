// « Imprimer la liste » : combien de personnes, quelles donnees, avec ou sans
// photo, un tableau ou une fiche par personne ; l'apercu dit ce qui sortira.
// Le serveur note l'impression au journal avant que le papier parte.
library;

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/documents/carte_membre.dart' show EspaceCarte;
import '../../core/documents/impression.dart';
import '../../core/documents/liste_imprimee.dart';
import '../../core/documents/sortie_papier.dart';
import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/journal_sorties/journal_sorties_supabase.dart'
    show refusServeur;
import '../../core/livres/polices_livres.dart';
import '../../core/tc_bibliotheque/contenu_arabe.dart' show contientArabe;
import '../../core/tc_telechargement/port_enregistrement_fichier.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/filter_pill.dart';
import '../../core/widgets/lien_fleche.dart';
import '../carte_membre/preparation_carte.dart' show lirePhotoCarteProvider;
import '../carte_membre/textes_carte.dart' show dateCarte;
import 'dessin_liste.dart';

/// Les cles de la feuille, pour les tests.
abstract final class ClesListeImprimee {
  /// Le lien qui l'ouvre.
  static const Key lien = ValueKey<String>('liste-imprimer');

  /// « Télécharger le PDF ».
  static const Key pdf = ValueKey<String>('liste-imprimer-pdf');

  /// « Imprimer ».
  static const Key imprimer = ValueKey<String>('liste-imprimer-papier');

  /// « Télécharger pour un tableur ».
  static const Key tableur = ValueKey<String>('liste-imprimer-tableur');

  /// L'apercu.
  static const Key apercu = ValueKey<String>('liste-imprimer-apercu');

  /// La puce « Photo ».
  static const Key photos = ValueKey<String>('liste-imprimer-photos');

  /// La puce « Une fiche par personne ».
  static const Key fiches = ValueKey<String>('liste-imprimer-fiches');

  /// La puce d'un nombre de personnes ; `null` : toute la liste.
  static Key nombre(int? n) => ValueKey<String>('liste-imprimer-n-$n');

  /// La puce d'une donnee.
  static Key donnee(String cle) => ValueKey<String>('liste-imprimer-d-$cle');
}

/// « Imprimer la liste », au-dessus d'une liste de la direction. Absent tant que
/// le serveur ne sait pas noter l'impression, et sur une liste vide.
class LienImprimerListe extends ConsumerWidget {
  /// Cree le lien.
  const LienImprimerListe({required this.source, super.key});

  /// Ce qui s'imprime.
  final SourceListe Function() source;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(portListeImprimeeProvider) == null
      ? const SizedBox.shrink()
      : LienFleche(
          key: ClesListeImprimee.lien,
          libelle: t.listesImprimees.lien,
          icone: AppIcons.fichierPdf,
          fleche: false,
          onPress: () => unawaited(ouvrirFeuilleListe(context, source())),
        );
}

/// Ouvre la feuille d'impression de [source].
Future<void> ouvrirFeuilleListe(BuildContext context, SourceListe source) =>
    AppBottomSheet.ouvrir<void>(
      context,
      titre: t.listesImprimees.titre,
      gardeSaisie: false,
      constructeur: (BuildContext _) => FeuilleListe(source: source),
    );

/// Le corps de la feuille.
class FeuilleListe extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleListe({required this.source, super.key});

  /// Ce qui s'imprime.
  final SourceListe source;

  @override
  ConsumerState<FeuilleListe> createState() => _EtatFeuilleListe();
}

class _EtatFeuilleListe extends ConsumerState<FeuilleListe> {
  /// Le nombre de personnes ; `null` : toute la liste ; 0 : les cochees.
  int? _nombre;
  bool _photos = false;
  bool _fiches = false;
  FormeListe? _enCours;

  /// La page en preparation, a partir de 1.
  int _page = 0;
  int _pages = 0;

  late final Set<String> _choix = <String>{
    for (final DonneeListe d in _s.donnees)
      if (d.dOffice) d.cle,
  };

  SourceListe get _s => widget.source;

  @override
  void initState() {
    super.initState();
    if (_s.choisis.isNotEmpty) _nombre = 0;
  }

  List<DonneeListe> get _donnees => <DonneeListe>[
    for (final DonneeListe d in _s.donnees)
      if (_choix.contains(d.cle)) d,
  ];

  /// Le plus de personnes, selon la forme.
  int get _plafond => _fiches ? plafondFiches : plafondListe;

  int get _combien => switch (_nombre) {
    0 => _s.choisis.length,
    final int n => n,
    null => _s.total,
  }.clamp(0, _plafond);

  DessinListe _dessin(
    List<LigneListe> lignes, {
    Map<String, ui.Image> photos = const <String, ui.Image>{},
  }) => DessinListe(
    titre: _s.titre,
    precision: <String>[
      t.listesImprimees.personnes(n: _combien),
      ?_s.precision,
    ].join(' · '),
    donnees: _donnees,
    lignes: lignes,
    date: dateCarte(t, DateTime.now()),
    arabe: LocaleSettings.currentLocale == AppLocale.ar,
    espace: switch (_s.type) {
      TypeListe.eleves => EspaceCarte.eleve,
      TypeListe.enseignants => EspaceCarte.enseignant,
      TypeListe.equipe => EspaceCarte.equipe,
    },
    avecPhotos: _photos,
    photos: photos,
    fiches: _fiches,
  );

  void _dire(String phrase, {bool echec = false}) {
    final AvisEphemereControleur avis = ref.read(avisEphemereProvider.notifier);
    if (echec) {
      avis.echec(phrase);
    } else {
      avis.reussite(phrase);
    }
  }

  Future<void> _faire(FormeListe forme) async {
    if (_enCours != null) return;
    setState(() {
      _enCours = forme;
      _page = 0;
      _pages = 0;
    });
    final f = t.listesImprimees.fait;
    try {
      // La page « Apercu » a pu etre lue il y a longtemps : on relit.
      List<LigneListe> lignes = _nombre == 0
          ? _s.choisis.take(_plafond).toList()
          : await _s.lire(_combien);
      if (!mounted) return;
      final Map<String, Map<String, String>> joindre = await ref
          .read(portListeImprimeeProvider)!
          .preparer(
            type: _s.type,
            ids: <String>[for (final LigneListe l in lignes) l.id],
            donnees: <String>[for (final DonneeListe d in _donnees) d.cle],
            forme: forme,
          );
      lignes = <LigneListe>[
        for (final LigneListe l in lignes)
          l.avec(joindre[l.id] ?? const <String, String>{}),
      ];
      if (!mounted) return;
      final bool fait = switch (forme) {
        FormeListe.tableau => await _tableau(lignes),
        FormeListe.pdf || FormeListe.impression => await _papier(lignes, forme),
      };
      if (!mounted || !fait) return;
      _dire(switch (forme) {
        FormeListe.pdf => f.pdf,
        FormeListe.impression => f.impression,
        FormeListe.tableau => f.tableur,
      });
    } on Object catch (e) {
      if (!mounted) return;
      final x = t.listesImprimees.echec;
      _dire(refusServeur(e) ? x.droit : x.autre, echec: true);
    } finally {
      if (mounted) setState(() => _enCours = null);
    }
  }

  String _nomFichier(String fin) =>
      'rewayah-${_s.type.name}-'
      '${DateTime.now().toIso8601String().substring(0, 10)}.$fin';

  Future<bool> _tableau(List<LigneListe> lignes) async {
    final String? place = await ref
        .read(portEnregistrementFichierProvider)
        .enregistrerCopie(
          octets: tableauPourTableur(
            <String>[
              t.listesImprimees.col.nom,
              for (final DonneeListe d in _donnees) d.titre,
            ],
            <List<String>>[
              for (final LigneListe l in lignes)
                <String>[
                  l.nom,
                  for (final DonneeListe d in _donnees) l.valeurs[d.cle] ?? '',
                ],
            ],
          ),
          nomFichierPropose: _nomFichier('csv'),
          typeMime: 'text/csv',
        );
    // Hors du web, `null` est la fermeture de la boite : aucun message.
    return place != null || kIsWeb;
  }

  Future<bool> _papier(List<LigneListe> lignes, FormeListe forme) async {
    final Map<String, ui.Image> photos = _photos
        ? await _lirePhotos(lignes)
        : <String, ui.Image>{};
    try {
      final DessinListe d = _dessin(lignes, photos: photos);
      if (d.arabe || lignes.any((LigneListe l) => contientArabe(l.nom))) {
        await attendrePolicesLivres();
      }
      if (!mounted) return false;
      setState(() => _pages = d.pages);
      final PapierASortir papier = PapierASortir(
        pages: d.pages,
        page: d.page,
        format: d.format,
        titre: '${_s.titre}, Rewayah Academy',
        langue: LocaleSettings.currentLocale.languageCode,
        creeLe: DateTime.now(),
      );
      void onPage(int i) {
        if (mounted) setState(() => _page = i);
      }

      if (forme == FormeListe.pdf) {
        return await enregistrerEnPdf(
          ref,
          papier,
          nom: _nomFichier('pdf'),
          onPage: onPage,
        );
      }
      await imprimerPapier(ref, papier, onPage: onPage);
      return true;
    } finally {
      for (final ui.Image i in photos.values) {
        i.dispose();
      }
    }
  }

  /// Les photos de [lignes], six a la fois. Une photo qui ne se lit pas laisse
  /// sa place vide : la liste sort quand meme.
  Future<Map<String, ui.Image>> _lirePhotos(List<LigneListe> lignes) async {
    final Map<String, ui.Image> lues = <String, ui.Image>{};
    final Iterator<LigneListe> suite = lignes
        .where((LigneListe l) => l.photoDe != null)
        .iterator;
    final Future<ui.Image?> Function(String) lire = ref.read(_photoProvider);
    Future<void> lecteur() async {
      while (suite.moveNext()) {
        final LigneListe l = suite.current;
        final ui.Image? i = await lire(l.photoDe!);
        if (i != null) lues[l.id] = i;
      }
    }

    await Future.wait(<Future<void>>[for (int i = 0; i < 6; i++) lecteur()]);
    return lues;
  }

  void _basculer(String cle) => setState(() {
    if (!_choix.remove(cle)) _choix.add(cle);
  });

  @override
  Widget build(BuildContext context) {
    final k = t.listesImprimees;
    final TextTheme textes = Theme.of(context).textTheme;
    final bool imprimable = ref.watch(imprimerPagesProvider) != null;
    final int plafond = _plafond;
    Widget bloc(String titre, List<Widget> puces) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Semantics(header: true, child: Text(titre, style: textes.titleSmall)),
          Ecart.vSm,
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: puces,
          ),
        ],
      ),
    );
    Widget nombre(int? n, String libelle) => FilterPill(
      key: ClesListeImprimee.nombre(n),
      libelle: libelle,
      retenue: _nombre == n,
      onPress: () => setState(() => _nombre = n),
    );
    Widget geste(FormeListe forme, Key cle, String libelle) => ActionPrincipale(
      key: cle,
      libelle: _enCours == forme && _pages > 0
          ? k.preparation(page: '$_page', pages: '$_pages')
          : libelle,
      niveau: forme == FormeListe.pdf
          ? NiveauAction.principale
          : NiveauAction.secondaire,
      enCours: _enCours == forme,
      onPress: () => unawaited(_faire(forme)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        bloc(k.combien, <Widget>[
          if (_s.choisis.isNotEmpty) nombre(0, k.cochees(n: _s.choisis.length)),
          nombre(null, k.toutes(n: '${_s.total}')),
          for (final int n in const <int>[10, 25, 50, 100, 250])
            if (n < _s.total && n <= plafond) nombre(n, k.premieres(n: '$n')),
        ]),
        if (_nombre == null && _s.total > plafond) ...<Widget>[
          Text(k.plafond(n: '$plafond'), style: textes.bodyMedium),
          Ecart.vXl,
        ],
        bloc(k.forme, <Widget>[
          FilterPill(
            libelle: k.tableau,
            retenue: !_fiches,
            onPress: () => setState(() => _fiches = false),
          ),
          FilterPill(
            key: ClesListeImprimee.fiches,
            libelle: k.fiches,
            retenue: _fiches,
            onPress: () => setState(() => _fiches = true),
          ),
        ]),
        bloc(k.quoi, <Widget>[
          if (_s.avecPhoto)
            FilterPill(
              key: ClesListeImprimee.photos,
              libelle: k.photo,
              retenue: _photos,
              onPress: () => setState(() => _photos = !_photos),
            ),
          for (final DonneeListe d in _s.donnees)
            FilterPill(
              key: ClesListeImprimee.donnee(d.cle),
              libelle: d.titre,
              retenue: _choix.contains(d.cle),
              onPress: () => _basculer(d.cle),
            ),
        ]),
        _Apercu(
          dessin: _dessin(
            (_nombre == 0 ? _s.choisis : _s.apercu).take(_combien).toList(),
          ),
        ),
        Ecart.vXl,
        geste(FormeListe.pdf, ClesListeImprimee.pdf, k.pdf),
        if (imprimable) ...<Widget>[
          Ecart.vMd,
          geste(FormeListe.impression, ClesListeImprimee.imprimer, k.imprimer),
        ],
        if (!_fiches) ...<Widget>[
          Ecart.vMd,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: LienFleche(
              key: ClesListeImprimee.tableur,
              libelle: k.tableur,
              fleche: false,
              enCours: _enCours == FormeListe.tableau,
              onPress: () => unawaited(_faire(FormeListe.tableau)),
            ),
          ),
        ],
        Ecart.vLg,
        Text(
          k.journal,
          style: AppPalette.of(context).inkMuted
              .applyTo(textes.bodyMedium ?? const TextStyle()),
        ),
      ],
    );
  }
}

/// Lit la photo d'une personne, avec le lecteur des cartes de membre.
final Provider<Future<ui.Image?> Function(String personne)> _photoProvider =
    Provider<Future<ui.Image?> Function(String personne)>(
      (Ref ref) =>
          (String personne) => ref.read(lirePhotoCarteProvider)(ref, personne),
    );

/// La premiere page, reduite a la largeur de la feuille.
class _Apercu extends StatelessWidget {
  const _Apercu({required this.dessin});

  final DessinListe dessin;

  @override
  Widget build(BuildContext context) {
    if (dessin.lignes.isEmpty) return const SizedBox.shrink();
    final Size taille = dessin.format.taille;
    return Semantics(
      label: t.listesImprimees.apercu,
      excludeSemantics: true,
      child: DecoratedBox(
        key: ClesListeImprimee.apercu,
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: AppRadius.arrondiSm,
          border: Border.fromBorderSide(
            AppPalette.of(context).borderResting.asBorderSide(),
          ),
        ),
        child: ClipRRect(
          borderRadius: AppRadius.arrondiSm,
          child: AspectRatio(
            aspectRatio: taille.aspectRatio,
            child: FittedBox(
              child: MediaQuery.withNoTextScaling(child: dessin.page(0)),
            ),
          ),
        ),
      ),
    );
  }
}
