// IMAGES-MESSAGERIE : l'apercu en grand d'une image de message (plan du
// directeur du 16/11/2026) : plein ecran sur fond sombre, zoom a deux doigts
// et double toucher qui zoome (`InteractiveViewer`), glisser vers le bas ou
// croix pour fermer, le texte du message en bas, « Enregistrer l'image ».
//
// L'adresse de l'image COMPLETE n'est demandee qu'a l'ouverture (jamais
// prechargee) ; la miniature, deja a l'ecran, remplit la place en attendant.

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../i18n/strings.g.dart';
import '../icons/app_icons.dart';
import '../reseau/service_reseau.dart' show horsLigneProvider;
import '../tc_telechargement/port_enregistrement_fichier.dart';
import '../theme/app_delais.dart';
import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';
import '../widgets/action_principale.dart';
import '../widgets/bouton_icone.dart';
import '../widgets/pressable.dart';
import 'image_bulle.dart';
import 'image_message.dart';

/// Ouvre l'apercu de [image]. [adresseComplete] est appelee UNE fois, a
/// l'ouverture ; [miniature] remplit la place en attendant.
Future<void> ouvrirApercuImage(
  BuildContext context, {
  required ImageMessage image,
  required Future<AdresseImage?> Function() adresseComplete,
  Future<AdresseImage?> Function()? secoursComplet,
  AdresseImage? miniature,
  String texte = '',
}) {
  // Les transitions viennent du theme (catalogue `AppTransitions`) : aucune
  // transition n'est definie ici.
  return Navigator.of(context, rootNavigator: true).push<void>(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (BuildContext _) => ApercuImage(
        image: image,
        adresseComplete: adresseComplete,
        secoursComplet: secoursComplet,
        miniature: miniature,
        texte: texte,
      ),
    ),
  );
}

/// L'ecran de l'apercu en grand.
class ApercuImage extends ConsumerStatefulWidget {
  /// Cree l'apercu.
  const ApercuImage({
    required this.image,
    required this.adresseComplete,
    super.key,
    this.secoursComplet,
    this.miniature,
    this.texte = '',
  });

  /// L'image (dimensions, couleur moyenne).
  final ImageMessage image;

  /// Demande l'adresse de l'image complete (a l'ouverture seulement).
  final Future<AdresseImage?> Function() adresseComplete;

  /// C3 PHOTOS DU CHAT : les octets de l'image complete lus par le serveur,
  /// quand son adresse ne se lit pas (affichage et « Enregistrer ») ; `null` :
  /// aucun secours.
  final Future<AdresseImage?> Function()? secoursComplet;

  /// La miniature deja connue.
  final AdresseImage? miniature;

  /// Le texte du message, au bas de l'ecran.
  final String texte;

  /// La cle de la croix, pour les tests.
  static const ValueKey<String> cleFermer = ValueKey<String>('apercu-fermer');

  /// La cle de « Enregistrer l'image », pour les tests.
  static const ValueKey<String> cleEnregistrer = ValueKey<String>(
    'apercu-enregistrer',
  );

  @override
  ConsumerState<ApercuImage> createState() => _ApercuImageState();
}

class _ApercuImageState extends ConsumerState<ApercuImage> {
  final TransformationController _transformation = TransformationController();
  // C3 (revue du 04/12) : la demande de l'adresse est bornee ; une adresse
  // absente ou en echec n'est plus une attente sans fin.
  late final Future<AdresseImage?> _complete = widget.adresseComplete().timeout(
    AppDelais.requeteMax,
  );
  AdresseImage? _adresse;
  String? _etat;

  /// Vrai quand la demande de l'adresse complete est revenue sans adresse
  /// (vide, erreur ou delai) : la bulle passe au secours du serveur, puis a
  /// « Reessayer ».
  bool _sansAdresse = false;

  @override
  void initState() {
    super.initState();
    _complete.then<void>(
      (AdresseImage? a) {
        if (!mounted) return;
        setState(() {
          _adresse = a;
          _sansAdresse = a == null;
        });
        if (a == null) _secoursSurMiniature();
      },
      onError: (Object _) {
        if (!mounted) return;
        setState(() => _sansAdresse = true);
        _secoursSurMiniature();
      },
    );
  }

  /// C3 (revue finale du 04/12, point 5) : l'adresse complete n'est pas
  /// venue alors que la miniature est peinte : les octets de l'image
  /// complete sont demandes au serveur ; s'ils ne viennent pas non plus, la
  /// miniature reste a l'ecran. (Sans miniature, la bulle passe elle-meme au
  /// secours.)
  void _secoursSurMiniature() {
    final Future<AdresseImage?> Function()? secours = widget.secoursComplet;
    if (widget.miniature == null || secours == null) return;
    secours().then<void>((AdresseImage? a) {
      if (mounted && a != null) setState(() => _adresse = a);
    }, onError: (Object _) {});
  }

  @override
  void dispose() {
    _transformation.dispose();
    super.dispose();
  }

  double get _echelle => _transformation.value.getMaxScaleOnAxis();

  /// Le double toucher zoome (a 2,5), ou revient a la taille d'origine.
  void _doubleToucher() {
    _transformation.value = _echelle > 1.05
        ? Matrix4.identity()
        : (Matrix4.identity()..scaleByDouble(2.5, 2.5, 1, 1));
  }

  /// Glisser vers le bas, image non agrandie : on ferme.
  void _finGeste(ScaleEndDetails d) {
    if (_echelle <= 1.05 && d.velocity.pixelsPerSecond.dy > 700) {
      Navigator.of(context).maybePop();
    }
  }

  /// C3 (revue finale du 04/12, point 7) : une phrase vraie par cause. Les
  /// octets d'abord (adresse, puis serveur) : une lecture en echec dit le
  /// serveur (plafond, stockage, delai), jamais l'appareil ; une image que le
  /// serveur n'a plus le dit ; seul un refus de l'appareil ou du navigateur
  /// garde « votre appareil ».
  Future<void> _enregistrer() async {
    setState(() => _etat = null);
    final images = t.com.messages.images;
    final Uint8List? octets;
    try {
      octets = await _octetsAEnregistrer();
    } on Object catch (e) {
      if (mounted) setState(() => _etat = _phraseLecture(e));
      return;
    }
    if (octets == null) {
      if (mounted) setState(() => _etat = images.enregistrementAbsente);
      return;
    }
    try {
      final String? destination = await ref
          .read(portEnregistrementFichierProvider)
          .enregistrerCopie(
            octets: octets,
            nomFichierPropose: 'image.jpg',
            typeMime: 'image/jpeg',
          );
      // Une annulation n'est pas une erreur : aucun message.
      if (mounted && destination != null) {
        setState(() => _etat = images.enregistree);
      }
    } on Object {
      if (mounted) setState(() => _etat = images.enregistrementEchec);
    }
  }

  /// Relecture adverse du 04/12, point 4 : la phrase d'une lecture en echec,
  /// une par cause (K-59). Hors ligne ou reseau : l'appareil ; delai depasse :
  /// le delai ; plafond ou refus du stockage : le serveur. Jamais « ce n'est
  /// pas votre appareil » quand le reseau manque.
  String _phraseLecture(Object e) {
    final images = t.com.messages.images;
    final AsyncValue<bool> reseau = ref.read(horsLigneProvider);
    if (reseau.hasValue && reseau.value == true) {
      return images.enregistrementReseau;
    }
    return switch (e) {
      EchecImage(refus: RefusImage.limiteLecture) =>
        images.enregistrementLimite,
      EchecImage(refus: RefusImage.reseau) => images.enregistrementReseau,
      EchecImage() => images.enregistrementServeur,
      TimeoutException() => images.enregistrementDelai,
      _ => images.enregistrementReseau,
    };
  }

  /// Les octets de l'image complete : par son adresse, sinon par le serveur
  /// (C3 : l'adresse ne se lit pas ici, ou n'est pas venue). `null` : le
  /// serveur n'a plus l'image ; une erreur : la lecture a echoue.
  Future<Uint8List?> _octetsAEnregistrer() async {
    Object? erreur;
    AdresseImage? a = _adresse;
    if (a == null) {
      try {
        a = await _complete;
      } on Object catch (e) {
        erreur = e;
      }
    }
    if (a?.octets case final Uint8List o) return o;
    if (a != null) {
      try {
        return await http
            .readBytes(Uri.parse(a.url))
            .timeout(AppDelais.requeteMax);
      } on Object catch (e) {
        erreur = e;
      }
    }
    final Future<AdresseImage?> Function()? secours = widget.secoursComplet;
    if (secours == null) {
      if (erreur is Exception) throw erreur;
      if (erreur != null) throw const EchecImage(RefusImage.reseau);
      return null;
    }
    return (await secours())?.octets;
  }

  @override
  Widget build(BuildContext context) {
    // Relecture adverse du 04/12, point 4 : l'etat du reseau est suivi, pour
    // dire « hors ligne » a « Enregistrer » plutot qu'une panne du serveur.
    ref.watch(horsLigneProvider);
    final AppPalette palette = AppPalette.of(context);
    final AdresseImage? source = _adresse ?? widget.miniature;
    final TextStyle corps = palette.surfaceInverse.applyTo(
      Theme.of(context).textTheme.bodyLarge ?? const TextStyle(),
    );
    return Scaffold(
      backgroundColor: palette.surfaceInverse.background,
      body: SafeArea(
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              child: Column(
                children: <Widget>[
                  Expanded(
                    child: Pressable(
                      onPress: null,
                      onDoubleTap: _doubleToucher,
                      respecterCibleTactile: false,
                      libelleSemantique: t.com.messages.images.imageJointe,
                      child: InteractiveViewer(
                        transformationController: _transformation,
                        maxScale: 6,
                        onInteractionEnd: _finGeste,
                        child: Center(
                          child: AspectRatio(
                            aspectRatio: widget.image.rapport,
                            child: LayoutBuilder(
                              builder: (BuildContext _, BoxConstraints c) =>
                                  ImageDeBulle(
                                    image: widget.image,
                                    taille: TailleImageBulle(
                                      c.maxWidth,
                                      c.maxHeight,
                                    ),
                                    adresse: source,
                                    adresseIntrouvable:
                                        source == null && _sansAdresse,
                                    secoursComplet: widget.secoursComplet,
                                    // C3 (revue 9) : si l'image complete ne se
                                    // lit pas et que le serveur ne la rend pas,
                                    // la miniature deja lue reste a l'ecran.
                                    repli:
                                        _adresse != null &&
                                            widget.miniature != null
                                        ? () async => widget.miniature
                                        : null,
                                  ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        if (widget.texte.isNotEmpty) ...<Widget>[
                          Text(widget.texte, style: corps),
                          const SizedBox(height: AppSpacing.md),
                        ],
                        Row(
                          children: <Widget>[
                            Flexible(
                              child: ActionPrincipale(
                                key: ApercuImage.cleEnregistrer,
                                libelle: t.com.messages.images.enregistrer,
                                onPress: _enregistrer,
                                niveau: NiveauAction.secondaire,
                                pleineLargeur: false,
                                compacte: true,
                                prefixe: Icon(AppIcons.telecharger.repos),
                              ),
                            ),
                            if (_etat != null) ...<Widget>[
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Semantics(
                                  liveRegion: true,
                                  child: Text(_etat!, style: corps),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            PositionedDirectional(
              top: AppSpacing.sm,
              end: AppSpacing.sm,
              child: BoutonIcone(
                key: ApercuImage.cleFermer,
                icone: AppIcons.fermer,
                libelle: t.com.messages.images.fermer,
                onPress: () => Navigator.of(context).maybePop(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
