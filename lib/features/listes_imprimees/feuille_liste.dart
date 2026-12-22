// « Imprimer la liste » : trois menus sur une ligne (combien de personnes, sous
// quelle forme, avec quelles donnees), puis l'apercu, qui dit ce qui sortira,
// photos comprises.
// Le serveur note l'impression au journal avant que le papier parte.
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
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
import '../../core/recrutement/port_signature_contrat.dart'
    show nomDuCompteProvider;
import '../../core/tc_bibliotheque/contenu_arabe.dart' show contientArabe;
import '../../core/tc_telechargement/port_enregistrement_fichier.dart';
import '../../core/theme/app_metriques.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/menu_commun.dart';
import '../../core/widgets/pressable.dart';
import '../carte_membre/preparation_carte.dart' show lirePhotoCarteProvider;
import '../carte_membre/textes_carte.dart' show dateCarte;
import '../fiche_partage/bandeau_papier.dart';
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

  /// Le menu du nombre de personnes.
  static const Key personnes = ValueKey<String>('liste-imprimer-personnes');

  /// Le menu de la forme.
  static const Key forme = ValueKey<String>('liste-imprimer-forme');

  /// Le menu du contenu : photo et donnees, a cocher.
  static const Key contenu = ValueKey<String>('liste-imprimer-contenu');

  /// L'apercu.
  static const Key apercu = ValueKey<String>('liste-imprimer-apercu');

  /// L'entree « Photo ».
  static const Key photos = ValueKey<String>('liste-imprimer-photos');

  /// L'entree « Un tableau ».
  static const Key tableau = ValueKey<String>('liste-imprimer-tableau');

  /// L'entree « Une fiche par personne ».
  static const Key fiches = ValueKey<String>('liste-imprimer-fiches');

  /// L'entree d'un nombre de personnes ; `null` : toute la liste.
  static Key nombre(int? n) => ValueKey<String>('liste-imprimer-n-$n');

  /// L'entree d'une donnee.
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

  /// Les photos deja lues, a leur taille de papier ; `null` : sans photo. Elles
  /// servent a l'apercu, puis au papier.
  final Map<String, ui.Image?> _images = <String, ui.Image?>{};

  /// Qui imprime, lu pendant la construction : le papier se dessine aussi hors
  /// d'elle, ou un provider ne s'ecoute pas.
  String _par = '';

  SourceListe get _s => widget.source;

  @override
  void initState() {
    super.initState();
    if (_s.choisis.isNotEmpty) _nombre = 0;
  }

  @override
  void dispose() {
    for (final ui.Image? i in _images.values) {
      i?.dispose();
    }
    super.dispose();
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

  DessinListe _dessin(List<LigneListe> lignes) {
    final b = t.listesImprimees.bandeau;
    final DateTime maintenant = DateTime.now();
    final String jour = dateCarte(t, maintenant);
    String deux(int n) => n.toString().padLeft(2, '0');
    // Un resume de l'apercu seul serait faux : il attend toute la liste.
    final String resume = lignes.length < _combien ? '' : _resume(lignes);
    return DessinListe(
      titre: _s.titre,
      precision: <String>[
        t.listesImprimees.personnes(n: _combien),
        ?_s.precision,
      ].join(' · '),
      donnees: _donnees,
      lignes: lignes,
      date: jour,
      arabe: LocaleSettings.currentLocale == AppLocale.ar,
      espace: switch (_s.type) {
        TypeListe.eleves => EspaceCarte.eleve,
        TypeListe.enseignants => EspaceCarte.enseignant,
        TypeListe.equipe => EspaceCarte.equipe,
      },
      avecPhotos: _photos,
      photos: <String, ui.Image>{
        for (final MapEntry<String, ui.Image?> e in _images.entries)
          e.key: ?e.value,
      },
      fiches: _fiches,
      interne: true,
      gravure: BandeauPapier.jourGrave(maintenant),
      infos: <(String, String)>[
        (
          b.faitLe,
          b.heure(
            date: jour,
            heure: '${deux(maintenant.hour)}:${deux(maintenant.minute)}',
          ),
        ),
        if (_par.isNotEmpty) (b.faitPar, _par),
        if (_fiches)
          (b.liste, <String>[_s.titre, ?_s.precision].join(' · '))
        else if (resume.isNotEmpty)
          (b.resume, resume),
      ],
    );
  }

  /// Ce que la liste compte : par genre, puis par situation ou par fonction.
  String _resume(List<LigneListe> lignes) {
    String par(String cle) {
      final Map<String, int> n = <String, int>{};
      for (final LigneListe l in lignes) {
        final String v = l.valeurs[cle] ?? '';
        if (v.isNotEmpty) n[v] = (n[v] ?? 0) + 1;
      }
      final List<MapEntry<String, int>> tries = n.entries.toList()
        ..sort(
          (MapEntry<String, int> a, MapEntry<String, int> b) =>
              b.value.compareTo(a.value),
        );
      return tries
          .take(3)
          .map(
            (MapEntry<String, int> e) => t.listesImprimees.bandeau.compte(
              valeur: e.key,
              n: '${e.value}',
            ),
          )
          .join(', ');
    }

    return <String>[
      par('genre'),
      par(_s.type == TypeListe.equipe ? 'fonction' : 'situation'),
    ].where((String s) => s.isNotEmpty).join(' · ');
  }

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
    if (_photos) await _lirePhotos(lignes);
    if (!mounted) return false;
    final DessinListe d = _dessin(lignes);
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
      return enregistrerEnPdf(
        ref,
        papier,
        nom: _nomFichier('pdf'),
        onPage: onPage,
      );
    }
    await imprimerPapier(ref, papier, onPage: onPage);
    return true;
  }

  /// Lit les photos de [lignes] qui manquent, douze a la fois. Une photo qui ne
  /// se lit pas laisse les initiales : la liste sort quand meme.
  Future<void> _lirePhotos(List<LigneListe> lignes) async {
    final Iterator<LigneListe> suite = lignes
        .where(
          (LigneListe l) => l.photoDe != null && !_images.containsKey(l.id),
        )
        .toList()
        .iterator;
    final Future<ui.Image?> Function(String) lire = ref.read(_photoProvider);
    Future<void> lecteur() async {
      while (mounted && suite.moveNext()) {
        final LigneListe l = suite.current;
        final ui.Image? i = await lire(l.photoDe!);
        if (!mounted || _images.containsKey(l.id)) {
          i?.dispose();
          continue;
        }
        _images[l.id] = i;
      }
    }

    await Future.wait(<Future<void>>[for (int i = 0; i < 12; i++) lecteur()]);
  }

  /// Les personnes de l'apercu.
  List<LigneListe> get _apercu =>
      (_nombre == 0 ? _s.choisis : _s.apercu).take(_combien).toList();

  /// Change un choix, puis lit les photos que l'apercu montre.
  void _choisir(VoidCallback choix) {
    setState(choix);
    if (!_photos) return;
    final List<LigneListe> vues = _apercu;
    unawaited(
      _lirePhotos(vues.take(_fiches ? 1 : _dessin(vues).parPremiere).toList())
          .then((void _) {
            if (mounted) setState(() {});
          }),
    );
  }

  void _basculer(String cle) => _choisir(() {
    if (!_choix.remove(cle)) _choix.add(cle);
  });

  @override
  Widget build(BuildContext context) {
    final k = t.listesImprimees;
    _par = (ref.watch(nomDuCompteProvider).value ?? '').trim();
    final TextTheme textes = Theme.of(context).textTheme;
    final bool imprimable = ref.watch(imprimerPagesProvider) != null;
    final int plafond = _plafond;
    PopupMenuEntry<VoidCallback> entree(
      Key cle,
      String libelle,
      VoidCallback choix, {
      required bool choisie,
    }) => PopupMenuItem<VoidCallback>(
      key: cle,
      value: choix,
      height: AppMetriques.of(context).cibleTactile,
      padding: EdgeInsets.zero,
      child: LigneEntreeMenu(
        child: LibelleCoche(libelle: libelle, cochee: choisie),
      ),
    );
    PopupMenuEntry<VoidCallback> nombre(int? n, String libelle) => entree(
      ClesListeImprimee.nombre(n),
      libelle,
      () => _nombre = n,
      choisie: _nombre == n,
    );
    final int donnees = _choix.length + (_photos ? 1 : 0);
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
        Row(
          spacing: AppSpacing.sm,
          children: <Widget>[
            _Menu(
              key: ClesListeImprimee.personnes,
              titre: k.combien,
              valeur: _nombre == null && _s.total <= plafond
                  ? k.valeur.toutes(n: '${_s.total}')
                  : '$_combien',
              onChoix: _choisir,
              entrees: () => <PopupMenuEntry<VoidCallback>>[
                if (_s.choisis.isNotEmpty)
                  nombre(0, k.cochees(n: _s.choisis.length)),
                nombre(null, k.toutes(n: '${_s.total}')),
                for (final int n in const <int>[10, 25, 50, 100, 250])
                  if (n < _s.total && n <= plafond)
                    nombre(n, k.premieres(n: '$n')),
              ],
            ),
            _Menu(
              key: ClesListeImprimee.forme,
              titre: k.forme,
              valeur: _fiches ? k.valeur.fiches : k.valeur.tableau,
              onChoix: _choisir,
              entrees: () => <PopupMenuEntry<VoidCallback>>[
                entree(
                  ClesListeImprimee.tableau,
                  k.tableau,
                  () => _fiches = false,
                  choisie: !_fiches,
                ),
                entree(
                  ClesListeImprimee.fiches,
                  k.fiches,
                  () => _fiches = true,
                  choisie: _fiches,
                ),
              ],
            ),
            _Menu(
              key: ClesListeImprimee.contenu,
              titre: k.quoi,
              valeur: k.valeur.donnees(n: donnees),
              onChoix: _choisir,
              entrees: () => <PopupMenuEntry<VoidCallback>>[
                if (_s.avecPhoto)
                  EntreeCochable<VoidCallback>(
                    key: ClesListeImprimee.photos,
                    libelle: k.photo,
                    cochee: _photos,
                    onChange: (bool v) => _choisir(() => _photos = v),
                  ),
                for (final DonneeListe d in _s.donnees)
                  EntreeCochable<VoidCallback>(
                    key: ClesListeImprimee.donnee(d.cle),
                    libelle: d.titre,
                    cochee: _choix.contains(d.cle),
                    onChange: (bool _) => _basculer(d.cle),
                  ),
              ],
            ),
          ],
        ),
        if (_nombre == null && _s.total > plafond) ...<Widget>[
          Ecart.vMd,
          Text(k.plafond(n: '$plafond'), style: textes.bodyMedium),
        ],
        Ecart.vLg,
        _Apercu(dessin: _dessin(_apercu)),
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

/// Lit la photo d'une personne, avec le lecteur des cartes de membre, et la
/// ramene a la taille du papier : cent photos d'appareil ne tiennent pas en
/// memoire.
final Provider<Future<ui.Image?> Function(String personne)> _photoProvider =
    Provider<Future<ui.Image?> Function(String personne)>(
      (Ref ref) => (String personne) async {
        final ui.Image? lue = await ref.read(lirePhotoCarteProvider)(
          ref,
          personne,
        );
        return lue == null ? null : _reduire(lue);
      },
    );

/// [image], son petit cote ramene a [cote] points.
Future<ui.Image> _reduire(ui.Image image, {int cote = 400}) async {
  final double e = cote / math.min(image.width, image.height);
  if (e >= 1) return image;
  final int l = (image.width * e).round();
  final int h = (image.height * e).round();
  final ui.PictureRecorder r = ui.PictureRecorder();
  Canvas(r).drawImageRect(
    image,
    Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
    Offset.zero & Size(l.toDouble(), h.toDouble()),
    Paint()..filterQuality = FilterQuality.medium,
  );
  final ui.Picture p = r.endRecording();
  try {
    return await p.toImage(l, h);
  } finally {
    p.dispose();
    image.dispose();
  }
}

/// Un des trois menus : son nom, ce qui est choisi, et la liste au toucher.
class _Menu extends StatelessWidget {
  const _Menu({
    required this.titre,
    required this.valeur,
    required this.entrees,
    required this.onChoix,
    super.key,
  });

  final String titre;
  final String valeur;
  final List<PopupMenuEntry<VoidCallback>> Function() entrees;
  final ValueChanged<VoidCallback> onChoix;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    return Expanded(
      child: MenuAncre<VoidCallback>(
        libelle: '$titre : $valeur',
        arrondiFocus: AppRadius.arrondiSm,
        contraintes: contraintesMenu,
        itemBuilder: (BuildContext _) => entrees(),
        onSelected: onChoix,
        declencheur: (BuildContext _, EtatPression etat) => DecoratedBox(
          decoration: BoxDecoration(
            color: etat.survole
                ? palette.washAccent.background
                : palette.surfaceRaised.background,
            borderRadius: AppRadius.arrondiSm,
            border: Border.fromBorderSide(palette.borderStrong.asBorderSide()),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: TexteSansCoupure(
                        titre,
                        style: palette.inkMuted.applyTo(
                          textes.bodySmall ?? const TextStyle(),
                        ),
                      ),
                    ),
                    Icon(
                      AppIcons.menuDeroulant.repos,
                      size: AppSpacing.lg,
                      color: palette.inkMuted.asIconTheme().color,
                    ),
                  ],
                ),
                TexteSansCoupure(
                  valeur,
                  style: palette.inkStrong.applyTo(
                    textes.labelLarge ?? const TextStyle(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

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
