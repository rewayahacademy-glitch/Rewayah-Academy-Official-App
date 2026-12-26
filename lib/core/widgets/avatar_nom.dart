import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../accessibilite/texte_sans_coupure.dart';
import '../capacites/port_accents_profils.dart';
import '../icons/app_icons.dart';
import '../photos/photo_personne.dart';
import '../theme/accent_profil.dart';
import '../theme/app_color_pair.dart';
import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';
import 'avatar_tile.dart';

export 'avatar_tile.dart' show AppAvatar;

/// Comment l'avatar et son nom se posent l'un par rapport a l'autre.
enum DispositionAvatar {
  /// Avatar centre dans son bloc, nom centre dessous, sur le meme axe.
  vertical,

  /// Avatar au bord de debut, nom (et au plus une ligne de role) centre
  /// verticalement sur le cercle.
  enLigne,
}

/// Un avatar et son nom : **le seul couple avatar + nom de l'application**
/// (AVATAR-1, revue du directeur des 01 et 02/10/2026).
///
/// Les regles du directeur, fixees ici une fois pour toutes :
///
/// - l'avatar est un **petit cercle**, de la taille d'un jeton ([AppAvatar]) ;
/// - en disposition [DispositionAvatar.vertical], l'avatar est centre
///   horizontalement dans son bloc, le nom centre dessous : **ils partagent le
///   meme axe central** (le nom est un `Text` centre dans une colonne centree,
///   jamais aligne au debut) ;
/// - en disposition [DispositionAvatar.enLigne], le texte (nom, et au plus une
///   ligne de [role]) est **centre verticalement sur le cercle** ;
/// - le texte se reduit au strict necessaire : un nom, une ligne de role. Le
///   reste appartient a la carte qui porte l'avatar, pas a l'avatar ;
/// - **jamais de carre ni de fond carre derriere l'avatar** : le cercle reste
///   seul. Le bandeau de couleur du foyer (FOY-COUL-1) se pose sur le
///   conteneur (la carte), jamais sur l'avatar : ce composant n'a donc aucun
///   fond propre et reste compatible.
///
/// L'avatar est decoratif pour un lecteur d'ecran (ses initiales redisent le
/// nom) : il est exclu de la semantique, le nom et le role se lisent.
///
/// Le nom et la ligne de role ne sont jamais coupes au milieu d'un mot, meme
/// a 200 % sur 320 px ([TexteSansCoupure]) : FI-2-CORR-R l'avait pose sur la
/// carte d'un membre du Foyer, la revue FI-VAGUE-R (R8-03) l'a mesure sur
/// chaque ecran Finance (« Classe An- / Nour », « sep / tembre »).
///
/// [avatar] remplace le cercle d'initiales quand l'ecran sait poser un portrait
/// (`PhotoEleve`, `PhotoEnseignant`) ; il doit rester un cercle de [diametre].
class AvatarNom extends StatelessWidget {
  /// Cree un couple avatar + nom. Preferer [AvatarNom.vertical] ou
  /// [AvatarNom.enLigne], qui disent la disposition.
  const AvatarNom({
    required this.prenom,
    required this.disposition,
    super.key,
    this.nom,
    this.role,
    this.urlSignee,
    this.personneId,
    this.diametre = AppAvatar.moyen,
    this.avatar,
    this.enveloppeAvatar,
    this.styleNom,
    this.styleRole,
    this.fin,
    this.finSousLeNom = false,
    this.ecart,
    this.afficherNom = true,
    this.ajuste = false,
    this.roleWidget,
    this.lignePassagere,
    this.cercleEnHaut = false,
    this.texteEtire = false,
    this.couleurDuProfil,
  });

  /// Avatar centre, nom centre dessous.
  const AvatarNom.vertical({
    required String prenom,
    Key? key,
    String? nom,
    String? role,
    String? urlSignee,
    String? personneId,
    double diametre = AppAvatar.moyen,
    Widget? avatar,
    Widget Function(Widget avatar)? enveloppeAvatar,
    TextStyle? styleNom,
    TextStyle? styleRole,
    bool afficherNom = true,
    String? couleurDuProfil,
  }) : this(
         prenom: prenom,
         disposition: DispositionAvatar.vertical,
         afficherNom: afficherNom,
         couleurDuProfil: couleurDuProfil,
         key: key,
         nom: nom,
         role: role,
         urlSignee: urlSignee,
         personneId: personneId,
         diametre: diametre,
         avatar: avatar,
         enveloppeAvatar: enveloppeAvatar,
         styleNom: styleNom,
         styleRole: styleRole,
       );

  /// Avatar au bord de debut, nom centre verticalement sur le cercle.
  const AvatarNom.enLigne({
    required String prenom,
    Key? key,
    String? nom,
    String? role,
    String? urlSignee,
    String? personneId,
    double diametre = AppAvatar.moyen,
    Widget? avatar,
    Widget Function(Widget avatar)? enveloppeAvatar,
    TextStyle? styleNom,
    TextStyle? styleRole,
    Widget? fin,
    bool finSousLeNom = false,
    double? ecart,
    bool ajuste = false,
    Widget? roleWidget,
    Widget? lignePassagere,
    bool cercleEnHaut = false,
    bool texteEtire = false,
  }) : this(
         prenom: prenom,
         disposition: DispositionAvatar.enLigne,
         key: key,
         nom: nom,
         role: role,
         urlSignee: urlSignee,
         personneId: personneId,
         diametre: diametre,
         avatar: avatar,
         enveloppeAvatar: enveloppeAvatar,
         styleNom: styleNom,
         styleRole: styleRole,
         fin: fin,
         finSousLeNom: finSousLeNom,
         ecart: ecart,
         ajuste: ajuste,
         roleWidget: roleWidget,
         lignePassagere: lignePassagere,
         cercleEnHaut: cercleEnHaut,
         texteEtire: texteEtire,
       );

  /// Le prenom, source des initiales de repli.
  final String prenom;

  /// La disposition.
  final DispositionAvatar disposition;

  /// Le nom affiche, quand il differe du [prenom] (« Sayyid Youssef »).
  /// `null` : le [prenom] est affiche.
  final String? nom;

  /// Au plus une ligne de role, sous le nom. `null` : aucune.
  final String? role;

  /// A la place de [role] : l'unique ligne de role quand elle porte un signe
  /// (point de statut) en plus du texte. Compte comme la ligne de role.
  final Widget? roleWidget;

  /// En ligne seulement : ce qui se lit un moment (« Vous etes hors ligne ») a la
  /// place de la ligne de role, ou sous le nom quand il n'y en a pas. La rangee
  /// garde la taille qu'elle a sans elle ([SansGrandir]).
  final Widget? lignePassagere;

  // DRAPEAUX (decision du directeur du 03/12/2026, 21 h 40) : plus de ligne
  // de pays sous le nom. L'ancienne ligne ENS-PAYS-1 (pays declare et son
  // drapeau, sous le nom, pour tous les roles) est retiree : aucun drapeau
  // sur un avatar ni dans une liste ; le pays du fuseau et son drapeau vivent
  // seulement dans le detail d'un profil, jamais ici.

  /// URL signee de la photo, quand l'ecran en a une.
  final String? urlSignee;

  /// Fourni, l'image vient de la source unique ([photoPersonneProvider]) et
  /// [urlSignee] est ignoree : la photo posee apparait partout sans recharger.
  final String? personneId;

  /// Le diametre du cercle, pris dans [AppAvatar].
  final double diametre;

  /// Un avatar deja construit (portrait), a la place des initiales.
  final Widget? avatar;

  /// Habille le cercle sans le deformer : anneau de selection, pastille de
  /// statut. Recoit le cercle, rend un widget de meme encombrement central.
  final Widget Function(Widget avatar)? enveloppeAvatar;

  /// Style du nom ; par defaut `labelLarge` en encre forte.
  final TextStyle? styleNom;

  /// Style du role ; par defaut `bodySmall` en encre attenuee.
  final TextStyle? styleRole;

  /// En ligne seulement : ce qui ferme la rangee (chevron, valeur).
  final Widget? fin;

  /// En ligne seulement : vrai pour que [fin] passe sous le nom quand les deux
  /// ne tiennent pas cote a cote, au lieu de serrer le nom jusqu'a l'ecrire
  /// lettre par lettre (« Souleymane » a cote de « Pas encore commencee »,
  /// TABLETTE-2). Faux par defaut : [fin] reste sur la rangee.
  final bool finSousLeNom;

  /// Faux quand le nom est deja ecrit juste a cote par le conteneur (cadre de
  /// salle : le nom est sur le bandeau du cadre) : seuls restent le cercle et,
  /// au plus, la ligne de [role].
  final bool afficherNom;

  /// En ligne seulement : vrai pour une rangee qui prend la largeur de son
  /// contenu (en-tete, menu) au lieu de remplir celle de son parent.
  final bool ajuste;

  /// En ligne seulement : vrai pour poser le cercle **en haut** de la rangee
  /// au lieu de le centrer sur le texte. Pour une carte qui porte le bandeau
  /// de couleur d'un profil (K-62) : le bandeau part du bord haut de la
  /// carte et doit retrouver le cercle a la meme place quelle que soit la
  /// hauteur du texte (texte agrandi, legende sur plusieurs lignes).
  final bool cercleEnHaut;

  /// En ligne seulement : vrai pour que le texte prenne toute la place
  /// restante, et que [fin] aille donc au bout de la rangee quelle que soit la
  /// longueur du prenom. Faux par defaut : [fin] suit le texte.
  final bool texteEtire;

  /// En ligne seulement : l'espace entre le cercle et le texte.
  final double? ecart;

  /// L'id du profil eleve dont la couleur (`student_profiles.accent_key`,
  /// choisie par le tuteur) habille le cercle : fond des initiales et anneau
  /// complet de la couleur, jamais un bandeau sur un seul cote. La couleur est
  /// LUE ici ([accentsProfilsProvider]) ; sans choix, lecture en cours ou
  /// refusee, le cercle reste neutre, jamais une couleur au hasard. `null` :
  /// neutre.
  final String? couleurDuProfil;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle styleDuNom =
        styleNom ??
        palette.inkStrong.applyTo(textes.labelLarge ?? const TextStyle());
    final TextStyle styleDuRole =
        styleRole ??
        palette.inkMuted.applyTo(textes.bodySmall ?? const TextStyle());
    final String affiche = nom ?? prenom;
    final String? ligneRole = (role == null || role!.isEmpty) ? null : role;

    final Widget cercle = ExcludeSemantics(
      child: SizedBox.square(
        dimension: diametre,
        child:
            avatar ??
            _AvatarDePersonne(
              prenom: prenom,
              personneId: personneId,
              urlSignee: urlSignee,
              diametre: diametre,
              couleurDuProfil: couleurDuProfil,
            ),
      ),
    );
    final Widget cercleHabille = enveloppeAvatar == null
        ? cercle
        : enveloppeAvatar!(cercle);

    // En ligne : le nom et sa ligne de role.
    final Widget nomSeul = TexteSansCoupure(affiche, style: styleDuNom);
    final Widget? sousLeNom =
        roleWidget ??
        (ligneRole == null
            ? null
            : TexteSansCoupure(ligneRole, style: styleDuRole));
    Widget colonne(Widget? dessous) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[nomSeul, ?dessous],
    );
    final Widget texte = switch ((lignePassagere, sousLeNom)) {
      (null, final Widget? dessous) => colonne(dessous),
      (final Widget passage, null) => SansGrandir(
        repos: nomSeul,
        signal: colonne(passage),
        hauteurMin: diametre,
        alignement: AlignmentDirectional.centerStart,
      ),
      (final Widget passage, final Widget dessous) => colonne(
        SansGrandir(repos: dessous, signal: passage),
      ),
    };

    return switch (disposition) {
      DispositionAvatar.vertical => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          cercleHabille,
          if (afficherNom || ligneRole != null) Ecart.vXs,
          // Nom et role passent a la ligne entre leurs mots, jamais dans un mot
          // (« Administrat / eur » a 200 %).
          if (afficherNom)
            TexteSansCoupure(
              affiche,
              textAlign: TextAlign.center,
              style: styleDuNom,
            ),
          if (ligneRole != null)
            TexteSansCoupure(
              ligneRole,
              textAlign: TextAlign.center,
              style: styleDuRole,
            ),
        ],
      ),
      DispositionAvatar.enLigne => Row(
        mainAxisSize: ajuste ? MainAxisSize.min : MainAxisSize.max,
        crossAxisAlignment: cercleEnHaut
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.center,
        children: <Widget>[
          cercleHabille,
          SizedBox(width: ecart ?? AppSpacing.md),
          Flexible(
            fit: texteEtire ? FlexFit.tight : FlexFit.loose,
            child: fin != null && finSousLeNom
                ? Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[texte, fin!],
                  )
                : texte,
          ),
          if (fin != null && !finSousLeNom) ...<Widget>[Ecart.hSm, fin!],
        ],
      ),
    };
  }
}

/// Montre [signal] a la place de [repos] sans que rien autour ne bouge : [repos]
/// garde sa place, sans se voir ni se lire, et [signal] s'y pose, reduit d'un
/// bloc s'il est plus grand qu'elle.
class SansGrandir extends StatelessWidget {
  /// Cree l'echange.
  const SansGrandir({
    required this.repos,
    required this.signal,
    this.hauteurMin = 0,
    this.alignement = AlignmentDirectional.topStart,
    super.key,
  });

  /// Ce qui se lit d'ordinaire a cet endroit : il en donne la taille.
  final Widget repos;

  /// Ce qui se lit a sa place.
  final Widget signal;

  /// La hauteur que la rangee a de toute facon (un avatar, un bouton) : [signal]
  /// peut la prendre.
  final double hauteurMin;

  /// Ou [signal] se pose dans la place.
  final AlignmentGeometry alignement;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext _, BoxConstraints place) => Stack(
      children: <Widget>[
        ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: place.hasBoundedWidth ? place.maxWidth : 0,
            minHeight: hauteurMin,
          ),
          child: Visibility(
            visible: false,
            maintainState: true,
            maintainAnimation: true,
            maintainSize: true,
            child: repos,
          ),
        ),
        Positioned.fill(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: alignement,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: place.maxWidth),
              child: signal,
            ),
          ),
        ),
      ],
    ),
  );
}

/// **La tuile video sans image** : le seul rendu d'un cadre video dont la
/// camera ne publie pas (salle de seance, salle du controleur, classe live,
/// vignette de l'enseignant).
///
/// - le petit cercle ([AppAvatar.moyen]) et le nom **centre juste dessous**,
/// ensemble au centre de la tuile, sur le meme axe vertical ;
/// - le cadre ne pose plus d'etiquette de nom en bas a gauche dans ce cas ;
/// - le micro coupe ([libelleMicroCoupe]) se pose a cote du nom ; un
/// emplacement vide de meme largeur lui fait face, pour que le nom reste centre
/// sur le cercle ;
/// - « Sans image » ne s'ecrit pas : le cercle le dit deja. Le lecteur d'ecran
/// le garde dans la semantique ([libelleSansImage]) ;
/// - rien ne deborde : le nom passe a la ligne entre deux mots, jamais au
/// milieu d'un mot ([TexteSansCoupure]) ni avec des points de suspension, et le
/// bloc se reduit ([FittedBox]) quand la tuile est trop courte, a 200 % de
/// texte comme a six visages ;
/// - [coin] (barres de reseau) reste dans le coin bas de fin de la tuile.
class TuileSansImage extends StatelessWidget {
  /// Cree la tuile.
  const TuileSansImage({
    required this.prenom,
    required this.nom,
    super.key,
    this.libelleSansImage,
    this.libelleMicroCoupe,
    this.styleNom,
    this.couleurIcone,
    this.coin,
    this.urlSignee,
    this.personneId,
    this.couleurPersonne = false,
    this.diametre = AppAvatar.moyen,
    this.avatar,
  });

  /// RA-STAFF : un avatar deja compose a la place de celui de la personne
  /// (l'icone de l'academie, `MarqueStaff.avatar`), ou `null`.
  final Widget? avatar;

  /// Le diametre du cercle, pris dans [AppAvatar] : [AppAvatar.moyen] par
  /// defaut ; un grand cadre de visage pose [AppAvatar.grand] (VISAGES).
  final double diametre;

  /// L'id de la personne : l'image vient alors de la source unique, [urlSignee]
  /// est ignoree.
  final String? personneId;

  /// VISAGES : vrai pour que le cercle sans photo prenne la couleur de la
  /// personne (son accent quand l'ecran le connait deja, sinon une teinte
  /// stable tiree de son identifiant, [AppPalette.teintePersonne]) au lieu de
  /// la teinte neutre. Le cadre de visage de la salle le demande ; les autres
  /// ecrans gardent le neutre.
  final bool couleurPersonne;

  /// La photo du profil (URL signee) ; `null` : les initiales dans le cercle.
  final String? urlSignee;

  /// Le prenom, source des initiales du cercle.
  final String prenom;

  /// Le nom affiche sous le cercle (« Sayyid Ibrahim », « Vous »).
  final String nom;

  /// Ce que le lecteur d'ecran ajoute au nom (« Sans image »).
  final String? libelleSansImage;

  /// Le libelle du micro coupe ; `null` quand le micro est ouvert.
  final String? libelleMicroCoupe;

  /// Le style du nom, dans l'encre du registre de la tuile.
  final TextStyle? styleNom;

  /// La couleur de l'icone de micro coupe.
  final Color? couleurIcone;

  /// Un indicateur pose dans le coin bas de fin (signal reseau).
  final Widget? coin;

  /// La taille de l'icone de micro, et de l'emplacement qui lui fait face.
  static const double _icone = AppSpacing.lg;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle style = styleNom ?? textes.labelMedium ?? const TextStyle();
    final bool microCoupe = libelleMicroCoupe != null;
    // VISAGES : sans nom ni micro coupe (petite miniature), aucune rangee vide
    // ne reste sous le cercle pour le pousser vers le haut : le cercle est
    // seul, au centre exact de la tuile.
    final bool avecNom = nom.trim().isNotEmpty;
    final bool avecRangee = avecNom || microCoupe;

    final Widget bloc = LayoutBuilder(
      builder: (BuildContext _, BoxConstraints contraintes) => Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: contraintes.hasBoundedWidth
                    ? (contraintes.maxWidth - 2 * AppSpacing.sm).clamp(
                        0,
                        double.infinity,
                      )
                    : double.infinity,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  ExcludeSemantics(
                    child:
                        avatar ??
                        _AvatarDePersonne(
                          key: const ValueKey<String>(
                            'tuile-sans-image-cercle',
                          ),
                          prenom: prenom,
                          personneId: personneId,
                          urlSignee: urlSignee,
                          diametre: diametre,
                          couleurPersonne: couleurPersonne,
                        ),
                  ),
                  if (avecRangee) ...<Widget>[
                    Ecart.vXs,
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        if (microCoupe)
                          Icon(
                            AppIcons.microCoupe.repos,
                            key: const ValueKey<String>(
                              'tuile-sans-image-micro',
                            ),
                            size: _icone,
                            color: couleurIcone ?? style.color,
                          ),
                        if (microCoupe && avecNom) Ecart.hXs,
                        if (avecNom)
                          Flexible(
                            child: TexteSansCoupure(
                              nom,
                              key: const ValueKey<String>(
                                'tuile-sans-image-nom',
                              ),
                              textAlign: TextAlign.center,
                              style: style,
                            ),
                          ),
                        // L'emplacement qui fait face au micro : le nom reste
                        // centre sur le cercle.
                        if (microCoupe && avecNom) ...<Widget>[
                          Ecart.hXs,
                          const SizedBox(width: _icone),
                        ],
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );

    return Semantics(
      container: true,
      // Sans nom (un camarade dont l'appelant ne lit pas le prenom,
      // PHOTOS-2b), la phrase ne commence pas par une virgule.
      label: <String>[
        if (nom.trim().isNotEmpty) nom,
        if (libelleMicroCoupe case final String micro) micro,
        if (libelleSansImage case final String sans) sans,
      ].join(', '),
      child: ExcludeSemantics(
        child: Stack(
          children: <Widget>[
            Positioned.fill(child: bloc),
            if (coin case final Widget indicateur)
              PositionedDirectional(
                end: AppSpacing.sm,
                bottom: AppSpacing.sm,
                child: indicateur,
              ),
          ],
        ),
      ),
    );
  }
}

/// Ce qui occupe un cadre video sans image (vignette d'observation) : un petit
/// cercle, centre dans la zone libre du cadre, avec au plus une ligne de
/// legende dessous.
///
/// Le cadre pose son propre nom en bas ([reserveBas] laisse la place a cette
/// bande) : l'avatar ne le redit pas. [FittedBox] reduit le bloc plutot que de
/// le laisser deborder, dans une vignette courte comme a 200 % de texte.
class AvatarSansImage extends StatelessWidget {
  /// Cree le bloc.
  const AvatarSansImage({
    required this.prenom,
    super.key,
    this.legende,
    this.styleLegende,
    this.reserveBas = AppSpacing.xxxl,
    this.personneId,
  });

  /// L'id de la personne : sa photo dans le cercle, sinon les initiales.
  final String? personneId;

  /// Le prenom, source des initiales.
  final String prenom;

  /// La ligne de legende (« Sans image »), ou `null` quand le cadre est trop
  /// court pour la porter.
  final String? legende;

  /// Le style de la legende, dans l'encre du registre du cadre.
  final TextStyle? styleLegende;

  /// La hauteur laissee libre en bas, pour la bande du nom du cadre.
  final double reserveBas;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsetsDirectional.only(
        start: AppSpacing.sm,
        end: AppSpacing.sm,
        top: AppSpacing.sm,
        bottom: reserveBas,
      ),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: AvatarNom.vertical(
            prenom: prenom,
            personneId: personneId,
            afficherNom: false,
            role: legende,
            styleRole: styleLegende,
          ),
        ),
      ),
    );
  }
}

/// Le cercle d'une personne : avec [personneId], sa photo lue a la source
/// unique ([photoPersonneProvider]) ; sans lui, [urlSignee] comme avant.
/// Hors de toute ProviderScope (galerie, test de composant), les initiales.
class _AvatarDePersonne extends StatelessWidget {
  const _AvatarDePersonne({
    required this.prenom,
    required this.personneId,
    required this.urlSignee,
    required this.diametre,
    super.key,
    this.couleurPersonne = false,
    this.couleurDuProfil,
  });

  final String prenom;
  final String? personneId;
  final String? urlSignee;
  final double diametre;

  /// Voir [AvatarNom.couleurDuProfil].
  final String? couleurDuProfil;

  /// L'epaisseur de l'anneau de la couleur du profil.
  static const double epaisseurAnneau = 2;

  /// Voir [TuileSansImage.couleurPersonne].
  final bool couleurPersonne;

  /// La teinte stable de la personne, hors de toute lecture : par son id,
  /// sinon par son prenom.
  AppColorPair? _teinteStable(BuildContext context) {
    if (!couleurPersonne) return null;
    final String cle = (personneId ?? '').isNotEmpty ? personneId! : prenom;
    if (cle.trim().isEmpty) return null;
    return AppPalette.of(context).teintePersonne(cle);
  }

  @override
  Widget build(BuildContext context) {
    final String? profil = couleurDuProfil;
    final bool sansPortee =
        context.findAncestorWidgetOfExactType<UncontrolledProviderScope>() ==
        null;
    if (profil == null || profil.isEmpty || sansPortee) {
      return _cercle(context, null);
    }
    return Consumer(
      builder: (BuildContext context, WidgetRef ref, Widget? _) {
        final AccentProfil? accent = accentLu(
          ref.watch(accentsProfilsProvider),
          profil,
        );
        final Widget cercle = _cercle(context, accent);
        if (accent == null) return cercle;
        // L'anneau complet de la couleur, au premier plan : il se voit aussi
        // sur une photo.
        return DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.fromBorderSide(
              BorderSide(
                color: AppPalette.of(context).accentProfil(accent).background,
                width: epaisseurAnneau,
              ),
            ),
          ),
          child: cercle,
        );
      },
    );
  }

  /// Le cercle, avec la couleur [profil] du profil quand elle est connue.
  Widget _cercle(BuildContext context, AccentProfil? profil) {
    final AppColorPair? couleur = profil == null
        ? null
        : AppPalette.of(context).accentProfil(profil);
    final String? id = personneId;
    if (id == null || id.isEmpty) {
      return AvatarTile(
        prenom: prenom,
        urlSignee: urlSignee,
        diametre: diametre,
        teinte: couleur ?? _teinteStable(context),
      );
    }
    if (context.findAncestorWidgetOfExactType<UncontrolledProviderScope>() ==
        null) {
      return AvatarTile(
        prenom: prenom,
        diametre: diametre,
        teinte: couleur ?? _teinteStable(context),
      );
    }
    return Consumer(
      builder: (BuildContext context, WidgetRef ref, Widget? _) {
        // VISAGES : l'accent choisi par le tuteur passe avant la teinte
        // stable, mais seulement s'il est DEJA lu (un ecran du foyer l'a
        // demande) : la salle ne lance aucune lecture nouvelle, et le serveur
        // ne le rend de toute facon ni a l'enseignant ni aux camarades.
        final AccentProfil? accent =
            couleurPersonne && ref.exists(accentsProfilsProvider)
            ? accentLu(ref.watch(accentsProfilsProvider), id)
            : null;
        return AvatarTile(
          prenom: prenom,
          urlSignee: ref.watch(photoPersonneProvider(id)).value,
          diametre: diametre,
          teinte:
              couleur ??
              (accent == null
                  ? _teinteStable(context)
                  : AppPalette.of(context).accentProfil(accent)),
        );
      },
    );
  }
}
