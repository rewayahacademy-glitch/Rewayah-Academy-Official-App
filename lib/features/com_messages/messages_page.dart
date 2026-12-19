// Les Messages metier (COM-M01, COM-W01 ; spec section 3, section 16,
// section 17, section 23, section 25).
//
// Une seule page pour le tuteur (`/tuteur/messages`), l'enseignant
// (`/enseignant/messages`) et, par la voie tuteur, l'eleve adulte : le
// routeur donne le retour du role, la page ne lit aucun role. Elle se pose
// dans la coquille du role (aucune destination ajoutee) et dispose ses
// panneaux sur l'espace de travail adaptatif du socle :
//
// - ordinateur : Navigation (la coquille) | Conversations | Fil | Contexte ;
// - tablette : Conversations | Fil, le contexte en feuille ;
// - telephone : une surface a la fois, la liste (`/messages`) OU le fil
//   (`/messages/:filId`), le retour de la page ramene a la liste ; le champ
//   reste au-dessus du clavier logiciel.
//
// Aucune colonne vide : sans fil ouvert, la colonne du fil dit quoi faire ;
// sans liste a montrer (chargement, vide, erreur, indisponible), l'etat
// prend la place de la liste et aucune colonne n'est reservee.
//
// Etats (spec section 25) : chargement (squelette), contenu, vide (« Aucune
// conversation pour le moment. »), erreur (« Reessayer »), hors ligne
// (bandeau des communications, contenu deja lu garde ; sans contenu, l'etat
// hors ligne et « Reessayer »), capacite indisponible (port neutre, sans
// « Reessayer »), fil inaccessible (permission refusee, rien du fil n'est
// rendu : R-COM-02), envoi en cours, envoi non confirme (R-COM-13), non lu
// et action requise (badge).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/communications/capacites_communication.dart';
import '../../core/communications/veille_messages.dart';
import '../../core/fluidite/action_anticipee.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/observabilite/journal_dev.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/etat_routeur_sur.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/theme/app_delais.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/espace_travail_adaptatif.dart';
import '../../core/widgets/page_conversation_plein_ecran.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/pied_de_liste.dart';
import '../../core/widgets/vue_etat_communication.dart';
import '../com_vocal/envoi_vocal.dart';
import '../com_vocal/port_enregistreur_vocal.dart';
import 'barre_conversation.dart';
import 'entree_messages_contexte.dart' show retourDuFil;
import 'fil_contextuel.dart';
import 'images_du_fil.dart';
import 'liste_fils.dart';
import 'memoire_pages_fil.dart';
import 'panneau_contexte_fil.dart';
import 'port_messages_metier.dart';
import 'recherche_fils.dart';

/// Le chemin de la liste des Messages, depuis l'adresse courante : l'adresse
/// elle-meme pour la liste, sans son dernier segment pour un fil.
String cheminListeMessages(Uri adresse, {required bool filOuvert}) {
  if (!filOuvert) return adresse.path;
  final List<String> segments = adresse.pathSegments;
  return '/${segments.take(segments.length - 1).join('/')}';
}

/// Ce que l'espace des Messages garde d'une adresse a l'autre : la liste
/// deja lue et la recherche en cours.
///
/// Ouvrir un fil depuis la liste (`/messages` vers `/messages/:filId`) pose
/// une nouvelle page au-dessus de celle de la liste ; sans cette memoire, sa
/// colonne de liste repartirait du squelette avec une recherche vide. Elle
/// vit tant qu'un espace des Messages est monte, et repart a zero avec le
/// port (changement de session ou de demonstration).
class MemoireMessages {
  /// La recherche des fils, partagee par les listes de chaque adresse.
  final RechercheFilsControleur recherche = RechercheFilsControleur();

  /// La derniere liste lue, ou `null` avant la premiere lecture reussie.
  /// PERF-C : la premiere page, quand la liste se lit par pages.
  List<ResumeFil>? liste;

  /// PERF-C : ou lire la page qui suit [liste] (`null` : rien apres).
  CurseurFils? suivante;

  /// PERF-C : le rang de la veille des messages au depart de la lecture de
  /// [liste] (`-1` : inconnu), et l'instant de ce depart.
  int rang = -1;

  /// L'instant du depart de la lecture de [liste].
  DateTime lueA = DateTime.fromMillisecondsSinceEpoch(0);

  /// PERF-C (29/11/2026) : vrai quand [liste] vaut encore la reponse du
  /// serveur : aucun signal des messages depuis sa lecture ([rangActuel]
  /// inchange) et lue il y a moins de [AppDelais.memoireListeMessages]. Ouvrir
  /// un fil pose une nouvelle page au-dessus de la liste ; elle ne relit plus
  /// toute la messagerie (`com_lister_fils`, 1 s de base) quand rien n'a
  /// bouge.
  bool aJour(int rangActuel, DateTime maintenant) =>
      liste != null &&
      rang == rangActuel &&
      maintenant.difference(lueA) < AppDelais.memoireListeMessages;
}

/// BULLES-MESSAGERIE (directeur, 16/11/2026) : la largeur fixe de la liste des
/// conversations ; la conversation prend le reste.
const double largeurListeConversations = 360;

/// BULLES-MESSAGERIE : le panneau « Contexte » est ferme par defaut sous cette
/// largeur d'ecran ; l'icone « info » de la barre de la conversation l'ouvre.
const double largeurContexteOuvertParDefaut = 1600;

/// La memoire de l'espace des Messages (voir [MemoireMessages]).
final Provider<MemoireMessages> memoireMessagesProvider =
    Provider.autoDispose<MemoireMessages>((Ref ref) {
      ref.watch(portMessagesMetierProvider);
      final MemoireMessages memoire = MemoireMessages();
      ref.onDispose(memoire.recherche.dispose);
      return memoire;
    });

/// Les Messages metier, page routee du tuteur et de l'enseignant.
class MessagesPage extends StatelessWidget {
  /// Cree la page.
  const MessagesPage({super.key, this.filId, this.cheminRetour});

  /// Le fil demande par l'adresse (`/messages/:filId`), s'il y en a un.
  /// Jamais une autorisation : le port decide (COM-BR-01).
  final String? filId;

  /// Ou mene le retour : la page du role d'ou l'on vient, donnee par le
  /// routeur (jamais lue d'un role). Nul : aucun disque retour.
  final String? cheminRetour;

  void _ouvrirFil(BuildContext context, String id) {
    final String liste = cheminListeMessages(
      adresseRouteurSur(context) ?? Uri(),
      filOuvert: filId != null,
    );
    final String cible = '$liste/${Uri.encodeComponent(id)}';
    // H19-G : passer d'un fil a un autre (liste et fil cote a cote) remplace
    // le fil dans l'historique, comme un onglet ; ouvrir un fil depuis la
    // liste ajoute un pas, que la fleche du fil recule.
    if (filId != null) {
      sansEntreeNouvelle(context, () => GoRouter.of(context).go(cible));
    } else {
      GoRouter.of(context).go(cible);
    }
  }

  /// Le retour de la page passe d'abord par le chemin du retour systeme :
  /// une recherche plein ecran ouverte sur la liste (telephone) l'intercepte
  /// et se referme ; sinon, la page mene a [chemin].
  Future<void> _retour(BuildContext context, String chemin) async {
    if (filId == null && await Navigator.of(context).maybePop()) return;
    if (!context.mounted) return;
    // Un fil ouvert depuis une page (la Classe) ramene a cette page ; sans
    // origine (liste des Messages, lien direct), le comportement habituel.
    final String? origine = retourDuFil(adresseRouteurSur(context));
    // H19-G (enseignant S2-1) : la fleche recule d'un pas dans l'historique
    // (la liste, ou la page d'ou le fil a ete ouvert) ; le retour du
    // navigateur ne rouvre donc jamais la conversation fermee. Sans page
    // d'avant (lien direct, application installee), la page d'origine, a la
    // place du fil.
    if (reculerDUnPas()) return;
    if (!context.mounted) return;
    sansEntreeNouvelle(
      context,
      () => GoRouter.of(context).go(origine ?? chemin),
    );
  }

  @override
  Widget build(BuildContext context) {
    final VoidCallback? retourFil = switch ((filId, cheminRetour)) {
      (String _, final String chemin) => () => unawaited(
        _retour(context, chemin),
      ),
      _ => null,
    };
    if (filId != null && conversationPleinEcran(context)) {
      // MESSAGERIE-PLEIN-ECRAN : au telephone, la conversation est une page
      // a elle (une barre compacte, le fil, le champ) ; ni titre ni barre
      // globale au-dessus.
      return PageConversationPleinEcran(
        child: EspaceMessagesMetier(
          filId: filId,
          pleinEcran: true,
          onOuvrirFil: (String id) => _ouvrirFil(context, id),
          onRetourFil: retourFil,
        ),
      );
    }
    return PageShell(
      // D-FUS-3 : le corps pose le bandeau hors ligne des Communications ;
      // pas de bandeau generique en plus.
      bandeauHorsLigne: const SizedBox.shrink(),
      titre: t.com.messages.titre,
      onRetour: switch (cheminRetour) {
        final String chemin => () => unawaited(_retour(context, chemin)),
        null => null,
      },
      defilante: false,
      // BANDE-SUITE (11/11/2026) : la liste des conversations passe sous la
      // barre flottante. Un fil ouvert garde l'encart hors de son corps : sa
      // saisie, fixe en bas, reste au-dessus de la barre.
      encartBasDansLeCorps: filId == null,
      child: EspaceMessagesMetier(
        filId: filId,
        onOuvrirFil: (String id) => _ouvrirFil(context, id),
        // COM-R-3, constat 8 : le meme retour, dans la ligne compacte du
        // fil quand la tete de la page defile avec les messages.
        onRetourFil: switch ((filId, cheminRetour)) {
          (String _, final String chemin) => () => unawaited(
            _retour(context, chemin),
          ),
          _ => null,
        },
      ),
    );
  }
}

/// Vrai au telephone (gabarit mobile, la ou la coquille s'efface devant une
/// conversation ouverte) : la conversation est alors une page a elle.
bool conversationPleinEcran(BuildContext context) =>
    AppGabarit.de(context) == Gabarit.mobile;

/// L'espace des Messages metier : liste, fil, contexte, et leurs etats.
///
/// Sans route : la page routee et la demonstration le posent, chacune avec
/// sa facon d'ouvrir un fil ([onOuvrirFil]).
class EspaceMessagesMetier extends ConsumerStatefulWidget {
  /// Cree l'espace.
  const EspaceMessagesMetier({
    required this.onOuvrirFil,
    super.key,
    this.filId,
    this.onOuvrirObjet,
    this.onRetourFil,
    this.horloge = DateTime.now,
    this.pleinEcran = false,
  });

  /// Le fil ouvert, ou `null` pour la liste seule.
  final String? filId;

  /// Ouvre un fil (par l'adresse, ou par l'etat de la demonstration).
  final ValueChanged<String> onOuvrirFil;

  /// Ouvre un objet lie du panneau ; par defaut, le routeur.
  final ValueChanged<String>? onOuvrirObjet;

  /// Le retour de la page quand un fil est ouvert (vers la liste), ou
  /// `null` : le fil le pose dans sa ligne compacte quand la tete de la page
  /// defile avec les messages (COM-R-3, constat 8).
  final VoidCallback? onRetourFil;

  /// L'heure courante, pour la liste.
  final DateTime Function() horloge;

  /// Telephone, fil ouvert : la conversation est une page a elle
  /// (`FilContextuel.pleinEcran`).
  final bool pleinEcran;

  /// La cle de la phrase « Choisissez une conversation », pour les tests.
  /// PERF-C : le pied de la liste lue par pages.
  static const ValueKey<String> clePied = ValueKey<String>(
    'messages-pied-de-liste',
  );

  static const ValueKey<String> cleChoisir = ValueKey<String>(
    'messages-choisir',
  );

  @override
  ConsumerState<EspaceMessagesMetier> createState() =>
      _EspaceMessagesMetierState();
}

class _EspaceMessagesMetierState extends ConsumerState<EspaceMessagesMetier> {
  AsyncValue<List<ResumeFil>> _liste =
      const AsyncValue<List<ResumeFil>>.loading();
  AsyncValue<FilMetier?> _fil = const AsyncValue<FilMetier?>.loading();

  /// FLUIDITE-2 : les fils marques lus d'avance, par identifiant, tant que le
  /// serveur n'a pas confirme (`lib/core/fluidite/action_anticipee.dart`).
  /// Leur badge est retire tout de suite ; un echec le remet, sans message
  /// (rouvrir le fil relance la lecture).
  final Map<String, ActionAnticipee> _lectures = <String, ActionAnticipee>{};

  /// PERF-C (29/11/2026) : la liste lue par pages de 50 (`PortPagesFils`,
  /// `com_lister_fils_resume`). Les pages deja lues, le curseur qui suit
  /// chacune (`null` : derniere page), et la page montree. Un port sans pages
  /// (demonstration, faux) rend tout en une page : rien ne change.
  final List<List<ResumeFil>> _pages = <List<ResumeFil>>[];
  final List<CurseurFils?> _apres = <CurseurFils?>[];
  int _pageMontree = 0;
  bool _suiteEnCours = false;

  /// PERF-C : ce que la liste demande de plus (filtre ou recherche sur TOUS
  /// les fils), et vrai pendant la lecture des pages qui y repondent.
  BesoinListeFils _besoin = BesoinListeFils.rien;
  bool _lectureBesoin = false;

  /// Tous les fils deja lus, page apres page, sans doublon.
  List<ResumeFil> get _tousLus {
    final Set<String> vus = <String>{};
    return <ResumeFil>[
      for (final List<ResumeFil> page in _pages)
        for (final ResumeFil f in page)
          if (vus.add(f.id)) f,
    ];
  }

  PortMessagesMetier get _port => ref.read(portMessagesMetierProvider);

  /// PE-D1 : la memoire des messages du fil ouvert, partagee par le fil et le
  /// panneau de contexte ; une nouvelle a chaque fil.
  MemoirePagesFil? _memoire;

  MemoirePagesFil _memoireDe(FilMetier fil) {
    final MemoirePagesFil? actuelle = _memoire;
    if (actuelle != null && _memoireFil == fil.id) {
      return actuelle..recevoir(fil);
    }
    // L'ancienne est liberee apres l'image : le fil qui l'ecoute se demonte.
    if (actuelle != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => actuelle.dispose());
    }
    _memoireFil = fil.id;
    return _memoire = MemoirePagesFil(
      lire: switch (_port) {
        final PortPagesFil pages => (String avantId) => pages.messagesAvant(
          fil.id,
          avantId,
        ),
        _ => null,
      },
    )..recevoir(fil);
  }

  String? _memoireFil;

  /// MESSAGERIE-TEMPS-REEL : le porteur du fil a l'ecran, garde pour le
  /// fermer au demontage (le `ref` n'y est plus lisible).
  late final FilAfficheControleur _filAffiche;

  @override
  void dispose() {
    _memoire?.dispose();
    for (final ActionAnticipee a in _lectures.values) {
      a.dispose();
    }
    final String? id = widget.filId;
    if (id != null) {
      // Apres le rendu en cours : un fournisseur ne change pas pendant un
      // demontage.
      Future<void>.microtask(() => _filAffiche.fermer(id));
    }
    super.dispose();
  }

  /// La liste a montrer : celle du serveur, sans le badge des fils en cours
  /// de lecture. Une relecture arrivee avant que le serveur ait ecrit la
  /// lecture ne remet donc pas le badge pendant l'envoi.
  List<ResumeFil> _avecLectures(List<ResumeFil> fils) => <ResumeFil>[
    for (final ResumeFil f in fils)
      if (_lectures[f.id]?.etat == EtatAnticipe.enCours ||
          _lectures[f.id]?.etat == EtatAnticipe.confirme)
        ResumeFil(
          id: f.id,
          objet: f.objet,
          interlocuteurs: f.interlocuteurs,
          apercu: f.apercu,
          apercuPhoto: f.apercuPhoto,
          dernierMessageLe: f.dernierMessageLe,
          // Ouvert : lu par l'equipe, donc plus nouveau (NOUVEAU-FILS).
        )
      else
        f,
  ];

  @override
  void initState() {
    super.initState();
    _filAffiche = ref.read(filAfficheProvider.notifier);
    // Une liste deja lue a une autre adresse se montre tout de suite, puis se
    // relit sans squelette.
    final MemoireMessages memoire = ref.read(memoireMessagesProvider);
    final List<ResumeFil>? connue = memoire.liste;
    if (connue == null) {
      _chargerListe();
    } else {
      _liste = AsyncValue<List<ResumeFil>>.data(connue);
      _pages.add(connue);
      _apres.add(memoire.suivante);
      // PERF-C : relue seulement si un signal est arrive depuis, ou si elle
      // date ([MemoireMessages.aJour]).
      if (!memoire.aJour(
        ref.read(etatVeilleMessagesProvider).rang,
        DateTime.now(),
      )) {
        _chargerListe(silencieux: true);
      }
    }
    final String? id = widget.filId;
    if (id != null) _chargerFil(id);
  }

  @override
  void didUpdateWidget(EspaceMessagesMetier ancien) {
    super.didUpdateWidget(ancien);
    final String? id = widget.filId;
    final String? avant = ancien.filId;
    if (id != avant && avant != null) {
      Future<void>.microtask(() => _filAffiche.fermer(avant));
    }
    if (id != ancien.filId && id != null) _chargerFil(id);
  }

  /// MESSAGERIE-TEMPS-REEL (14/11/2026) : un signal du serveur (message recu,
  /// lecture faite ailleurs) relit la liste et le fil ouvert, sans squelette ;
  /// un echec garde ce qui est montre. Un message arrive dans le fil ouvert
  /// est marque lu, puisqu'il est a l'ecran.
  Future<void> _relireEnDirect() async {
    unawaited(_chargerListe(silencieux: true));
    final String? id = widget.filId;
    final FilMetier? avant = _fil.value;
    if (id == null || avant == null || avant.id != id) return;
    final AsyncValue<FilMetier?> lu = await AsyncValue.guard<FilMetier?>(
      () => _port.fil(id),
    );
    if (!mounted || widget.filId != id) return;
    final FilMetier? fil = lu.value;
    if (fil == null || fil.id != id) return;
    // PE-D1 : le fil rendu n'est que sa page la plus recente ; un message
    // arrive se lit au dernier message, pas au nombre.
    final bool nouveau =
        fil.messages.isNotEmpty &&
        (avant.messages.isEmpty ||
            fil.messages.last.id != avant.messages.last.id);
    setState(() => _fil = AsyncValue<FilMetier?>.data(fil));
    if (nouveau) unawaited(_marquerLu(id));
  }

  /// Lit la liste. [silencieux] : relecture apres une action (lu, envoi),
  /// la liste deja montree reste en place, et un echec ne l'efface pas.
  Future<void> _chargerListe({bool silencieux = false}) async {
    // PERF-C : les lectures deja confirmees au depart de cette relecture sont
    // dans la reponse du serveur ; elles cessent d'etre affichees d'avance
    // quand elle arrive.
    final List<(String, ActionAnticipee)> confirmees =
        <(String, ActionAnticipee)>[
          for (final MapEntry<String, ActionAnticipee> e in _lectures.entries)
            if (e.value.etat == EtatAnticipe.confirme) (e.key, e.value),
        ];
    final int rang = ref.read(etatVeilleMessagesProvider).rang;
    final DateTime depart = DateTime.now();
    if (!silencieux) {
      setState(() => _liste = const AsyncValue<List<ResumeFil>>.loading());
    }
    CurseurFils? suivante;
    final AsyncValue<List<ResumeFil>> lue =
        await AsyncValue.guard<List<ResumeFil>>(() async {
          final PortMessagesMetier port = _port;
          final List<ResumeFil> fils;
          if (port is PortPagesFils) {
            final PageFils page = await (port as PortPagesFils).pageFils();
            fils = page.fils;
            suivante = page.suivante;
          } else {
            fils = await port.fils();
          }
          // Defense de surface : une annonce, une publication ou un canal
          // n'ont pas leur place dans les Messages metier.
          return <ResumeFil>[
            for (final ResumeFil f in fils)
              if (estFilMetier(f)) f,
          ];
        });
    if (!mounted) return;
    if (silencieux && lue.hasError) return;
    if (lue.value case final List<ResumeFil> fils) {
      ref.read(memoireMessagesProvider)
        ..liste = fils
        ..suivante = suivante
        ..rang = rang
        ..lueA = depart;
      for (final (String id, ActionAnticipee lecture) in confirmees) {
        if (identical(_lectures[id], lecture)) _lectures.remove(id)?.dispose();
      }
      // PERF-C : la premiere page est relue. Quand d'autres pages sont deja
      // lues (fleches, filtre, recherche), elles restent : la nouvelle
      // premiere page passe devant l'ancienne, dont les fils absents de la
      // nouvelle sont gardes (un fil pousse plus bas par un message recu ne
      // disparait pas entre deux pages), et le curseur qui suit reste celui
      // des pages deja lues. Une autre page montree reste a l'ecran.
      if (_pages.length > 1 || _pageMontree > 0) {
        final Set<String> nouveaux = <String>{
          for (final ResumeFil f in fils) f.id,
        };
        final List<ResumeFil> premiere = <ResumeFil>[
          ...fils,
          for (final ResumeFil f in _pages.first)
            if (!nouveaux.contains(f.id)) f,
        ];
        setState(() {
          _pages[0] = premiere;
          if (_pageMontree == 0) {
            _liste = AsyncValue<List<ResumeFil>>.data(premiere);
          }
        });
        return;
      }
      _pages
        ..clear()
        ..add(fils);
      _apres
        ..clear()
        ..add(suivante);
      _pageMontree = 0;
    }
    setState(() => _liste = lue);
  }

  /// PERF-C : montre la page [k] ; la page qui suit la derniere lue est
  /// demandee au serveur. Une page suivante vide (la liste tenait juste dans
  /// la precedente) ne s'ouvre pas : la fleche disparait.
  Future<void> _allerPage(int k) async {
    if (k < 0 || _suiteEnCours) return;
    if (k < _pages.length) {
      setState(() {
        _pageMontree = k;
        _liste = AsyncValue<List<ResumeFil>>.data(_pages[k]);
      });
      return;
    }
    final CurseurFils? curseur = _apres.isEmpty ? null : _apres.last;
    final PortMessagesMetier port = _port;
    if (k != _pages.length || curseur == null || port is! PortPagesFils) {
      return;
    }
    setState(() => _suiteEnCours = true);
    final AsyncValue<PageFils> lue = await AsyncValue.guard<PageFils>(
      () => (port as PortPagesFils).pageFils(apres: curseur),
    );
    if (!mounted) return;
    final PageFils? page = lue.value;
    setState(() {
      _suiteEnCours = false;
      if (page == null) {
        _liste = AsyncValue<List<ResumeFil>>.error(
          lue.error ?? StateError('page'),
          lue.stackTrace ?? StackTrace.current,
        );
        return;
      }
      final List<ResumeFil> fils = <ResumeFil>[
        for (final ResumeFil f in page.fils)
          if (estFilMetier(f)) f,
      ];
      if (fils.isEmpty) {
        _apres[_apres.length - 1] = null;
        return;
      }
      _pages.add(fils);
      _apres.add(page.suivante);
      _pageMontree = k;
      _liste = AsyncValue<List<ResumeFil>>.data(fils);
    });
  }

  /// PERF-C (coordinateur, 30/11/2026 : « memes donnees affichees ») : un
  /// filtre ou une recherche porte sur TOUS les fils. La page lit la suite,
  /// page apres page (les resultats arrivent au fur et a mesure), et s'arrete
  /// des que la reponse est complete :
  /// - « Non lus » : quand chaque fil non lu (`com_non_lus_par_objet`, tous les
  ///   fils, une lecture legere) est lu ;
  /// - « Nouveaux » : quand l'activite atteinte depasse 7 jours (aucun fil
  ///   plus ancien ne peut etre nouveau) ;
  /// - une recherche : a la fin de la liste.
  void _auBesoin(BesoinListeFils besoin) {
    _besoin = besoin;
    if (besoin != BesoinListeFils.rien && !_lectureBesoin) {
      unawaited(_lirePourLeBesoin());
    }
  }

  Future<void> _lirePourLeBesoin() async {
    final PortMessagesMetier port = _port;
    if (port is! PortPagesFils || _apres.isEmpty || _apres.last == null) {
      return;
    }
    final PortPagesFils pages = port as PortPagesFils;
    setState(() => _lectureBesoin = true);
    Set<String>? nonLus;
    try {
      while (mounted && _besoin != BesoinListeFils.rien) {
        final CurseurFils? curseur = _apres.isEmpty ? null : _apres.last;
        if (curseur == null) break;
        final BesoinListeFils besoin = _besoin;
        if (besoin == BesoinListeFils.nonLus) {
          nonLus ??= <String>{
            for (final NonLusFil n in await lireNonLus(port)) n.filId,
          };
          final Set<String> lus = <String>{
            for (final ResumeFil f in _tousLus) f.id,
          };
          if (lus.containsAll(nonLus)) break;
        } else if (besoin == BesoinListeFils.nouveaux &&
            plusAucunNouveauApres(curseur, widget.horloge())) {
          break;
        }
        final PageFils page = await pages.pageFils(apres: curseur);
        if (!mounted) return;
        setState(() {
          final List<ResumeFil> fils = <ResumeFil>[
            for (final ResumeFil f in page.fils)
              if (estFilMetier(f)) f,
          ];
          if (page.fils.isEmpty) {
            _apres[_apres.length - 1] = null;
          } else {
            _pages.add(fils);
            _apres.add(page.suivante);
          }
        });
      }
    } on Object catch (e) {
      // La suite n'a pas pu etre lue : ce qui est lu reste montre ; changer
      // de filtre ou de recherche relance la lecture.
      journalDev('Suite de la liste illisible : ${e.runtimeType}');
    } finally {
      if (mounted) setState(() => _lectureBesoin = false);
    }
  }

  /// PERF-C : le pied de la liste quand elle a plus d'une page, sinon rien.
  /// Le total n'est dit qu'une fois la derniere page atteinte (le serveur ne
  /// le rend pas).
  Widget? _piedDeListe() {
    if (_pages.isEmpty || (_pages.length == 1 && _apres.first == null)) {
      return null;
    }
    int avant = 0;
    for (int i = 0; i < _pageMontree && i < _pages.length; i++) {
      avant += _pages[i].length;
    }
    final int nombre = _pageMontree < _pages.length
        ? _pages[_pageMontree].length
        : 0;
    final bool suite =
        _pageMontree < _pages.length - 1 ||
        (_pageMontree < _apres.length && _apres[_pageMontree] != null);
    // Le total n'est dit que quand toute la liste est lue (derniere page
    // atteinte, ou lue pour un filtre ou une recherche) : jamais un nombre
    // faux avant.
    int? total;
    if (_apres.isNotEmpty && _apres.last == null) {
      total = 0;
      for (final List<ResumeFil> page in _pages) {
        total = total! + page.length;
      }
    }
    return PiedDeListe(
      key: EspaceMessagesMetier.clePied,
      debut: avant + 1,
      fin: avant + nombre,
      total: total,
      mention: t.commun.listes.parPage(n: PortPagesFils.taillePage),
      onPrecedent: _pageMontree > 0 && !_suiteEnCours
          ? () => unawaited(_allerPage(_pageMontree - 1))
          : null,
      onSuivant: suite && !_suiteEnCours
          ? () => unawaited(_allerPage(_pageMontree + 1))
          : null,
    );
  }

  Future<void> _chargerFil(String id) async {
    setState(() => _fil = const AsyncValue<FilMetier?>.loading());
    final AsyncValue<FilMetier?> lu = await AsyncValue.guard<FilMetier?>(
      () async {
        final FilMetier? fil = await _port.fil(id);
        // Un fil rendu sous un autre identifiant n'est pas celui demande :
        // il est traite comme absent, jamais montre a sa place.
        return fil != null && fil.id == id ? fil : null;
      },
    );
    if (!mounted || widget.filId != id) return;
    setState(() => _fil = lu);
    if (lu.value != null) {
      _filAffiche.ouvrir(id);
      unawaited(_marquerLu(id));
    }
  }

  /// FLUIDITE-2 (DECISION-FLUIDITE §1, action instantanee) : le badge du fil
  /// tombe tout de suite, puis `com_marquer_lu` part. `com_marquer_lu` est
  /// idempotent cote serveur (`ON CONFLICT ... greatest(lu_jusqu_au)`) : la
  /// cle de l'outil ne part pas au serveur. Echec : le badge revient, sans
  /// message ; rouvrir le fil relance la lecture (« Reessayer » n'apparait que
  /// si la personne agit encore).
  Future<void> _marquerLu(String id) async {
    if (_lectures[id]?.etat == EtatAnticipe.enCours) return;
    _lectures.remove(id)?.dispose();
    final ActionAnticipee lecture = ActionAnticipee(
      nature: NatureAction.instantanee,
      cle: id,
      envoi: (String _) => _port.marquerLu(id),
    );
    lecture.addListener(() {
      if (mounted) setState(() {});
    });
    setState(() => _lectures[id] = lecture);
    final bool lu = await lecture.tenter();
    if (!lu) {
      // Le badge revient : rien n'est affirme.
      if (mounted) setState(() => _lectures.remove(id)?.dispose());
      return;
    }
    // PERF-C (29/11/2026, DECISION-FLUIDITE : une ligne change, la liste
    // entiere n'est pas relue) : la lecture confirmee reste affichee d'avance
    // (badge retire) jusqu'a la prochaine relecture de la liste, qui la porte.
    // Avant, chaque fil ouvert relisait toute la messagerie (`com_lister_fils`,
    // 1 s de base) en plus de la relecture que le signal de lecture du serveur
    // provoque deja. La memoire de la liste suit, pour un retour sur la page.
    if (!mounted) return;
    if (_liste.value case final List<ResumeFil> fils when _pageMontree == 0) {
      ref.read(memoireMessagesProvider).liste = _avecLectures(fils);
    }
  }

  /// PE-D1 : [port] est lu a la construction du fil, pas a l'envoi : un
  /// reessai automatique peut partir apres que la page a ete quittee (le
  /// `ref` n'y est plus lisible), et doit aboutir quand meme.
  Future<void> _envoyer(
    PortMessagesMetier port,
    String filId,
    String texte,
    String cle,
  ) async {
    await port.envoyer(filId, texte, cle);
    // L'apercu et l'ordre de la liste suivent le message confirme.
    if (mounted) unawaited(_chargerListe(silencieux: true));
  }

  /// L'envoi d'un vocal (COM-FUS) : par le port des vocaux (COM-BR-03),
  /// neutre en production ; la liste suit le vocal confirme.
  Future<void> _envoyerVocal(
    String filId,
    EnregistrementVocal vocal,
    String cle,
  ) async {
    await ref
        .read(portEnvoiVocalProvider)
        .envoyer(
          destination: DestinationVocal.fil(filId),
          vocal: vocal,
          cleIdempotence: cle,
        );
    unawaited(_chargerListe(silencieux: true));
  }

  @override
  Widget build(BuildContext context) {
    // HEURES-PROFIL H2 (12/11/2026) : la page ecoute le fuseau du profil ;
    // quand il arrive apres son premier rendu, ses heures se redessinent.
    ref.watch(monHorlogeProvider);
    ref.listen<int>(
      etatVeilleMessagesProvider.select((EtatVeilleMessages e) => e.rang),
      (int? _, int _) => unawaited(_relireEnDirect()),
    );
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    final RechercheFilsControleur recherche = ref
        .watch(memoireMessagesProvider)
        .recherche;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // D-FUS-3 (05/10, choix a) : seul ce bandeau s'affiche ; la page
        // retire le bandeau generique de `PageShell` (`reseau.horsLigne`,
        // « l'envoi attendra »), car un message n'est pas mis en file : il
        // passe en « non confirme » avec « Reessayer ».
        if (horsLigne) ...<Widget>[
          const BandeauHorsLigneCommunication(encadre: true),
          Ecart.vLg,
        ],
        // Directeur, 20/11/2026 : l'avis « Messages pas en direct » est
        // retire (« inutile »). Quand le temps reel tombe, la page se relit
        // d'elle-meme sans rien afficher.
        Expanded(
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints contraintes) =>
                _espace(
                  colonnesPour(contraintes.maxWidth),
                  horsLigne,
                  recherche,
                ),
          ),
        ),
      ],
    );
  }

  Widget _espace(
    int colonnes,
    bool horsLigne,
    RechercheFilsControleur recherche,
  ) {
    final String? filId = widget.filId;
    final List<ResumeFil>? lus = _liste.hasValue && !_liste.isLoading
        ? _liste.value
        : null;
    final List<ResumeFil>? fils = lus == null ? null : _avecLectures(lus);
    final bool contenu = fils != null && fils.isNotEmpty;
    final Widget? listeFils = contenu
        ? ListeFils(
            fils: fils,
            onOuvrir: widget.onOuvrirFil,
            filSelectionne: colonnes > 1 ? filId : null,
            rechercheEnSurface: colonnes == 1,
            horloge: widget.horloge,
            recherche: recherche,
            pied: _piedDeListe(),
            page: _pageMontree,
            tousLesFils: _pages.length > 1 ? _avecLectures(_tousLus) : null,
            onBesoin: _auBesoin,
            chargementSuite: _lectureBesoin,
          )
        : null;
    final Widget etatListe = _etatListe(horsLigne);

    if (filId == null) {
      return EspaceTravailAdaptatif(
        liste: colonnes == 1 ? (listeFils ?? etatListe) : listeFils,
        largeurListeFixe: largeurListeConversations,
        surfaceMobile: SurfaceMobile.liste,
        principal: contenu ? _choisir() : etatListe,
      );
    }
    final FilMetier? fil = _fil.hasValue && !_fil.isLoading ? _fil.value : null;
    return EspaceTravailAdaptatif(
      liste: listeFils ?? etatListe,
      principal: _vueFil(filId, horsLigne),
      largeurListeFixe: largeurListeConversations,
      contexteOuvertInitial:
          MediaQuery.sizeOf(context).width >= largeurContexteOuvertParDefaut,
      // R-02 : un fil rendu pose (i) dans la rangee de son en-tete, au lieu
      // d'une rangee a part qui lui prend de la hauteur.
      barreDansEntete: fil != null,
      contexte: fil == null
          ? null
          : PanneauContexteFil(
              key: ValueKey<String>('panneau-${fil.id}'),
              fil: fil,
              memoire: _memoireDe(fil),
              onOuvrirObjet: widget.onOuvrirObjet,
            ),
    );
  }

  /// La colonne du fil quand aucun fil n'est ouvert : dire quoi faire,
  /// jamais une colonne vide (vue partagee, R-23).
  Widget _choisir() => VueChoisirCommunication(
    key: EspaceMessagesMetier.cleChoisir,
    titre: t.com.messages.choisirTitre,
    phrase: t.com.messages.choisir,
  );

  /// BANDE-SUITE : l'encart bas laisse au corps par `PageShell` (la barre
  /// flottante) ; nul quand un fil est ouvert ou hors de la barre.
  static EdgeInsets _encartBas(BuildContext context) =>
      EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom);

  /// L'etat de la liste quand elle n'a pas de contenu a montrer.
  Widget _etatListe(bool horsLigne) {
    final m = t.com.messages;
    if (_liste.isLoading) {
      return SingleChildScrollView(
        padding: _encartBas(context),
        child: const VueEtatCommunication(etat: EtatCommunication.chargement),
      );
    }
    if (_liste.hasError) {
      return SingleChildScrollView(
        padding: _encartBas(context),
        child: VueEtatCommunication.depuisErreur(
          _liste.error!,
          horsLigne: horsLigne,
          onReessayer: _chargerListe,
        ),
      );
    }
    return SingleChildScrollView(
      padding: _encartBas(context),
      child: VueEtatCommunication(
        etat: EtatCommunication.vide,
        titreVide: m.vide,
        phraseVide: m.videDetail,
      ),
    );
  }

  /// La colonne du fil demande : chargement, erreur, inaccessible ou fil.
  Widget _vueFil(String filId, bool horsLigne) {
    // Plein ecran : un etat sans fil garde le retour (jamais une page sans
    // sortie).
    Widget etat(Widget contenu) => widget.pleinEcran
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              BarreRetourConversation(onRetour: widget.onRetourFil),
              Expanded(child: SingleChildScrollView(child: contenu)),
            ],
          )
        : SingleChildScrollView(child: contenu);
    if (_fil.isLoading) {
      return etat(
        const VueEtatCommunication(etat: EtatCommunication.chargement),
      );
    }
    if (_fil.hasError) {
      return etat(
        VueEtatCommunication.depuisErreur(
          _fil.error!,
          horsLigne: horsLigne,
          onReessayer: () => _chargerFil(filId),
        ),
      );
    }
    final FilMetier? fil = _fil.value;
    if (fil == null) {
      // Absent ou refuse (paire non autorisee, autre foyer) : rien du fil
      // n'est rendu, ni nom, ni objet, ni message (R-COM-02).
      return etat(
        const VueEtatCommunication(
          etat: EtatCommunication.permissionRefusee,
          dependance: 'COM-BR-01',
        ),
      );
    }
    return FilContextuel(
      key: ValueKey<String>('fil-contextuel-${fil.id}'),
      fil: fil,
      // COM-BR-16 : la capacite globale vient du port neutre du socle ;
      // tant qu'elle n'est pas lue (ou en echec), l'ecriture reste fermee.
      ecritureOuverte:
          ref
              .watch(capacitesCommunicationProvider)
              .value
              ?.peut(CapaciteCommunication.ecrireDansFil) ??
          false,
      onEnvoyer: switch (_port) {
        final PortMessagesMetier port => (String texte, String cle) => _envoyer(
          port,
          fil.id,
          texte,
          cle,
        ),
      },
      // PE-D1 : les messages plus anciens se chargent en remontant, si le port
      // sait lire par pages.
      memoire: _memoireDe(fil),
      onRetour: widget.onRetourFil,
      pleinEcran: widget.pleinEcran,
      images: imagesDuFil(ref, fil.id).source,
      onAimer: imagesDuFil(ref, fil.id).aimer,
      onEnvoyerImage: imagesDuFil(ref, fil.id).envoyer,
      onAnnulerImage: imagesDuFil(ref, fil.id).annuler,

      // COM-FUS : le composer vocal seulement si la capacite `envoyerVocal`
      // est ouverte (COM-BR-16) ; fermee en production, rien n'est rendu.
      onEnvoyerVocal: vocalOuvert(ref)
          ? (EnregistrementVocal v, String cle) => _envoyerVocal(fil.id, v, cle)
          : null,
    );
  }
}
