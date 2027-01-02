// « Ma carte de membre » : la carte d'une personne, vue de son Compte, de la
// fiche d'un enfant ou du dossier que tient la direction. Une seule page pour
// tous : le serveur dit de qui elle est et ce que l'on peut en faire.
//
// Ouvrir la page ne cree rien. Sans carte, elle montre l'apercu et un bouton
// « Creer la carte » ; avec une carte, telecharger, imprimer, partager, et la
// refaire (l'ancienne cesse d'etre valable, dit avant le geste).
library;

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/documents/carte_membre.dart';
import '../../core/documents/ecrivain_pdf.dart';
import '../../core/documents/format_page.dart';
import '../../core/documents/impression.dart';
import '../../core/documents/rendu_hors_ecran.dart';
import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/partage_offre/port_partage_offre.dart';
import '../../core/reseau/etat_sans_donnees.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/tc_telechargement/port_enregistrement_fichier.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/bandeau_attention.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/carte_lignes.dart';
import '../../core/widgets/controle_segmente.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/page_compte.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/selecteur_section.dart';
import '../../core/widgets/setting_row.dart';
import '../../core/widgets/skeleton.dart';
import '../admin_personnes/dossier/feuille_confirmation.dart';
import '../documents_attestes/section_attestes.dart';
import '../exporter/exporter_mes_papiers.dart';
import 'dessin_carte.dart';
import 'feuille_carte.dart';
import 'image_partage_carte.dart';
import 'preparation_carte.dart';
import 'textes_carte.dart';

/// Les cles de la page, pour les tests.
abstract final class ClesCarteMembre {
  /// Le recto.
  static const Key recto = ValueKey<String>('carte-membre-recto');

  /// Le verso.
  static const Key verso = ValueKey<String>('carte-membre-verso');

  /// L'image a partager.
  static const Key image = ValueKey<String>('carte-membre-image');

  /// « Créer la carte ».
  static const Key creer = ValueKey<String>('carte-membre-creer');

  /// « Télécharger ».
  static const Key telecharger = ValueKey<String>('carte-membre-telecharger');

  /// « Imprimer ».
  static const Key imprimer = ValueKey<String>('carte-membre-imprimer');

  /// « Partager ».
  static const Key partager = ValueKey<String>('carte-membre-partager');

  /// « Enregistrer l'image ».
  static const Key enregistrer = ValueKey<String>('carte-membre-enregistrer');

  /// « Refaire la carte ».
  static const Key refaire = ValueKey<String>('carte-membre-refaire');

  /// Le bouton de la feuille « Refaire la carte ».
  static const Key refaireConfirmer = ValueKey<String>(
    'carte-membre-refaire-confirmer',
  );

  /// « Annuler la carte ».
  static const Key annuler = ValueKey<String>('carte-membre-annuler');

  /// Le choix de la langue.
  static const Key langue = ValueKey<String>('carte-membre-langue');

  /// Le choix de la photo.
  static const Key photo = ValueKey<String>('carte-membre-photo');
}

/// La page de la carte de membre.
class CarteMembrePage extends ConsumerWidget {
  /// Cree la page de [personneId], ou de la personne connectee.
  const CarteMembrePage({
    required this.onRetour,
    this.personneId,
    this.onFiche,
    super.key,
  });

  /// Ouvre la fiche de cette personne, si c'est un eleve ; la direction seule.
  final ValueChanged<String>? onFiche;

  /// La personne demandee : une demande, jamais une autorisation.
  final String? personneId;

  /// Le retour.
  final VoidCallback onRetour;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = t.carteMembre;
    final AsyncValue<DossierCartes?> lecture = ref.watch(
      cartesMembreProvider(personneId),
    );
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    void relire() => ref.invalidate(cartesMembreProvider(personneId));
    final DossierCartes? lu = lecture.value;

    return PageShell(
      titre: personneId == null
          ? k.titre
          : lu == null || lu.prenom.isEmpty
          ? k.lignePersonne
          : k.titrePersonne(dePrenom: deDevant(lu.prenom)),
      onRetour: onRetour,
      child: ColonneSousPage(
        child: sansDonneesHorsLigne(lecture, horsLigne: horsLigne)
            ? EtatSansDonnees(quoi: k.sansDonnees, onAction: relire)
            : BlocAsynchrone<DossierCartes?>(
                valeur: lecture,
                squelette: const _Attente(),
                onReessayer: relire,
                construire: (DossierCartes? d) => d == null || d.places.isEmpty
                    ? EtatSysteme(
                        nature: NatureEtat.introuvable,
                        portee: PorteeEtat.page,
                        titre: k.aucune.titre,
                        phrase: k.aucune.phrase,
                        libelleAction: k.aucune.retour,
                        onAction: onRetour,
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          // « Exporter » en haut : ce que cette page sait sortir.
                          ExporterMesPapiers(
                            personneId: d.personneId,
                            demandee: personneId,
                            espaces: <EspaceCarte>{
                              for (final PlaceCarte p in d.places) p.espace,
                            },
                          ),
                          SectionHeader(titre: k.titreRepli),
                          Ecart.vMd,
                          _Cartes(dossier: d, demandee: personneId),
                          SectionDocumentsAttestes(
                            personneId: d.personneId,
                            demandee: personneId,
                            fiche: switch (onFiche) {
                              final ValueChanged<String> ouvrir
                                  when d.places.any(
                                    (PlaceCarte p) =>
                                        p.espace == EspaceCarte.eleve,
                                  ) =>
                                () => ouvrir(d.personneId),
                              _ => null,
                            },
                          ),
                        ],
                      ),
              ),
      ),
    );
  }
}

/// La forme de la carte, pendant qu'elle se charge.
class _Attente extends StatelessWidget {
  const _Attente();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      Skeleton.texte(lignes: 1),
      Ecart.vLg,
      _Faces(recto: null, verso: null),
    ],
  );
}

/// Les espaces de la personne : une carte par espace.
class _Cartes extends StatefulWidget {
  const _Cartes({required this.dossier, required this.demandee});

  final DossierCartes dossier;
  final String? demandee;

  @override
  State<_Cartes> createState() => _CartesState();
}

class _CartesState extends State<_Cartes> {
  EspaceCarte? _choisi;

  @override
  Widget build(BuildContext context) {
    final List<PlaceCarte> places = widget.dossier.places;
    final PlaceCarte place = places.firstWhere(
      (PlaceCarte p) => p.espace == _choisi,
      orElse: () => places.first,
    );
    final e = t.carteMembre.espaces;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (places.length > 1) ...<Widget>[
          SelecteurSection<EspaceCarte>(
            libelle: t.carteMembre.titreRepli,
            valeur: place.espace,
            sections: <Segment<EspaceCarte>>[
              for (final PlaceCarte p in places)
                Segment<EspaceCarte>(
                  valeur: p.espace,
                  libelle: switch (p.espace) {
                    EspaceCarte.eleve => e.eleve,
                    EspaceCarte.tuteur => e.tuteur,
                    EspaceCarte.enseignant => e.enseignant,
                    EspaceCarte.equipe => e.equipe,
                    EspaceCarte.direction => e.direction,
                  },
                ),
            ],
            onChange: (EspaceCarte v) => setState(() => _choisi = v),
          ),
          Ecart.vXl,
        ],
        _Carte(
          // Une autre carte repart d'un etat neuf : ses images ne servent pas a
          // celle d'avant.
          key: ValueKey<String>(
            '${place.espace.name}-${place.carte?.code ?? 'aucune'}',
          ),
          dossier: widget.dossier,
          place: place,
          demandee: widget.demandee,
        ),
      ],
    );
  }
}

class _Carte extends ConsumerStatefulWidget {
  const _Carte({
    required this.dossier,
    required this.place,
    required this.demandee,
    super.key,
  });

  final DossierCartes dossier;
  final PlaceCarte place;
  final String? demandee;

  @override
  ConsumerState<_Carte> createState() => _CarteState();
}

/// Le geste en cours : son bouton montre l'attente, les autres patientent.
enum _Geste { creer, telecharger, imprimer, partager, enregistrer }

class _CarteState extends ConsumerState<_Carte> {
  _Geste? _enCours;
  late LangueCarte _langue = _langueDeLEcran();
  late bool _photo = widget.dossier.aUnePhoto;
  FormeImageCarte _forme = FormeImageCarte.carree;

  /// L'image a partager, peinte d'avance : le menu de partage doit s'ouvrir
  /// dans le geste de la personne, sans calcul entre les deux. `null` : la
  /// peinture a echoue, et le bouton la recommence.
  final Map<FormeImageCarte, Uint8List?> _images =
      <FormeImageCarte, Uint8List?>{};
  final Set<FormeImageCarte> _enPeinture = <FormeImageCarte>{};

  static LangueCarte _langueDeLEcran() =>
      switch (LocaleSettings.currentLocale) {
        AppLocale.fr => LangueCarte.fr,
        AppLocale.en => LangueCarte.en,
        AppLocale.ar => LangueCarte.ar,
      };

  bool get _lecture => widget.dossier.droit == DroitCarte.lecture;

  /// Ce que la page dessine : la carte creee, ou l'apercu avec les choix.
  FaitsCarte get _faits {
    final CarteEmise? carte = widget.place.carte;
    if (carte != null) return carte.faits;
    final FaitsCarte f = widget.place.faits;
    return FaitsCarte(
      prenom: f.prenom,
      nom: f.nom,
      matricule: f.matricule,
      espace: f.espace,
      fonction: f.fonction,
      feminin: f.feminin,
      mineur: f.mineur,
      photo: _photo,
      membreDepuis: f.membreDepuis,
      langue: _langue,
    );
  }

  void _dire(String phrase) =>
      ref.read(avisEphemereProvider.notifier).dire(phrase);

  /// Fait [geste] en montrant l'attente sur son bouton, puis dit la phrase
  /// rendue ; en echec, [echec].
  Future<void> _faire(
    _Geste geste,
    Future<String?> Function() faire,
    String Function(Object erreur) echec,
  ) async {
    if (_enCours != null) return;
    setState(() => _enCours = geste);
    String? phrase;
    try {
      phrase = await faire();
    } on Object catch (e) {
      phrase = echec(e);
    }
    if (!mounted) return;
    setState(() => _enCours = null);
    if (phrase != null) _dire(phrase);
  }

  String _phraseDuRefus(Object e) {
    final x = t.carteMembre.echec;
    return switch (e) {
      CarteRefusee(raison: RefusCarte.acces) => x.acces,
      CarteRefusee(raison: RefusCarte.pasMembre) => x.pasMembre,
      CarteRefusee(raison: RefusCarte.tropDeCartes) => x.tropDeCartes,
      _ => x.panne,
    };
  }

  Future<void> _creer(
    LangueCarte langue, {
    required bool photo,
    required bool refaire,
  }) => _faire(_Geste.creer, () async {
    await ref
        .read(portCarteMembreProvider)!
        .creer(
          personneId: widget.dossier.personneId,
          espace: widget.place.espace,
          langue: langue,
          photo: photo,
          refaire: refaire,
        );
    if (!mounted) return null;
    // L'avis d'abord : la carte relue remplace cet etat.
    _dire(t.carteMembre.fait.creee);
    ref.invalidate(cartesMembreProvider(widget.demandee));
    return null;
  }, _phraseDuRefus);

  Future<PagePeinte> _peindre(
    Widget page, {
    required Size taille,
    required double echelle,
  }) => ref.read(peindrePageProvider)(
    page,
    taille: taille,
    echelle: echelle,
    sens: TextDirection.ltr,
  );

  Future<void> _telecharger(PreparationCarte p) =>
      _faire(_Geste.telecharger, () async {
        // Laisse l'anneau d'attente paraitre avant le calcul.
        await WidgetsBinding.instance.endOfFrame;
        final List<PagePdf> pages = <PagePdf>[];
        for (final Widget face in <Widget>[
          RectoCarte(faits: _faits, textes: p.textes, photo: p.photo),
          VersoCarte(faits: _faits, textes: p.textes),
        ]) {
          const FormatPage f = FormatPage.carte;
          final PagePeinte page = await _peindre(
            face,
            taille: f.taille,
            echelle: f.echellePour(600),
          );
          pages.add(
            PagePdf(
              largeurMm: f.largeurMm,
              hauteurMm: f.hauteurMm,
              largeur: page.largeur,
              hauteur: page.hauteur,
              rvb: await page.enRvb(),
            ),
          );
          page.fermer();
        }
        final Uint8List pdf = await ecrirePdf(
          pages: pages,
          titre: '${p.textes.carteMembre.titreRepli}, ${_faits.nomComplet}',
          langue: _faits.langue.name,
          creeLe: widget.place.carte!.emiseLe,
        );
        final String? destination = await ref
            .read(portEnregistrementFichierProvider)
            .enregistrerCopie(
              octets: pdf,
              nomFichierPropose: 'rewayah-carte-${_faits.matricule}.pdf',
              typeMime: 'application/pdf',
            );
        // Hors du web, `null` est la fermeture de la boite : aucun message.
        return destination != null || kIsWeb
            ? t.carteMembre.fait.telechargee
            : null;
      }, (Object _) => t.carteMembre.echec.telechargement);

  Future<void> _imprimer(PreparationCarte p, ImprimerPages imprimer) =>
      _faire(_Geste.imprimer, () async {
        await WidgetsBinding.instance.endOfFrame;
        const FormatPage f = FeuilleCarte.format;
        final PagePeinte page = await _peindre(
          FeuilleCarte(faits: _faits, textes: p.textes, photo: p.photo),
          taille: f.taille,
          echelle: f.echellePour(300),
        );
        final Uint8List png = await page.enPng();
        page.fermer();
        await imprimer(<PageImprimee>[
          PageImprimee(png: png, format: f),
        ], p.textes.carteMembre.titreRepli);
        return t.carteMembre.fait.impression;
      }, (Object _) => t.carteMembre.echec.impression);

  /// Peint l'image a partager de la forme choisie, si elle ne l'est pas encore.
  Future<void> _preparerImage(PreparationCarte p) async {
    final FormeImageCarte forme = _forme;
    if (_images.containsKey(forme) || widget.place.carte == null || _lecture) {
      return;
    }
    // Chaque reconstruction rappelle cette methode : une seule peinture a la fois.
    if (!_enPeinture.add(forme)) return;
    try {
      final PagePeinte page = await _peindre(
        ImagePartageCarte(
          faits: _faits,
          textes: p.textes,
          photo: p.photo,
          forme: forme,
        ),
        taille: forme.taille,
        echelle: 1,
      );
      final Uint8List png = await page.enPng();
      page.fermer();
      if (mounted) setState(() => _images[forme] = png);
    } on Object {
      if (mounted) {
        setState(() => _images[forme] = null);
        _dire(t.carteMembre.echec.rendu);
      }
    } finally {
      _enPeinture.remove(forme);
    }
  }

  /// Ce que fait un bouton d'image : [geste] si elle est prete, la repeindre si
  /// elle a echoue, `null` (l'attente) pendant qu'elle se peint.
  VoidCallback? _avecImage(
    PreparationCarte? p,
    Future<void> Function(Uint8List png) geste,
  ) {
    if (p == null || !_images.containsKey(_forme)) return null;
    final Uint8List? png = _images[_forme];
    return png == null
        ? () => setState(() => _images.remove(_forme))
        : () => unawaited(geste(png));
  }

  Future<void> _partager(Uint8List png) => _faire(_Geste.partager, () async {
    final IssuePartage issue = await ref
        .read(portPartageOffreProvider)
        .partager(
          png: png,
          nomFichier: _nomImage,
          titre: t.carteMembre.partage.texte,
          texte: t.carteMembre.partage.texte,
          lien: null,
        );
    return issue == IssuePartage.partage ? t.carteMembre.fait.partagee : null;
  }, (Object _) => t.carteMembre.echec.partage);

  Future<void> _enregistrer(Uint8List png) =>
      _faire(_Geste.enregistrer, () async {
        final String? destination = await ref
            .read(portEnregistrementFichierProvider)
            .enregistrerCopie(
              octets: png,
              nomFichierPropose: _nomImage,
              typeMime: 'image/png',
            );
        return destination != null || kIsWeb
            ? t.carteMembre.fait.enregistree
            : null;
      }, (Object _) => t.carteMembre.echec.telechargement);

  /// Le fichier d'une image publique ne porte pas le matricule.
  String get _nomImage => 'rewayah-membre-${_forme.name}.png';

  Future<void> _ouvrirRefaire() async {
    final ({LangueCarte langue, bool photo})? choix =
        await AppBottomSheet.ouvrir<({LangueCarte langue, bool photo})>(
          context,
          titre: t.carteMembre.refaire.titre,
          constructeur: (BuildContext _) => _FeuilleRefaire(
            langue: _faits.langue,
            photo: _faits.photo || widget.dossier.aUnePhoto,
            aUnePhoto: widget.dossier.aUnePhoto,
          ),
        );
    if (choix == null || !mounted) return;
    await _creer(choix.langue, photo: choix.photo, refaire: true);
  }

  Future<void> _ouvrirAnnuler(CarteEmise carte) async {
    final bool? fait = await FeuilleConfirmation.ouvrir(
      context,
      titre: t.carteMembre.annuler.titre,
      phrase: t.carteMembre.annuler.consequence,
      libelleAction: t.carteMembre.actions.annuler,
      fait: t.carteMembre.fait.annulee,
      onConfirmer: (String motif, String _) =>
          ref.read(portCarteMembreProvider)!.annuler(carte.code, motif: motif),
    );
    if (fait != true || !mounted) return;
    ref.invalidate(cartesMembreProvider(widget.demandee));
  }

  @override
  Widget build(BuildContext context) {
    final k = t.carteMembre;
    final FaitsCarte faits = _faits;
    final CarteEmise? carte = widget.place.carte;
    final AsyncValue<Traductions> mots = ref.watch(
      motsCarteProvider((
        langue: faits.langue,
        arabe: faits.langue == LangueCarte.ar || nomEnArabe(faits),
      )),
    );
    // Lue une fois, meme quand la carte n'en porte pas : le choix « Mettre la
    // photo » repond alors tout de suite.
    final AsyncValue<ui.Image?> photo = widget.dossier.aUnePhoto || faits.photo
        ? ref.watch(photoCarteProvider(widget.dossier.personneId))
        : const AsyncData<ui.Image?>(null);
    final Traductions? textesCarte = mots.value;
    final PreparationCarte? p = textesCarte == null || photo.isLoading
        ? null
        : PreparationCarte(
            textes: textesCarte,
            photo: faits.photo ? photo.value : null,
          );
    if (p != null) {
      WidgetsBinding.instance.addPostFrameCallback((Duration _) {
        if (mounted) unawaited(_preparerImage(p));
      });
    }
    final ImprimerPages? imprimer = ref.watch(imprimerPagesProvider);
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle doux = AppPalette.of(context).inkMuted
        .applyTo(textes.bodyMedium ?? const TextStyle());

    Widget bouton(
      Key cle,
      String libelle,
      _Geste geste,
      VoidCallback? onPress, {
      bool plein = false,
    }) => ActionPrincipale(
      key: cle,
      libelle: libelle,
      niveau: plein ? NiveauAction.principale : NiveauAction.secondaire,
      affirmee: plein,
      pleineLargeur: false,
      enCours: _enCours == geste || onPress == null,
      onPress: onPress ?? () {},
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(_etat(carte), style: textes.bodyLarge),
        if (carte != null && carte.aRefaire) ...<Widget>[
          Ecart.vLg,
          BandeauAttention(titre: k.etat.aRefaire, message: ''),
        ],
        Ecart.vLg,
        if (mots.hasError && p == null)
          EtatSysteme(
            nature: NatureEtat.echecServeur,
            phrase: k.echec.rendu,
            onAction: () => ref.invalidate(motsCarteProvider),
          )
        else
          _Faces(
            recto: p == null
                ? null
                : Semantics(
                    key: ClesCarteMembre.recto,
                    image: true,
                    label: k.apercu.recto(dePrenom: deDevant(faits.prenom)),
                    child: ExcludeSemantics(
                      child: RectoCarte(
                        faits: faits,
                        textes: p.textes,
                        photo: p.photo,
                      ),
                    ),
                  ),
            verso: carte == null
                ? null
                : p == null
                ? const SizedBox.shrink()
                : Semantics(
                    key: ClesCarteMembre.verso,
                    image: true,
                    label: k.apercu.verso,
                    child: ExcludeSemantics(
                      child: VersoCarte(faits: faits, textes: p.textes),
                    ),
                  ),
          ),
        if (carte == null && !_lecture) ...<Widget>[
          Ecart.vXl,
          _Choix(
            langue: _langue,
            photo: _photo,
            aUnePhoto: widget.dossier.aUnePhoto,
            onLangue: (LangueCarte v) => setState(() => _langue = v),
            onPhoto: (bool v) => setState(() => _photo = v),
          ),
          Ecart.vXl,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: bouton(
              ClesCarteMembre.creer,
              k.actions.creer,
              _Geste.creer,
              () => unawaited(_creer(_langue, photo: _photo, refaire: false)),
              plein: true,
            ),
          ),
        ],
        if (carte != null) ...<Widget>[
          Ecart.vXl,
          Wrap(
            spacing: AppSpacing.lg,
            runSpacing: AppSpacing.md,
            children: <Widget>[
              bouton(
                ClesCarteMembre.telecharger,
                k.actions.telecharger,
                _Geste.telecharger,
                p == null ? null : () => unawaited(_telecharger(p)),
                plein: true,
              ),
              if (imprimer != null)
                bouton(
                  ClesCarteMembre.imprimer,
                  k.actions.imprimer,
                  _Geste.imprimer,
                  p == null ? null : () => unawaited(_imprimer(p, imprimer)),
                ),
            ],
          ),
          Ecart.vMd,
          Text(k.papier, style: doux),
          if (!_lecture) ...<Widget>[
            Ecart.vXl,
            Wrap(
              spacing: AppSpacing.xl,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                LienFleche(
                  key: ClesCarteMembre.refaire,
                  libelle: k.actions.refaire,
                  alignerEnDebut: true,
                  onPress: () => unawaited(_ouvrirRefaire()),
                ),
                if (widget.dossier.droit == DroitCarte.direction)
                  LienFleche(
                    key: ClesCarteMembre.annuler,
                    libelle: k.actions.annuler,
                    alignerEnDebut: true,
                    onPress: () => unawaited(_ouvrirAnnuler(carte)),
                  ),
              ],
            ),
            Ecart.vSection,
            _partage(p, faits, doux, bouton),
          ],
        ],
      ],
    );
  }

  /// Ce qui est vrai de cette carte, en une phrase.
  String _etat(CarteEmise? carte) {
    final e = t.carteMembre.etat;
    if (carte != null) {
      return e.creee(
        creee: dateCarte(t, carte.emiseLe.toLocal()),
        fin: dateCarte(t, carte.faits.valableJusquAu!),
      );
    }
    if (_lecture) return e.pasCreeeEnfant;
    if (widget.dossier.droit == DroitCarte.soi) return e.pasCreee;
    return e.pasCreeePersonne(dePrenom: deDevant(widget.dossier.prenom));
  }

  /// La hauteur de l'apercu de l'image a partager.
  static const double _hauteurApercu = 280;

  Widget _partage(
    PreparationCarte? p,
    FaitsCarte faits,
    TextStyle doux,
    Widget Function(
      Key cle,
      String libelle,
      _Geste geste,
      VoidCallback? onPress, {
      bool plein,
    })
    bouton,
  ) {
    final k = t.carteMembre;
    final bool image =
        ref.watch(portPartageOffreProvider).niveau == NiveauPartage.image;
    final Widget gestes = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(faits.mineur ? k.partage.mineur : k.partage.adulte, style: doux),
        Ecart.vLg,
        ControleSegmente<FormeImageCarte>(
          rectangle: true,
          valeur: _forme,
          segments: <Segment<FormeImageCarte>>[
            Segment<FormeImageCarte>(
              valeur: FormeImageCarte.carree,
              libelle: k.partage.carre,
            ),
            Segment<FormeImageCarte>(
              valeur: FormeImageCarte.verticale,
              libelle: k.partage.vertical,
            ),
          ],
          onChange: (FormeImageCarte v) => setState(() => _forme = v),
        ),
        Ecart.vLg,
        Wrap(
          spacing: AppSpacing.lg,
          runSpacing: AppSpacing.md,
          children: <Widget>[
            if (image)
              bouton(
                ClesCarteMembre.partager,
                k.actions.partager,
                _Geste.partager,
                _avecImage(p, _partager),
              ),
            bouton(
              ClesCarteMembre.enregistrer,
              k.actions.enregistrer,
              _Geste.enregistrer,
              _avecImage(p, _enregistrer),
            ),
          ],
        ),
      ],
    );
    final Size taille = _forme.taille;
    final Widget apercu = ConstrainedBox(
      constraints: BoxConstraints.tightFor(
        height: _hauteurApercu,
        width: _hauteurApercu * taille.width / taille.height,
      ),
      child: ClipRRect(
        borderRadius: AppRadius.arrondiXs,
        child: p == null
            ? const Skeleton(hauteur: _hauteurApercu)
            : Semantics(
                key: ClesCarteMembre.image,
                image: true,
                label: k.apercu.image(dePrenom: deDevant(faits.prenom)),
                child: ExcludeSemantics(
                  child: FittedBox(
                    child: ImagePartageCarte(
                      faits: faits,
                      textes: p.textes,
                      photo: p.photo,
                      forme: _forme,
                    ),
                  ),
                ),
              ),
      ),
    );
    final bool large = AppGabarit.de(context) != Gabarit.mobile;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionHeader(titre: k.partage.titre),
        Ecart.vMd,
        if (large)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              apercu,
              Ecart.hXxl,
              Expanded(child: gestes),
            ],
          )
        else ...<Widget>[
          Align(alignment: AlignmentDirectional.centerStart, child: apercu),
          Ecart.vLg,
          gestes,
        ],
      ],
    );
  }
}

/// Les deux faces, a leur proportion : cote a cote quand la place le permet,
/// l'une sous l'autre sinon. Une face nulle est en attente (recto) ou n'existe
/// pas encore (verso).
class _Faces extends StatelessWidget {
  const _Faces({required this.recto, required this.verso});

  final Widget? recto;
  final Widget? verso;

  /// La plus grande largeur d'une face a l'ecran.
  static const double largeurFace = 372;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    Widget face(Widget? dessin) => ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: largeurFace),
      child: AspectRatio(
        aspectRatio: 856 / 540,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: AppRadius.arrondiMd,
            border: Border.fromBorderSide(palette.contourCarte.asBorderSide()),
          ),
          child: ClipRRect(
            borderRadius: AppRadius.arrondiMd,
            child: dessin == null
                ? LayoutBuilder(
                    builder: (BuildContext _, BoxConstraints c) =>
                        Skeleton(hauteur: c.maxHeight),
                  )
                : FittedBox(child: dessin),
          ),
        ),
      ),
    );
    final Widget? dos = verso;
    return LayoutBuilder(
      builder: (BuildContext _, BoxConstraints c) =>
          c.maxWidth >= 2 * largeurFace
          ? Row(
              children: <Widget>[
                Flexible(child: face(recto)),
                if (dos != null) ...<Widget>[
                  Ecart.hLg,
                  Flexible(child: face(dos)),
                ],
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                face(recto),
                if (dos != null) ...<Widget>[Ecart.vLg, face(dos)],
              ],
            ),
    );
  }
}

/// Les seuls choix d'une carte : sa langue et la photo.
class _Choix extends StatelessWidget {
  const _Choix({
    required this.langue,
    required this.photo,
    required this.aUnePhoto,
    required this.onLangue,
    required this.onPhoto,
  });

  final LangueCarte langue;
  final bool photo;
  final bool aUnePhoto;
  final ValueChanged<LangueCarte> onLangue;
  final ValueChanged<bool> onPhoto;

  @override
  Widget build(BuildContext context) {
    final k = t.carteMembre;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(k.choix.langue, style: Theme.of(context).textTheme.titleSmall),
        Ecart.vSm,
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Semantics(
            container: true,
            explicitChildNodes: true,
            label: k.choix.langue,
            child: ControleSegmente<LangueCarte>(
              key: ClesCarteMembre.langue,
              rectangle: true,
              valeur: langue,
              segments: <Segment<LangueCarte>>[
                Segment<LangueCarte>(
                  valeur: LangueCarte.fr,
                  libelle: k.langues.fr,
                ),
                Segment<LangueCarte>(
                  valeur: LangueCarte.en,
                  libelle: k.langues.en,
                ),
                Segment<LangueCarte>(
                  valeur: LangueCarte.ar,
                  libelle: k.langues.ar,
                ),
              ],
              onChange: onLangue,
            ),
          ),
        ),
        Ecart.vLg,
        if (aUnePhoto)
          CarteLignes(
            lignes: <Widget>[
              SettingRow(
                key: ClesCarteMembre.photo,
                title: k.choix.photo,
                description: k.choix.photoDetail,
                icon: AppIcons.profil,
                controle: Switch.adaptive(value: photo, onChanged: onPhoto),
              ),
            ],
          )
        else
          Text(
            k.choix.sansPhoto,
            style: AppPalette.of(context).inkMuted.applyTo(
              Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
            ),
          ),
      ],
    );
  }
}

/// « Refaire la carte » : la consequence d'abord, puis les memes choix.
class _FeuilleRefaire extends StatefulWidget {
  const _FeuilleRefaire({
    required this.langue,
    required this.photo,
    required this.aUnePhoto,
  });

  final LangueCarte langue;
  final bool photo;
  final bool aUnePhoto;

  @override
  State<_FeuilleRefaire> createState() => _FeuilleRefaireState();
}

class _FeuilleRefaireState extends State<_FeuilleRefaire> {
  late LangueCarte _langue = widget.langue;
  late bool _photo = widget.photo && widget.aUnePhoto;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      Text(t.carteMembre.refaire.consequence),
      Ecart.vXl,
      _Choix(
        langue: _langue,
        photo: _photo,
        aUnePhoto: widget.aUnePhoto,
        onLangue: (LangueCarte v) => setState(() => _langue = v),
        onPhoto: (bool v) => setState(() => _photo = v),
      ),
      Ecart.vXl,
      ActionPrincipale(
        key: ClesCarteMembre.refaireConfirmer,
        libelle: t.carteMembre.actions.refaire,
        onPress: () =>
            Navigator.of(context).pop((langue: _langue, photo: _photo)),
      ),
    ],
  );
}
