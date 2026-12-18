import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/appairage/service_appairage.dart';
import '../../core/appairage/service_avatar.dart';
import '../../core/fichiers/formats_admis.dart';
import '../../core/fichiers/phrase_refus_fichier.dart';
import '../../core/foyer/selection_eleve.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/photos/photo_personne.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/session/session_controleur.dart';
import '../../core/session/session_state.dart';
import '../../core/theme/app_metriques.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/avatar_tile.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/raccourci_tactile.dart';

/// La photo d'un profil eleve, par URL signee, avec repli sur les initiales.
///
/// Le seul point d'affichage du portrait d'un eleve dans le Foyer et sa fiche.
/// Lue par `value`, jamais par le type de l'`AsyncValue` : tant que l'URL
/// manque ou echoue, la tuile montre les initiales, ce qui est le repli prevu
/// par `AvatarTile` (ADR-012).
class PhotoEleve extends ConsumerWidget {
  /// Cree la photo.
  const PhotoEleve({
    required this.prenom,
    required this.cleAvatar,
    super.key,
    this.diametre,
    this.personneId,
  });

  /// L'identifiant de profil de la personne (PHOTOS-2a). Quand il est connu,
  /// la photo vient du fournisseur unique `photoPersonneProvider`, qui
  /// applique au serveur la regle de qui voit quoi ; [cleAvatar] ne sert plus
  /// qu'a defaut.
  final String? personneId;

  /// Le prenom, source des initiales de repli.
  final String prenom;

  /// La cle de la photo dans le stockage, `null` sans photo.
  final String? cleAvatar;

  /// Le diametre de la tuile.
  final double? diametre;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? id = personneId;
    final String? cle = cleAvatar;
    final String? url = id != null
        ? ref.watch(photoPersonneProvider(id)).value
        : cle == null
        ? null
        : ref.watch(avatarUrlProvider(cle)).value;
    return AvatarTile(prenom: prenom, urlSignee: url, diametre: diametre);
  }
}

/// Ou en est l'envoi d'une photo.
enum _Phase {
  /// Rien en cours : la photo actuelle et l'action de choix.
  repos,

  /// Une photo choisie, montree avant l'envoi.
  apercu,

  /// Le fichier monte vers le stockage (etape 1 sur 2).
  envoi,

  /// La cle est ecrite sur le profil (etape 2 sur 2).
  enregistrement,

  /// L'envoi n'a pas abouti : rien n'a change sur le profil.
  echecEnvoi,

  /// Le fichier est monte, la cle n'a pas ete ecrite : la reprise ne
  /// renvoie pas le fichier, elle ne refait que l'ecriture.
  echecEnregistrement,
}

/// Le changement de photo d'un profil eleve : selection, apercu, envoi en
/// deux etapes dites, reprise sans perte.
///
/// **Aucun etat optimiste** : la photo affichee apres coup est celle que la
/// relecture du foyer rend. **Jamais melangee a la piece d'identite** : un
/// `PhotoEnfant`, le seau `avatars`, jamais `PieceAEnvoyer` ni le seau `kyc`
/// (`service_avatar.dart`).
class EditeurPhotoEleve extends ConsumerStatefulWidget {
  /// Cree l'editeur.
  const EditeurPhotoEleve({required this.profil, super.key});

  /// Le profil dont on change la photo.
  final ProfilEleveFoyer profil;

  /// L'action « Choisir une photo » ou « Changer la photo ».
  static const Key choisirKey = Key('photoEleve.choisir');

  /// L'action « Envoyer cette photo ».
  static const Key envoyerKey = Key('photoEleve.envoyer');

  /// L'action « Reessayer » apres un echec.
  static const Key reprendreKey = Key('photoEleve.reprendre');

  /// L'apercu de la photo choisie.
  static const Key apercuKey = Key('photoEleve.apercu');

  @override
  ConsumerState<EditeurPhotoEleve> createState() => _EditeurPhotoEleveState();
}

class _EditeurPhotoEleveState extends ConsumerState<EditeurPhotoEleve> {
  _Phase _phase = _Phase.repos;
  PhotoEnfant? _photo;
  String? _cleEnvoyee;
  String? _refus;
  bool _succes = false;

  ProfilEleveFoyer get _profil => widget.profil;

  Future<void> _choisir() async {
    setState(() {
      _refus = null;
      _succes = false;
    });
    final PhotoEnfant? photo;
    try {
      photo = await ref.read(selecteurPhotoProvider).choisirPhoto();
    } on FichierRefuse catch (refus) {
      // COMPLEMENT-ET-FORMATS : format ou taille refuses au choix, avant tout
      // envoi, avec la phrase qui dit quoi faire.
      if (mounted) setState(() => _refus = phraseRefusFichier(refus));
      return;
    } on Object {
      // Permission refusee, fichier illisible, erreur de la plateforme : le
      // selecteur n'a rien rendu, et l'ecran le dit au lieu de se taire.
      if (mounted) {
        setState(() => _refus = t.ficheEleve.informations.selectionEchec);
      }
      return;
    }
    if (!mounted || photo == null) {
      return;
    }
    if (photo.octets.lengthInBytes > ServiceAvatar.tailleMaximaleOctets) {
      // Refus AVANT l'envoi : rien ne monte sur une connexion de telephone
      // pour etre refuse ensuite.
      setState(() {
        _refus = t.ficheEleve.informations.tropLourde(
          taille: '${ServiceAvatar.tailleMaximaleOctets ~/ (1024 * 1024)}',
        );
        _phase = _Phase.repos;
        _photo = null;
      });
      return;
    }
    setState(() {
      _photo = photo;
      _cleEnvoyee = null;
      _phase = _Phase.apercu;
    });
  }

  void _annuler() => setState(() {
    _photo = null;
    _cleEnvoyee = null;
    _phase = _Phase.repos;
  });

  Future<void> _envoyer() async {
    final PhotoEnfant? photo = _photo;
    if (photo == null) {
      return;
    }
    String? cle = _cleEnvoyee;
    if (cle == null) {
      setState(() => _phase = _Phase.envoi);
      try {
        cle = await ref
            .read(serviceAvatarProvider)
            .televerser(eleveId: _profil.eleveId, photo: photo);
      } on Object {
        if (mounted) {
          setState(() => _phase = _Phase.echecEnvoi);
        }
        return;
      }
      _cleEnvoyee = cle;
    }
    if (!mounted) {
      return;
    }
    setState(() => _phase = _Phase.enregistrement);
    try {
      // PHOTO-FOYER (07/11/2026) : une seule cle par personne. La photo du
      // tuteur lui-meme passe par sa porte d'adulte (`poser_ma_photo`) ; celle
      // d'un membre du foyer sans compte propre, par `poser_photo_eleve`.
      if (_profil.eleveId == ref.read(sessionProvider).profileId) {
        await ref.read(portPhotosProvider).poserMaPhoto(cle);
      } else {
        await ref
            .read(serviceAppairageProvider)
            .majReglages(eleveId: _profil.eleveId, cleAvatar: cle);
      }
    } on Object {
      if (mounted) {
        setState(() => _phase = _Phase.echecEnregistrement);
      }
      return;
    }
    // La photo remplacee ne doit plus etre servie par l'URL precedente ; le
    // foyer relu porte la nouvelle cle.
    ref
      ..invalidate(avatarUrlProvider)
      ..invalidate(photoPersonneProvider(_profil.eleveId))
      ..invalidate(elevesDuFoyerProvider);
    if (mounted) {
      setState(() {
        _photo = null;
        _cleEnvoyee = null;
        _phase = _Phase.repos;
        _succes = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    final TextStyle attenue = palette.inkMuted.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );
    final PhotoEnfant? photo = _photo;
    final bool avecApercu = photo != null && _phase != _Phase.repos;
    final bool enCours =
        _phase == _Phase.envoi || _phase == _Phase.enregistrement;
    // H24 (H19-F) : l'eleve qui pose sa propre photo (l'adulte dans son
    // parcours, ou dans sa fiche) lit « votre visage », « votre enseignant »,
    // et « ton » en Interface guidee ; le parent qui pose la photo de son
    // enfant garde la troisieme personne. Meme test que l'envoi plus bas
    // (`poserMaPhoto`).
    final bool sienne =
        _profil.eleveId ==
        ref.watch(sessionProvider.select((SessionState s) => s.profileId));
    final String legende = !sienne
        ? t.ficheEleve.informations.photoLegende(
            dePrenom: deDevant(_profil.prenom),
          )
        : AppMetriques.of(context).estEnfant
        ? t.ficheEleve.informations.photoLegendeSoiTu
        : t.ficheEleve.informations.photoLegendeSoi;

    final Widget portrait = avecApercu
        ? _Apercu(photo: photo)
        // Toucher la photo ouvre aussi le choix (PHOTO-LIEN-1) : le lien en
        // dessous reste le controle du clavier et du lecteur d'ecran.
        : RaccourciTactile(
            onPress: enCours ? null : _choisir,
            child: PhotoEleve(
              prenom: _profil.prenom,
              cleAvatar: null,
              personneId: _profil.eleveId,
              diametre: AppAvatar.grand,
            ),
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          children: <Widget>[
            portrait,
            Ecart.hLg,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    avecApercu
                        ? t.ficheEleve.informations.apercuTitre
                        : _profil.cleAvatar == null
                        ? t.ficheEleve.informations.photoAucune
                        : t.ficheEleve.informations.photoPresente,
                    style: palette.inkStrong.applyTo(
                      textes.titleMedium ?? const TextStyle(),
                    ),
                  ),
                  Ecart.vXs,
                  Text(
                    avecApercu
                        ? t.ficheEleve.informations.apercuPhrase
                        : legende,
                    style: attenue,
                  ),
                ],
              ),
            ),
          ],
        ),
        Ecart.vLg,
        if (enCours) ...<Widget>[
          Semantics(
            liveRegion: true,
            child: Text(
              _phase == _Phase.envoi
                  ? t.ficheEleve.informations.etapeEnvoi
                  : t.ficheEleve.informations.etapeEnregistrement,
              style: attenue,
            ),
          ),
          Ecart.vMd,
        ],
        if (avecApercu) ...<Widget>[
          if (!enCours && _refus != null) ...<Widget>[
            Text(
              _refus!,
              style: palette.inkAlert.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
            Ecart.vMd,
          ],
          if (_phase == _Phase.echecEnvoi ||
              _phase == _Phase.echecEnregistrement) ...<Widget>[
            Semantics(
              liveRegion: true,
              child: Text(
                _phase == _Phase.echecEnvoi
                    ? t.ficheEleve.informations.echecEnvoi
                    : t.ficheEleve.informations.echecEnregistrement,
                style: palette.inkAlert.applyTo(
                  textes.bodyMedium ?? const TextStyle(),
                ),
              ),
            ),
            Ecart.vMd,
          ],
          if (horsLigne && !enCours) ...<Widget>[
            Text(t.ficheEleve.informations.horsLigne, style: attenue),
            Ecart.vMd,
          ],
          // L'envoi est l'unique bouton plein de cet etat (K-56) : les
          // autres actions sont des liens. Hors ligne, l'envoi ne peut pas
          // aboutir : il n'est pas rendu, la phrase au-dessus dit pourquoi
          // (lib/CLAUDE.md, BOUTONS-GRISES-1).
          // DECISION-FLUIDITE (07/11/2026) : pendant l'envoi, ce meme bouton
          // porte l'attente animee partagee (ActionPrincipale.enCours) ; il
          // garde sa place, il n'est plus pressable. Jamais une barre.
          if (!horsLigne || enCours) ...<Widget>[
            ActionPrincipale(
              key: _phase == _Phase.apercu || enCours
                  ? EditeurPhotoEleve.envoyerKey
                  : EditeurPhotoEleve.reprendreKey,
              libelle: _phase == _Phase.apercu || enCours
                  ? t.ficheEleve.informations.envoyer
                  : t.ficheEleve.informations.reprendre,
              onPress: _envoyer,
              enCours: enCours,
            ),
            Ecart.vSm,
          ],
          if (!enCours && _phase != _Phase.echecEnregistrement)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: LienFleche(
                libelle: t.ficheEleve.informations.autre,
                onPress: _choisir,
              ),
            ),
          if (!enCours)
            ActionPrincipale(
              libelle: t.ficheEleve.informations.annuler,
              niveau: NiveauAction.tertiaire,
              onPress: _annuler,
            ),
        ] else ...<Widget>[
          if (_refus != null) ...<Widget>[
            Text(
              _refus!,
              style: palette.inkAlert.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
            Ecart.vMd,
          ],
          if (_succes) ...<Widget>[
            Semantics(
              liveRegion: true,
              child: Text(
                t.ficheEleve.informations.succes,
                style: palette.inkSuccess.applyTo(
                  textes.bodyMedium ?? const TextStyle(),
                ),
              ),
            ),
            Ecart.vMd,
          ],
          // Une action secondaire n'est jamais un bouton plein (K-56,
          // PHOTO-LIEN-1) : une ligne de lien, texte et fleche, au bord de
          // debut, sous la photo.
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: LienFleche(
              key: EditeurPhotoEleve.choisirKey,
              libelle: _profil.cleAvatar == null
                  ? t.ficheEleve.informations.choisir
                  : t.ficheEleve.informations.changer,
              onPress: _choisir,
            ),
          ),
        ],
      ],
    );
  }
}

/// L'apercu local de la photo choisie, avant tout envoi.
///
/// Un format que l'appareil ne sait pas decoder (HEIC sur plusieurs
/// plateformes) ne bloque pas l'envoi : une phrase le dit a la place de
/// l'image, jamais une icone d'erreur.
class _Apercu extends StatelessWidget {
  const _Apercu({required this.photo});

  final PhotoEnfant photo;

  static const double _diametre = AppAvatar.grand;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return SizedBox.square(
      key: EditeurPhotoEleve.apercuKey,
      dimension: _diametre,
      child: ClipOval(
        child: Image.memory(
          photo.octets,
          fit: BoxFit.cover,
          semanticLabel: t.ficheEleve.informations.apercuTitre,
          errorBuilder: (BuildContext contexte, Object _, StackTrace? _) =>
              ColoredBox(
                color: palette.surfaceSunken.background,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  child: Center(
                    child: Text(
                      t.ficheEleve.informations.apercuIllisible,
                      textAlign: TextAlign.center,
                      style: palette.inkMuted.applyTo(
                        Theme.of(contexte).textTheme.labelSmall ??
                            const TextStyle(),
                      ),
                    ),
                  ),
                ),
              ),
        ),
      ),
    );
  }
}
