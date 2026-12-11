// IMAGES-MESSAGERIE : l'image dans une bulle (plan du directeur du 16/11/2026).
//
// - le rapport largeur / hauteur est connu d'avance : la place est reservee
//   (`tailleImageBulle`), rien ne saute au chargement ;
// - pendant le chargement, la place est peinte de la couleur moyenne, puis
//   l'image apparait en fondu (duree de `Mouvement`) ;
// - la miniature se decode a sa taille d'affichage (`cacheWidth`) ;
// - une image retiree (90 jours) n'est JAMAIS un cadre vide : une fine ligne
//   discrete la dit (`LigneImageRetiree`).

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../i18n/strings.g.dart';
import '../icons/app_icons.dart';
import '../mouvement/mouvement.dart';
import '../reseau/service_reseau.dart' show horsLigneProvider;
import '../tc_groupe/libelles_tc_groupe.dart';
import '../theme/app_delais.dart';
import '../theme/app_palette.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../widgets/action_principale.dart';
import '../widgets/skeleton.dart' show ReflecAttente;
import 'image_message.dart';
import 'phrases_images.dart';

/// La hauteur la plus grande d'une image dans une bulle : 320 au telephone,
/// 400 sur ordinateur.
double hauteurMaxImageBulle(double largeurEcran) =>
    largeurEcran >= 840 ? 400 : 320;

/// Les dimensions de la place reservee a une image.
@immutable
class TailleImageBulle {
  /// Cree la taille.
  const TailleImageBulle(this.largeur, this.hauteur);

  /// La largeur.
  final double largeur;

  /// La hauteur.
  final double hauteur;
}

/// La place de [image] dans au plus [largeurMax] x [hauteurMax], le rapport
/// conserve.
TailleImageBulle tailleImageBulle(
  ImageMessage image, {
  required double largeurMax,
  required double hauteurMax,
}) {
  double l = largeurMax;
  double h = l / image.rapport;
  if (h > hauteurMax) {
    h = hauteurMax;
    l = h * image.rapport;
  }
  return TailleImageBulle(math.max(1, l), math.max(1, h));
}

/// La couleur d'un `#rrggbb` du serveur ; `null` si illisible.
Color? couleurDepuisHex(String? hex) {
  if (hex == null) return null;
  final RegExpMatch? m = RegExp(
    r'^#?([0-9a-fA-F]{2})([0-9a-fA-F]{2})([0-9a-fA-F]{2})$',
  ).firstMatch(hex);
  if (m == null) return null;
  return Color.fromARGB(
    255,
    int.parse(m.group(1)!, radix: 16),
    int.parse(m.group(2)!, radix: 16),
    int.parse(m.group(3)!, radix: 16),
  );
}

/// L'image d'une bulle : sa place reservee, la couleur moyenne, puis l'image
/// en fondu. [progression] (0 a 1) peint un petit cercle d'envoi par-dessus.
///
/// IMAGES-CORRECTIF (directeur, 16/11/2026) :
/// - tant que les pixels n'arrivent pas, la couleur moyenne porte le reflet lent
///   du squelette ([ReflecAttente]) ; il s'arrete des la premiere image, et
///   reste fixe sous mouvement reduit ;
/// - si la miniature est en echec (adresse refusee, objet illisible) ou si le
///   serveur n'en a pas rendu, [repli] va chercher l'image complete : jamais un
///   aplat muet.
///
/// C3 PHOTOS DU CHAT (03/12/2026) : quand l'adresse signee ne se lit pas dans
/// le navigateur (plus aucune photo ne se peignait, constat du directeur),
/// [secours] demande les OCTETS au serveur, une seule fois : une miniature en
/// echec essaie le secours avant le repli ; une image sans miniature essaie le
/// repli, puis le secours.
///
/// C3, revue du 03/12 : chaque source est essayee UNE fois, dans cet ordre,
/// des que celle qui est affichee a echoue (erreur de chargement, octets
/// illisibles, ou aucune image au bout de [AppDelais.imageSansCadre]) :
/// - miniature connue : [secours], puis [secoursComplet] (une image au-dela des
///   200 plus recentes du fil n'a pas de miniature en secours), puis [repli] ;
/// - aucune miniature : [repli], [secours], puis [secoursComplet].
/// Une source en echec ne revient jamais.
///
/// C3, revue du 04/12 : une demande en ERREUR (reseau, delai depasse a
/// [AppDelais.requeteMax], plafond du serveur) arrete la chaine, la bulle dit
/// pourquoi et propose « Reessayer » (relu aussi au retour du reseau) ; quand
/// plus rien ne reste, de meme. Une miniature deja peinte reste a l'ecran au
/// renouvellement de son adresse.
class ImageDeBulle extends StatefulWidget {
  /// La cle du reflet d'attente, pour les tests.
  static const Key cleReflet = ValueKey<String>('image-bulle-reflet');

  /// La cle de l'etat « ne s'affiche pas » (phrase et « Reessayer »).
  static const Key cleEchec = ValueKey<String>('image-bulle-echec');

  /// Cree l'image de bulle.
  const ImageDeBulle({
    required this.image,
    required this.taille,
    super.key,
    this.adresse,
    this.progression,
    this.enPreparation = false,
    this.repli,
    this.secours,
    this.secoursComplet,
    this.adresseIntrouvable = false,
    this.attend = true,
    this.ecouteOctets,
    this.octetsGardes,
    this.abandonComplet,
  });

  /// Revue finale du 04/12, point 4 : appele au demontage si la demande de
  /// [secoursComplet] n'est pas revenue (une lecture encore en file
  /// d'attente est abandonnee) ; `null` : rien.
  final VoidCallback? abandonComplet;

  /// L'image rendue par le serveur (dimensions, couleur moyenne).
  final ImageMessage image;

  /// La place reservee.
  final TailleImageBulle taille;

  /// L'adresse de la miniature, ou `null` tant qu'elle n'est pas arrivee.
  final AdresseImage? adresse;

  /// L'envoi en cours, de 0 a 1 ; `null` : aucun cercle.
  final ValueListenable<double>? progression;

  /// L'image se prepare sur l'appareil : le cercle tourne sans valeur.
  final bool enPreparation;

  /// Va chercher l'image complete quand la miniature manque ; `null` : pas de
  /// repli.
  final Future<AdresseImage?> Function()? repli;

  /// C3 : les octets de l'image lus par le serveur (une [AdresseImage] qui
  /// porte ses `octets`), quand l'adresse ne se lit pas ; `null` : aucun.
  final Future<AdresseImage?> Function()? secours;

  /// C3 : les octets de l'image COMPLETE lus par le serveur, quand le secours
  /// de la miniature revient vide ; `null` : aucun.
  final Future<AdresseImage?> Function()? secoursComplet;

  /// Vrai quand la lecture des miniatures est finie et n'a rien rendu pour
  /// cette image : le repli part sans attendre une erreur.
  final bool adresseIntrouvable;

  /// Faux quand rien n'arrivera (envoi en echec) : le reflet ne tourne pas.
  final bool attend;

  /// C3 (revue du 04/12, point 2) : notifie quand de nouveaux octets sont
  /// gardes ; la bulle qui n'a rien de peint relit alors [octetsGardes].
  final Listenable? ecouteOctets;

  /// Les octets gardes de cette image (miniature, sinon complete), ou `null`.
  final AdresseImage? Function()? octetsGardes;

  @override
  State<ImageDeBulle> createState() => _EtatImageDeBulle();
}

/// Les sources d'une bulle, chacune essayee une seule fois.
enum _Source { miniature, secours, secoursComplet, repli }

class _EtatImageDeBulle extends State<ImageDeBulle>
    with WidgetsBindingObserver {
  /// Les sources demandees, dans l'ordre de leur demande.
  final List<_Source> _demandees = <_Source>[];

  /// Les demandes parties et pas encore revenues.
  final Set<_Source> _enCours = <_Source>{};

  /// Ce que chaque source a rendu (retire des qu'elle echoue).
  final Map<_Source, AdresseImage> _lues = <_Source, AdresseImage>{};

  /// Les sources qui ont echoue pour de bon (rien a rendre, octets
  /// illisibles, rien de peint a l'echeance) : on passe a la suivante.
  final Set<_Source> _echouees = <_Source>{};

  /// C3 (revue du 04/12) : une demande en ERREUR (reseau, delai, plafond)
  /// arrete la chaine : jamais une rafale vers l'image complete. La bulle dit
  /// pourquoi et propose « Reessayer », qui ne relit que [_sourceEnErreur].
  Object? _erreur;
  _Source? _sourceEnErreur;

  /// La source qui a peint sa premiere image (le reflet s'arrete).
  _Source? _peinte;

  /// La miniature deja peinte, gardee a l'ecran quand son adresse est
  /// renouvelee (ni reflet ni fondu).
  AdresseImage? _miniatureGardee;

  /// C3 (revue du 04/12, point 1) : l'image deja peinte quand arrive un AUTRE
  /// objet (l'apercu passe de la miniature a l'image complete) ; elle reste
  /// dessous jusqu'a ce que le nouvel objet soit peint.
  AdresseImage? _dessous;

  /// C3 (revue du 04/12, point 7) : la phrase d'echec affichee, gardee avec
  /// « Reessayer » tant que la nouvelle adresse (renouvellement) n'est pas
  /// peinte : la bulle en echec ne clignote pas.
  String? _phraseGardee;

  /// La minuterie de la source affichee : sans image a l'echeance, elle
  /// compte comme en echec ([AppDelais.imageSansCadre]). Suspendue quand
  /// l'application n'est pas au premier plan, et annulee des que les octets
  /// commencent d'arriver (une image lente n'est pas une image morte).
  Timer? _delai;
  String? _delaiPour;
  final Set<String> _recoit = <String>{};
  bool _premierPlan = true;

  /// Le retour du reseau, ecoute seulement pendant une erreur passagere.
  ProviderSubscription<AsyncValue<bool>>? _reseau;

  bool _lancementPrevu = false;

  @override
  void initState() {
    super.initState();
    final AppLifecycleState? etat = WidgetsBinding.instance.lifecycleState;
    _premierPlan = etat == null || etat == AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
    widget.ecouteOctets?.addListener(_surOctets);
  }

  @override
  void didUpdateWidget(ImageDeBulle avant) {
    super.didUpdateWidget(avant);
    if (!identical(avant.ecouteOctets, widget.ecouteOctets)) {
      avant.ecouteOctets?.removeListener(_surOctets);
      widget.ecouteOctets?.addListener(_surOctets);
    }
    if (widget.adresse?.url == avant.adresse?.url) return;
    final AdresseImage? ancienne = avant.adresse;
    final AdresseImage? nouvelle = widget.adresse;
    if (_peinte == _Source.miniature && ancienne != null) {
      // Un renouvellement (meme objet, seule la signature change) n'apporte
      // rien de plus : la miniature peinte reste a l'ecran.
      if (nouvelle == null || memeObjetImage(ancienne, nouvelle)) {
        _miniatureGardee ??= ancienne;
        return;
      }
      // Un autre objet (l'image complete de l'apercu) remplace la miniature
      // des qu'il est peint ; elle reste dessous jusque-la.
      _dessous = _miniatureGardee ?? ancienne;
      _miniatureGardee = null;
    }
    // Une nouvelle adresse de miniature est une autre source.
    _echouees.remove(_Source.miniature);
    if (_peinte == _Source.miniature) _peinte = null;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final bool premierPlan = state == AppLifecycleState.resumed;
    if (premierPlan == _premierPlan) return;
    _premierPlan = premierPlan;
    if (!premierPlan) {
      // Onglet cache, application en arriere-plan : le navigateur ralentit
      // ou suspend les lectures ; la minuterie attend le retour.
      _delai?.cancel();
      _delaiPour = null;
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    if (_enCours.contains(_Source.secoursComplet)) {
      widget.abandonComplet?.call();
    }
    WidgetsBinding.instance.removeObserver(this);
    widget.ecouteOctets?.removeListener(_surOctets);
    _delai?.cancel();
    _reseau?.close();
    super.dispose();
  }

  Future<AdresseImage?> Function()? _fonction(_Source s) => switch (s) {
    _Source.miniature => null,
    _Source.secours => widget.secours,
    _Source.secoursComplet => widget.secoursComplet,
    _Source.repli => widget.repli,
  };

  bool get _sansMiniature =>
      widget.adresse == null && widget.adresseIntrouvable;

  List<_Source> get _ordre => _sansMiniature
      ? const <_Source>[_Source.repli, _Source.secours, _Source.secoursComplet]
      : const <_Source>[_Source.secours, _Source.secoursComplet, _Source.repli];

  /// La source affichee : la derniere lue qui n'a pas echoue, sinon la
  /// miniature si elle n'a pas echoue.
  (_Source, AdresseImage)? get _affichee {
    for (final _Source s in _demandees.reversed) {
      final AdresseImage? a = _lues[s];
      if (a != null) return (s, a);
    }
    final AdresseImage? m = _miniatureGardee ?? widget.adresse;
    if (m != null && !_echouees.contains(_Source.miniature)) {
      return (_Source.miniature, m);
    }
    return null;
  }

  _Source? get _prochaine {
    for (final _Source s in _ordre) {
      if (!_demandees.contains(s) && _fonction(s) != null) return s;
    }
    return null;
  }

  /// La source [s] a echoue pour de bon : remise a `null`, elle ne revient
  /// pas (sauf « Reessayer » quand tout a echoue).
  void _echouer(_Source s) {
    _echouees.add(s);
    _lues.remove(s);
    if (_peinte == s) _peinte = null;
    if (s == _Source.miniature) _miniatureGardee = null;
  }

  void _lancer(_Source s) {
    final Future<AdresseImage?> Function()? f = _fonction(s);
    if (f == null || _demandees.contains(s)) return;
    setState(() {
      _demandees.add(s);
      _enCours.add(s);
    });
    // Les octets du serveur doivent etre la ; une adresse seule ne vaut que
    // pour le repli.
    final bool octetsExiges = s != _Source.repli;
    // C3 (revue du 04/12, point 2) : aucune borne ici ; celles du port font
    // foi, une par etape (sa file d'attente, sa sonde et sa nouvelle
    // tentative n'y comptent pas). Une reussite tardive est peinte.
    f().then<void>(
      (AdresseImage? a) {
        if (!mounted) return;
        setState(() {
          _enCours.remove(s);
          if (a == null || octetsExiges && a.octets == null) {
            _echouer(s);
          } else {
            _lues[s] = a;
          }
        });
      },
      onError: (Object e) {
        if (!mounted) return;
        setState(() {
          _enCours.remove(s);
          _erreur = e;
          _sourceEnErreur = s;
        });
        // C3 (revue finale du 04/12, point 6) : une image deja peinte reste
        // dessous (la miniature de l'apercu) ; l'image complete du serveur en
        // erreur ne l'efface pas, et le repli est essaye quand meme.
        if (s == _Source.secoursComplet &&
            _dessous != null &&
            !_demandees.contains(_Source.repli)) {
          _lancer(_Source.repli);
        }
        if (erreurPassagereImage(e)) _ecouterReseau();
        // Les octets sont peut-etre deja la (lus pour une autre bulle).
        _surOctets();
      },
    );
  }

  /// C3 (revue du 04/12, point 2) : de nouveaux octets sont gardes ; si cette
  /// bulle n'a rien de peint et rien qui se lise (echec, abandon, attente),
  /// elle les peint d'elle-meme.
  void _surOctets() {
    if (!mounted || _peinte != null) return;
    if (_erreur == null && _affichee != null) return;
    final AdresseImage? a = widget.octetsGardes?.call();
    if (a == null || a.octets == null) return;
    setState(() {
      _demandees
        ..remove(_Source.secours)
        ..add(_Source.secours);
      _enCours.remove(_Source.secours);
      _echouees.remove(_Source.secours);
      _lues[_Source.secours] = a;
      _erreur = null;
      _sourceEnErreur = null;
    });
  }

  /// Pendant une erreur passagere, le retour du reseau relit la source en
  /// erreur, une seule fois. Sans `ProviderScope` (tests isoles), rien.
  void _ecouterReseau() {
    if (_reseau != null) return;
    final ProviderContainer conteneur;
    try {
      conteneur = ProviderScope.containerOf(context, listen: false);
    } on Object {
      return;
    }
    _reseau = conteneur.listen<AsyncValue<bool>>(horsLigneProvider, (
      AsyncValue<bool>? avant,
      AsyncValue<bool> apres,
    ) {
      final bool etaitHors = avant?.hasValue == true && avant!.value == true;
      final bool revenu = apres.hasValue && apres.value == false;
      if (etaitHors && revenu && _erreur != null) _reessayer();
    });
  }

  /// « Reessayer » : apres une erreur, seule la source en erreur est relue ;
  /// quand tout a echoue, toutes les sources sont reprises.
  void _reessayer() {
    if (!mounted) return;
    _reseau?.close();
    _reseau = null;
    setState(() {
      final _Source? s = _sourceEnErreur;
      _erreur = null;
      _sourceEnErreur = null;
      _phraseGardee = null;
      if (s != null) {
        _demandees.remove(s);
        return;
      }
      _demandees.clear();
      _enCours.clear();
      _lues.clear();
      _echouees.clear();
      _peinte = null;
      _miniatureGardee = null;
      _dessous = null;
      _recoit.clear();
      _delaiPour = null;
    });
  }

  void _signaler(VoidCallback fait) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(fait);
    });
  }

  /// Arme la minuterie de la source affichee, une fois par source et adresse,
  /// au premier plan seulement, et tant qu'aucun octet n'arrive.
  void _armer(_Source s, AdresseImage a) {
    final String cle = '${s.name}:${a.url}';
    if (!_premierPlan || _recoit.contains(cle)) return;
    if (_delaiPour == cle || _peinte == s) return;
    _delai?.cancel();
    _delaiPour = cle;
    _delai = Timer(AppDelais.imageSansCadre, () {
      if (!mounted || _peinte == s || _recoit.contains(cle)) return;
      final (_Source, AdresseImage)? encore = _affichee;
      if (encore == null || encore.$1 != s) return;
      setState(() => _echouer(s));
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final ImageDeBulle w = widget;
    final Color fond =
        couleurDepuisHex(w.image.couleurMoyenne) ??
        palette.surfaceSunken.background;
    final double pixels = MediaQuery.devicePixelRatioOf(context);
    final int cache = (w.taille.largeur * pixels).round();
    final (_Source, AdresseImage)? affichee = _affichee;
    // La liste des miniatures est encore en lecture : on attend.
    final bool attendListe =
        w.adresse == null && !w.adresseIntrouvable && _demandees.isEmpty;
    final _Source? prochaine = _prochaine;
    final bool enErreur = _erreur != null;
    final bool aChercher =
        affichee == null && !attendListe && _enCours.isEmpty && !enErreur;
    if (aChercher && prochaine != null && !_lancementPrevu) {
      _lancementPrevu = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _lancementPrevu = false;
        if (mounted) _lancer(prochaine);
      });
    }
    final Duration fondu = Mouvement.duree(context, Mouvement.moyen);
    Widget? pixelsImage;
    if (affichee != null) {
      final (_Source source, AdresseImage a) = affichee;
      final String cleSource = '${source.name}:${a.url}';
      _armer(source, a);
      Widget apparition(
        BuildContext _,
        Widget enfant,
        int? cadre,
        bool synchrone,
      ) {
        if (cadre != null && _peinte != source) {
          _delai?.cancel();
          _signaler(() {
            _peinte = source;
            _dessous = null;
            _erreur = null;
            _sourceEnErreur = null;
            _phraseGardee = null;
          });
        }
        if (synchrone || _peinte == source) return enfant;
        return AnimatedOpacity(
          opacity: cadre == null ? 0 : 1,
          duration: fondu,
          curve: Mouvement.entree,
          child: enfant,
        );
      }

      Widget arrivee(BuildContext _, Widget enfant, ImageChunkEvent? morceau) {
        // Les octets arrivent : l'image est lente, pas morte.
        if (morceau != null && _recoit.add(cleSource)) _delai?.cancel();
        return enfant;
      }

      Widget absente(BuildContext _, Object _, StackTrace? _) {
        // La source affichee echoue (adresse refusee, octets illisibles) : la
        // suivante prend le relais.
        if (!_echouees.contains(source)) {
          _signaler(() => _echouer(source));
        }
        return const SizedBox.shrink();
      }

      final Key cle = ValueKey<String>(cleSource);
      pixelsImage = a.octets != null
          ? Image.memory(
              a.octets!,
              key: cle,
              fit: BoxFit.cover,
              cacheWidth: cache,
              frameBuilder: apparition,
              errorBuilder: absente,
              gaplessPlayback: true,
            )
          : Image.network(
              a.url,
              key: cle,
              fit: BoxFit.cover,
              cacheWidth: cache,
              frameBuilder: apparition,
              loadingBuilder: arrivee,
              errorBuilder: absente,
              gaplessPlayback: true,
              // Navigateur : l'image se lit d'abord par octets (decodee a sa
              // taille), mais si le stockage n'envoie pas d'en-tete CORS sur le
              // GET, la lecture par octets est refusee : l'image passe alors
              // par une balise <img>, qui n'en exige pas. Sans cela, la bulle
              // restait un aplat de la couleur moyenne (production, 16/11).
              webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
            );
    }
    final bool abandonne = aChercher && prochaine == null;
    final bool peinte = affichee != null && _peinte == affichee.$1;
    // Le reflet tourne tant que les pixels n'arrivent pas, et s'arrete des la
    // premiere image, a la premiere erreur, ou quand tout a echoue.
    final Object? erreur = _erreur;
    String? phrase = affichee != null
        ? null
        : erreur is EchecImage && erreur.refus == RefusImage.limiteLecture
        ? phraseRefusImage(RefusImage.limiteLecture)
        : enErreur || abandonne && w.attend
        ? t.com.messages.images.affichageEchec
        : null;
    if (phrase != null) {
      _phraseGardee = phrase;
    } else if (peinte) {
      _phraseGardee = null;
    } else {
      // Une nouvelle adresse est arrivee pendant l'echec : la phrase et
      // « Reessayer » restent jusqu'a ce qu'elle soit peinte.
      phrase = _phraseGardee;
    }
    final bool reflet =
        w.attend &&
        !peinte &&
        !abandonne &&
        !enErreur &&
        _dessous == null &&
        phrase == null;
    final bool sombre = Theme.of(context).brightness == Brightness.dark;
    final Widget surface = ColoredBox(color: fond);
    return Semantics(
      image: true,
      label: t.com.messages.images.imageJointe,
      child: SizedBox(
        width: w.taille.largeur,
        height: w.taille.hauteur,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            if (reflet)
              ReflecAttente(
                key: ImageDeBulle.cleReflet,
                lumiere: sombre
                    ? palette.surfaceSunken.onBackground
                    : palette.surfaceRaised.background,
                child: surface,
              )
            else
              surface,
            if (_dessous case final AdresseImage d when !peinte)
              _imageSimple(d, cache),
            ?pixelsImage,
            if (phrase != null)
              _EchecAffichage(
                phrase: phrase,
                reessayer: _reessayer,
                // Revue finale du 04/12, point 6 : sur une image deja peinte,
                // la phrase et « Reessayer » se posent dessous, sans la couvrir.
                surImage: _dessous != null && !peinte,
              ),
            if (w.progression != null || w.enPreparation)
              Center(child: _CercleEnvoi(progression: w.progression)),
          ],
        ),
      ),
    );
  }
}

/// C3 (revue du 04/12, point 1) : vrai quand [a] et [b] designent le MEME
/// objet (meme chemin, seule la requete signee change) : un renouvellement
/// d'adresse, pas une autre image.
bool memeObjetImage(AdresseImage a, AdresseImage b) {
  final Uri? ua = Uri.tryParse(a.url);
  final Uri? ub = Uri.tryParse(b.url);
  if (ua == null || ub == null) return a.url == b.url;
  return ua.scheme == ub.scheme && ua.host == ub.host && ua.path == ub.path;
}

/// L'image deja peinte, gardee dessous sans fondu ni minuterie.
Widget _imageSimple(AdresseImage a, int cache) => a.octets != null
    ? Image.memory(
        a.octets!,
        key: const ValueKey<String>('image-bulle-dessous'),
        fit: BoxFit.cover,
        cacheWidth: cache,
        gaplessPlayback: true,
      )
    : Image.network(
        a.url,
        key: const ValueKey<String>('image-bulle-dessous'),
        fit: BoxFit.cover,
        cacheWidth: cache,
        gaplessPlayback: true,
        webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
      );

/// C3 (revue du 04/12) : une photo qui ne s'affiche pas le dit, et propose
/// « Reessayer » (jamais un aplat muet). Dans une petite bulle, seule l'action
/// reste, sa phrase passe dans la voix du lecteur d'ecran.
class _EchecAffichage extends StatelessWidget {
  const _EchecAffichage({
    required this.phrase,
    required this.reessayer,
    this.surImage = false,
  });

  final String phrase;
  final VoidCallback reessayer;

  /// Vrai : une image deja peinte est dessous ; la phrase et « Reessayer »
  /// tiennent dans un cadre arrondi au bas de l'image, qui reste visible.
  final bool surImage;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextStyle corps = palette.surfaceSunken.applyTo(
      Theme.of(context).textTheme.bodySmall ?? const TextStyle(),
    );
    if (surImage) {
      return LayoutBuilder(
        builder: (BuildContext _, BoxConstraints c) => Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            // Comme la phrase pleine : la hauteur suit le contenu, jamais
            // celle de l'image.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(
                width: math.max(1, c.maxWidth - 2 * AppSpacing.sm),
                child: _cadreSurImage(palette, corps),
              ),
            ),
          ),
        ),
      );
    }
    return _plein(palette, corps);
  }

  Widget _cadreSurImage(AppPalette palette, TextStyle corps) => DecoratedBox(
    key: ImageDeBulle.cleEchec,
    decoration: BoxDecoration(
      color: palette.surfaceSunken.background,
      borderRadius: BorderRadius.circular(AppRadius.sm),
    ),
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Expanded(
            child: Text(
              phrase,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: corps,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          ActionPrincipale(
            libelle: t.commun.reessayer,
            libelleSemantique: '$phrase ${t.commun.reessayer}',
            onPress: reessayer,
            niveau: NiveauAction.secondaire,
            compacte: true,
            pleineLargeur: false,
          ),
        ],
      ),
    ),
  );

  Widget _plein(AppPalette palette, TextStyle corps) {
    return ColoredBox(
      key: ImageDeBulle.cleEchec,
      color: palette.surfaceSunken.background,
      child: LayoutBuilder(
        builder: (BuildContext _, BoxConstraints c) {
          final bool place = c.maxHeight >= 120 && c.maxWidth >= 160;
          final double largeur = math.max(1, c.maxWidth - 2 * AppSpacing.sm);
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: SizedBox(
                  width: largeur,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      if (place) ...<Widget>[
                        Text(
                          phrase,
                          textAlign: TextAlign.center,
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                          style: corps,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                      ActionPrincipale(
                        libelle: t.commun.reessayer,
                        libelleSemantique: '$phrase ${t.commun.reessayer}',
                        onPress: reessayer,
                        niveau: NiveauAction.secondaire,
                        compacte: true,
                        pleineLargeur: false,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Le petit cercle de progression d'un envoi, sur un disque sombre.
class _CercleEnvoi extends StatelessWidget {
  const _CercleEnvoi({required this.progression});

  final ValueListenable<double>? progression;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    Widget cercle(double? valeur) => Semantics(
      liveRegion: true,
      label: valeur == null
          ? t.com.messages.images.preparation
          : LibellesGroupe.valeurSeule(
              t.com.messages.images.envoiEnCours(
                pourcent: '${(valeur * 100).round()}',
              ),
            ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: palette.surfaceInverse.background,
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: SizedBox.square(
            dimension: AppSpacing.xxl,
            child: CircularProgressIndicator(
              value: valeur,
              strokeWidth: 3,
              color: palette.surfaceInverse.onBackground,
            ),
          ),
        ),
      ),
    );
    final ValueListenable<double>? p = progression;
    if (p == null) return cercle(null);
    return ValueListenableBuilder<double>(
      valueListenable: p,
      builder: (BuildContext _, double valeur, Widget? _) =>
          cercle(valeur <= 0 ? null : valeur),
    );
  }
}

/// Une image retiree ou expiree : une fine ligne discrete, a la place du cadre
/// vide, de la largeur de son contenu.
class LigneImageRetiree extends StatelessWidget {
  /// Cree la ligne. C3 (revue finale du 04/12, point 1) : [texte] remplace la
  /// phrase de l'image retiree (photo dont l'envoi n'a pas abouti).
  const LigneImageRetiree({super.key, this.texte, this.encre, this.icone});

  /// La phrase ; `null` : « Image retiree apres 90 jours ».
  final String? texte;

  /// C3 (relecture adverse du 04/12, point 5) : l'encre de la bulle qui porte
  /// la ligne (la bulle de soi est violette : l'encre attenuee de la page n'y
  /// se lit pas) ; `null` : l'encre attenuee.
  final Color? encre;

  /// C3 (verification du 04/12, point 5) : l'icone de la ligne ; `null` :
  /// celle de l'image retiree.
  final AppIcon? icone;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final Color? encre = this.encre;
    final TextStyle base =
        Theme.of(context).textTheme.bodySmall ?? const TextStyle();
    final TextStyle corps = encre == null
        ? palette.inkMuted.applyTo(base)
        : base.copyWith(color: encre);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(
          (icone ?? AppIcons.imageRetiree).repos,
          size: AppSpacing.lg,
          color: encre ?? palette.inkMuted.asIconTheme().color,
        ),
        const SizedBox(width: AppSpacing.sm),
        Flexible(
          child: Text(texte ?? t.com.messages.images.retiree, style: corps),
        ),
      ],
    );
  }
}
