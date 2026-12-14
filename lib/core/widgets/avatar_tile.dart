import 'package:flutter/material.dart';

import '../icons/app_icons.dart';
import '../theme/app_color_pair.dart';
import '../theme/app_mouvement.dart';
import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// Les diametres d'avatar, pris dans l'echelle des jetons (AVATAR-1).
///
/// **Un avatar est un petit cercle.** Trois tailles suffisent : [petit] pour
/// une pile ou une ligne dense, [moyen] pour une ligne de liste ou une tuile,
/// [grand] pour l'en-tete d'une fiche. Au-dela, ce n'est plus un avatar mais un
/// portrait, et il se pose dans un cadre qui le dit (editeur de photo).
abstract final class AppAvatar {
  /// 32 : pile d'avatars, ligne dense.
  static const double petit = AppSpacing.xxxl;

  /// 48 : ligne de liste, tuile, selecteur sur telephone. Taille par defaut.
  static const double moyen = AppTouchTarget.standard;

  /// 64 : en-tete de fiche, selecteur sur grand ecran.
  static const double grand = AppSpacing.respiration;
}

/// Photo de profil d'un eleve, avec repli sur les initiales.
///
/// Trois regles issues de l'ADR-012 :
///
/// 1. L'image se charge par **URL signee de courte duree**, generee a la
///    demande cote serveur. Jamais une URL publique stable, jamais une adresse
///    stockee en dur.
/// 2. Le repli en cas d'echec de chargement est **visuellement identique** au
///    repli sans photo : jamais une icone d'erreur brute. Un enfant qui voit un
///    triangle rouge a la place de son visage comprend qu'il a casse quelque
///    chose.
/// 3. La photo n'est jamais exposee a l'enseignant ni aux autres eleves. Les
///    vues `teacher_roster_v` et `session_peers_v` ne la portent pas, ce
///    composant n'est donc pas rendu dans ces contextes.
///
/// **Le lot C change son repli.** Il etait peint en `surfacePrimary`, c'est-a
/// dire en aplat violet sature : sur `TUT-01`, quatre enfants sans photo
/// faisaient quatre aplats pleins, la ou la regle n'en autorise qu'un par
/// ecran. Il prend desormais la teinte du domaine foyer, `washFamily`, et un
/// contour `borderStrong` qui le detache de la carte
/// (`docs/archive/2026-09-pre-remise-a-plat/design/07-catalogue-composants.md` section 1).
class AvatarTile extends StatelessWidget {
  /// Cree une tuile d'avatar.
  const AvatarTile({
    required this.prenom,
    super.key,
    this.urlSignee,
    this.diametre,
    this.teinte,
    this.imageDeTest,
  });

  /// FLUIDITE-4 : une image fournie par un test (decodage differe), a la
  /// place de l'URL signee. Jamais utilisee par l'application.
  @visibleForTesting
  final ImageProvider? imageDeTest;

  /// VISAGES (directeur, 12/11/2026) : la couleur de la personne pour le
  /// repli sans photo (le cadre de visage de la salle), ou `null` : la
  /// teinte neutre du foyer ([AppPalette.washFamily]), comme avant.
  final AppColorPair? teinte;

  /// Le prenom, source des initiales de repli.
  final String prenom;

  /// URL signee de courte duree. `null` tant qu'aucune photo n'est ajoutee.
  final String? urlSignee;

  /// Diametre de la tuile, pris dans [AppAvatar]. Par defaut [AppAvatar.moyen] :
  /// un avatar est un petit cercle, jamais deux fois la cible tactile du mode
  /// (une tuile de 144 debordait de son cadre dans la salle).
  final double? diametre;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final double taille = diametre ?? AppAvatar.moyen;
    final AppColorPair paire = teinte ?? palette.washFamily;

    final Widget repli = _Initiales(
      prenom: prenom,
      paire: paire,
      taille: taille,
    );

    // NOS-ENSEIGNANTS-FLUIDE (12/12/2026) : la photo est decodee a la taille
    // affichee x densite (avec une marge de 1,5 pour une photo non carree),
    // jamais en pleine taille : 60 photos de 2 a 4 Mpx decodees pour des
    // cercles de 48 px rendaient le defilement de la page lourd.
    final double densite = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1;
    final int cote = (taille * densite * 1.5).ceil();
    final ImageProvider? image =
        imageDeTest ??
        (urlSignee == null || urlSignee!.isEmpty
            ? null
            : ResizeImage(
                NetworkImage(urlSignee!),
                width: cote,
                height: cote,
                policy: ResizeImagePolicy.fit,
              ));
    // FLUIDITE-4 (revue adverse de #829) : l'etat de la photo vit avec
    // l'OBJET photographie, jamais avec la place dans la liste. Une autre
    // personne (autre objet) repart de zero : ses initiales, puis sa photo ;
    // jamais le visage de la precedente sous un nouveau nom. Une nouvelle
    // signature du MEME objet garde l'etat, et la photo reste a l'ecran.
    final Widget contenu = image == null
        ? repli
        : _Photo(
            key: ValueKey<Object>(memeObjetPhoto(image)),
            image: image,
            repli: repli,
            taille: taille,
          );

    return SizedBox(
      width: taille,
      height: taille,
      child: DecoratedBox(
        // Le contour se pose en PREMIER PLAN : derriere l'image, il serait
        // recouvert par elle et l'avatar photographie n'aurait plus de bord.
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.fromBorderSide(palette.borderStrong.asBorderSide()),
        ),
        child: ClipOval(
          child: ColoredBox(color: paire.background, child: contenu),
        ),
      ),
    );
  }
}

/// FLUIDITE-4 : l'identite stable d'une photo, pour savoir si une nouvelle
/// adresse montre le MEME objet (une nouvelle signature) ou un autre.
///
/// Une URL signee change a chaque signature (sa requete : jeton, expiration),
/// jamais son chemin, qui est la cle de l'objet R2. On compare donc l'adresse
/// sans sa requete ni son fragment. Toute autre image se compare par
/// egalite.
@visibleForTesting
Object memeObjetPhoto(ImageProvider image) {
  if (image is ResizeImage) {
    return (memeObjetPhoto(image.imageProvider), image.width, image.height);
  }
  if (image is NetworkImage) {
    final Uri? adresse = Uri.tryParse(image.url);
    if (adresse != null) {
      return adresse.replace(query: '', fragment: '').toString();
    }
  }
  return image;
}

/// FLUIDITE-4 : la photo, posee AU-DESSUS des initiales, le temps du fondu.
///
/// Directeur, 03/12/2026 (video de son telephone, carte « A regarder ») :
/// l'avatar passait par trois etats, la lettre, puis un cercle vide, puis la
/// photo. Le cercle vide venait du `loadingBuilder` : il rendait l'image des
/// que le telechargement finissait, AVANT son premier decodage, donc une image
/// encore vide. Desormais les initiales restent dessous tant qu'aucune image
/// n'est peinte (`frame == null`), et la photo arrive par un fondu
/// ([AppMouvement.apparition]) ; le fondu fini, la photo reste SEULE (une
/// photo transparente ne laisse pas voir les lettres, et le lecteur d'ecran
/// ne lit pas les initiales). Deja en memoire (`wasSynchronouslyLoaded`),
/// elle s'affiche seule, sans fondu ; en mouvement reduit, sans fondu non
/// plus.
///
/// `gaplessPlayback` : l'etat est cle sur l'objet photographie
/// ([memeObjetPhoto]) ; il ne sert donc qu'a une nouvelle signature de la
/// MEME photo, qui reste a l'ecran jusqu'a la suivante. Une autre personne a
/// un autre etat et une autre image : jamais l'ancien visage.
class _Photo extends StatefulWidget {
  const _Photo({
    required this.image,
    required this.repli,
    required this.taille,
    super.key,
  });

  final ImageProvider image;
  final Widget repli;
  final double taille;

  @override
  State<_Photo> createState() => _PhotoEtat();
}

class _PhotoEtat extends State<_Photo> {
  /// Vrai des qu'une image a ete peinte.
  bool _vue = false;

  /// Vrai quand les initiales ont ete montrees en attendant l'image : son
  /// arrivee passe alors par un fondu.
  bool _attente = false;

  /// Vrai quand le fondu est fini : la photo reste seule.
  bool _posee = false;

  void _surFinDuFondu() {
    if (mounted && _vue && !_posee) setState(() => _posee = true);
  }

  @override
  Widget build(BuildContext context) => Image(
    image: widget.image,
    width: widget.taille,
    height: widget.taille,
    fit: BoxFit.cover,
    gaplessPlayback: true,
    // Meme repli que l'absence de photo : identique, jamais une erreur.
    errorBuilder: (BuildContext _, Object _, StackTrace? _) => widget.repli,
    frameBuilder:
        (BuildContext contexte, Widget enfant, int? image, bool synchrone) {
          if (image != null) _vue = true;
          // En memoire, deja peinte sans attente, ou fondu fini : la photo
          // seule.
          // Mouvement reduit : aucun fondu, la photo remplace les initiales.
          if (synchrone ||
              _posee ||
              (_vue && (!_attente || AppMouvement.mouvementReduit(contexte)))) {
            return enfant;
          }
          if (!_vue) _attente = true;
          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              // Pendant le fondu, les initiales ne sont qu'un fond : le
              // lecteur d'ecran ne les lit pas.
              ExcludeSemantics(excluding: _vue, child: widget.repli),
              AnimatedOpacity(
                opacity: _vue ? 1 : 0,
                duration: AppMouvement.duree(contexte, AppMouvement.apparition),
                curve: AppMouvement.entree,
                onEnd: _surFinDuFondu,
                child: enfant,
              ),
            ],
          );
        },
  );
}

class _Initiales extends StatelessWidget {
  const _Initiales({
    required this.prenom,
    required this.paire,
    required this.taille,
  });

  final String prenom;
  final AppColorPair paire;
  final double taille;

  String get _lettres {
    final List<String> mots = prenom
        .trim()
        .split(RegExp(r'\s+'))
        .where((String m) => m.isNotEmpty)
        .toList();
    if (mots.isEmpty) {
      return '';
    }
    if (mots.length == 1) {
      return _initiale(mots.first).toUpperCase();
    }
    final String premiere = _initiale(mots.first);
    final String seconde = _initiale(mots[1]);
    // L'arabe lie ses lettres : deux initiales accolees formeraient un mot
    // (« سيدة مريم » donnait « سم », « poison »). L'antiliant (U+200C) les
    // garde isolees, lues comme deux initiales (COM-RC tour 7).
    if (_arabe.hasMatch(premiere) && _arabe.hasMatch(seconde)) {
      return '$premiere\u200C$seconde';
    }
    return (premiere + seconde).toUpperCase();
  }

  static final RegExp _arabe = RegExp(r'[\u0600-\u06FF\u0750-\u077F]');

  /// La lettre d'initiale d'un mot : en arabe, un mot qui commence par
  /// l'article « ال » donne sa lettre apres l'article (« الرحمن » donne
  /// « ر », pas l'alif de l'article ; LOT 7, 14/12). Les noms latins sont
  /// inchanges.
  ///
  /// Certains prenoms commencent par « ال » sans que ce soit l'article : la
  /// lettre fait partie du nom (« الياس », Ilyas ; « الهام », Ilham). Ils
  /// gardent leur premiere lettre, quelle que soit leur place dans le nom
  /// (LOT 7 suite, 14/12). Une liste fermee plutot qu'une regle de position :
  /// un prenom seul (« الرحمن ») ou en tete garde le bon resultat, et
  /// « محمد الياس » aussi.
  static String _initiale(String mot) {
    final Characters lettres = mot.characters;
    if (mot.startsWith('\u0627\u0644') &&
        lettres.length > 2 &&
        !_sansArticle.contains(_sansVoyelles(mot))) {
      return lettres.elementAt(2);
    }
    return lettres.first;
  }

  /// Les prenoms courants qui commencent par « ال » sans l'article.
  static const Set<String> _sansArticle = <String>{
    'الياس', // Ilyas
    'اليسع', // Al-Yasa', le prophete Elisee : « ال » fait partie du nom
    'الهام', // Ilham
    'الفت', // Olfat
    'الطاف', // Altaf
    'الماس', // Almas
    'الينا', // Alina
    'اليسا', // Elissa
  };

  /// Le mot sans ses voyelles breves ni sa chadda (« الْهَام » ecrit avec ses
  /// signes reste reconnu).
  static String _sansVoyelles(String mot) =>
      mot.replaceAll(RegExp(r'[\u064B-\u0652\u0670]'), '');

  @override
  Widget build(BuildContext context) {
    // Le style chiffre, a la taille de la tuile : une initiale n'est pas un
    // titre, et retailler un style DM Sans par `copyWith(fontSize:)` laisserait
    // son axe `opsz` cale sur l'ancienne taille.
    //
    // Le disque a un diametre fixe : a 200 % de texte, deux initiales
    // debordaient et le cercle les coupait (« MA » lu « M », capture 0b du
    // 24/09/2026). Elles tiennent desormais dans le carre inscrit du disque,
    // reduites seulement si elles n'y tiennent pas.
    // SALLE-1E (16) : sans prenom connu, un cercle vide ne dit rien : la
    // silhouette d'une personne tient la place des initiales.
    if (_lettres.isEmpty) {
      return Center(
        child: Icon(
          AppIcons.personne.repos,
          size: taille * 0.5,
          color: paire.onBackground,
        ),
      );
    }
    return Center(
      child: SizedBox.square(
        dimension: taille * 0.7,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            _lettres,
            style: paire.applyTo(AppTypography.chiffre(taille: taille * 0.36)),
          ),
        ),
      ),
    );
  }
}
