// L'adaptateur Supabase des Messages metier (COM-BACK-1 ; COM-BR-01,
// COM-BR-02), sur les RPC `com_*` de la migration 20261016090000.
//
// Le serveur decide de tout : les paires autorisees (spec section 3.2), le
// fil absent quand il est refuse (`null`), la capacite d'ecrire. Un refus de
// compte (eleve mineur, compte desactive) ou une RPC pas encore deployee se
// lit comme une capacite indisponible, jamais comme une liste vide inventee.
//
// Non branche par defaut : `portMessagesMetierProvider` reste neutre tant que
// les migrations ne sont pas appliquees et que les libelles ne sont pas
// fournis (voir le rapport COM-BACK-1).

import 'dart:async';
import 'dart:collection';
import 'dart:convert' show base64Decode;
import 'dart:typed_data';

import 'package:flutter/foundation.dart'
    show Listenable, ValueNotifier, visibleForTesting;
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthRetryableFetchException, PostgrestException;

import '../../core/capacites/capacite_indisponible.dart';
import '../../core/communications/communications_supabase.dart';
import '../../core/communications/phrases_images.dart';
import '../../core/communications/trace_envoi_image.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/observabilite/journal_dev.dart';
import '../../core/theme/app_delais.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/widgets/fil_discussion.dart'
    show EnvoiCoupe, EnvoiNonConfirme, EnvoiRefuse;
import 'fonctions_images_messages.dart';
import 'port_messages_metier.dart';

/// La longueur de l'apercu d'un fil dans la liste.
const int longueurApercuFil = 140;

/// Les types d'objet que le serveur sait porter ; les autres ne sont pas
/// demandes (aucun fil, sans appel).
const Set<TypeObjetLie> _typesServeur = <TypeObjetLie>{
  TypeObjetLie.classe,
  TypeObjetLie.eleve,
  TypeObjetLie.dossier,
  TypeObjetLie.remplacement,
  TypeObjetLie.profilPaiement,
  TypeObjetLie.candidature,
};

/// PERF-C : la reponse brute d'une lecture de la liste des fils, et la
/// fonction qui l'a rendue (le resume par pages, ou l'ancienne liste entiere).
class _ListeBrute {
  const _ListeBrute(this.brut, {required this.resume});

  final Object? brut;

  /// Vrai : rendue par `com_lister_fils_resume` (une page de
  /// [PortPagesFils.taillePage] au plus).
  final bool resume;
}

/// Les Messages metier servis par Supabase.
class MessagesMetierSupabase
    implements
        PortMessagesMetier,
        PortPagesFil,
        PortPagesFils,
        LectureNonLus,
        OctetsImagesMessages {
  /// Cree l'adaptateur sur un appel RPC (le client de l'application, par
  /// [appelRpcSupabase], ou un faux dans les tests).
  MessagesMetierSupabase(
    this._appel, {
    required this.libelles,
    AppelFonction? fonctions,
    http.Client? transport,
    this.sessionOuverte,
    this.utilisateur,
    this.etatImageDuMessage,
    this.lireDepot,
    DateTime Function()? horloge,
  }) : _horloge = horloge ?? DateTime.now,
       // ignore: prefer_initializing_formals
       _fonctions = fonctions,
       _transport = transport ?? http.Client();

  /// PE-D1 (relecture adverse 2) : vrai tant que la personne a une session,
  /// lu a l'echec d'un envoi ; `null` : inconnu (tests, faux). Sans session,
  /// le client appelle en anonyme et le serveur repond 42501 : ce n'est pas
  /// une conversation fermee, la personne doit se reconnecter.
  final bool Function()? sessionOuverte;

  /// C3 PHOTOS DU CHAT (revue) : l'identifiant du compte connecte, lu a chaque
  /// lecture d'image ; un autre compte (ou aucun) fait oublier toutes les
  /// images gardees. `null` : un seul compte (tests, faux).
  final String? Function()? utilisateur;

  /// C3 (revue du 04/12, point 4) : l'etat de l'image d'un message, relu
  /// quand le serveur repond `deja_une_image` a un nouvel essai ; `null` :
  /// aucune relecture (tests, faux).
  final EtatImageDuMessage? etatImageDuMessage;

  /// Relecture adverse du 04/12, point 1 : l'etat et la date de creation
  /// d'une image (`etat`, `cree_le`) ; `null` : inconnus (l'abandon n'est
  /// jamais declare, et l'issue d'un « Supprimer » refuse ne se relit pas).
  final LireDepotImage? lireDepot;
  String? _compte;
  bool _compteLu = false;

  final AppelRpc _appel;

  /// L'heure des jonctions et du repli des non-lus (remplacee dans les tests).
  final DateTime Function() _horloge;

  /// IMAGES-MESSAGERIE : les fonctions Edge ; `null` : aucune image.
  final AppelFonction? _fonctions;
  final http.Client _transport;

  /// Les miniatures lues, par fil (au plus [_filsGardes]) : UNE demande par
  /// fil ouvert, renouvelee seulement a l'expiration (1 h).
  final Map<String, Future<Map<String, AdresseImage>>> _miniatures =
      <String, Future<Map<String, AdresseImage>>>{};
  static const int _filsGardes = 6;

  /// C3 PHOTOS DU CHAT : les octets deja lus par le serveur, par image
  /// (`m:` miniature, `c:` complete), gardes pour la session : une bulle qui
  /// revient a l'ecran ne redemande rien. Miniatures dans un budget de
  /// [_miniaturesBudgetOctets], au plus [_completesGardees] images completes.
  final Map<String, Future<AdresseImage?>> _octets =
      <String, Future<AdresseImage?>>{};

  /// Les memes, une fois lus (l'apercu les reprend sans attendre).
  final Map<String, AdresseImage> _octetsLus = <String, AdresseImage>{};

  /// Change a chaque image gardee : une bulle en echec la reprend.
  final ValueNotifier<int> _arrivees = ValueNotifier<int>(0);

  @override
  Listenable get octetsArrives => _arrivees;

  /// Les lectures que le serveur a rendues VIDES (image qu'il n'a pas), et
  /// quand. Un echec (reseau, delai) n'y entre jamais.
  final Map<String, DateTime> _vides = <String, DateTime>{};

  /// Les adresses signees donnees au navigateur (`m:id`, `c:id`), pour la
  /// lecture d'essai du navigateur avant le premier secours.
  final Map<String, String> _adressesDonnees = <String, String>{};
  Future<String?>? _diag;
  String? _diagLu;

  /// 24 Mo de miniatures (100 Ko au plus, 15 a 30 Ko d'ordinaire : de 240 a
  /// plus de 800 bulles) : un fil de 200 photos parcouru deux fois, apres le
  /// demontage de ses bulles par la liste, ne redemande rien au serveur.
  static const int _miniaturesBudgetOctets = 24 * 1024 * 1024;
  static const int _completesGardees = 3;

  /// Au plus deux images completes (2 Mo) lues en meme temps par le serveur.
  static const int _completesParalleles = 2;
  int _completesEnVol = 0;
  final Queue<Completer<void>> _fileCompletes = Queue<Completer<void>>();

  /// Revue finale du 04/12, point 4 : les lectures d'images completes qui
  /// attendent leur tour, par cle, avec le nombre de bulles qui les attendent.
  final Map<String, _TourComplet> _toursEnFile = <String, _TourComplet>{};

  /// Relecture adverse du 04/12, point 3 : la vraie fin d'un appel d'image
  /// complete coupe a sa borne, par cle ; sa place reste prise jusque-la.
  final Map<String, Future<void>> _finsTardives = <String, Future<void>>{};

  /// Change a chaque oubli (autre compte) : un lot d'avant ne se relance pas.
  int _generationCompte = 0;

  /// Les miniatures en attente d'un appel groupe, par fil.
  final Map<String, _LotOctets> _lots = <String, _LotOctets>{};

  /// Au plus 12 miniatures par appel (borne du serveur, `SECOURS_MINIATURES_MAX`).
  static const int secoursMiniaturesMax = 12;

  /// Les mots composes a partir des donnees du serveur.
  final LibellesCommunication libelles;

  static const CapaciteIndisponible _lecture = CapaciteIndisponible(
    'COM-BR-01',
  );

  /// Monte a chaque ecriture (lu, envoi, ouverture) : une lecture de la liste
  /// partie avant ne sert jamais un appel arrive apres.
  int _generation = 0;
  Future<Object?>? _listeEnCours;
  int _listeGeneration = -1;
  DateTime _listeDepart = DateTime.fromMillisecondsSinceEpoch(0);

  /// `com_lister_fils` est le plus couteux des appels de la messagerie
  /// (15/11/2026, 85 % du temps de base) : les appels simultanes d'un meme
  /// signal rejoignent la lecture en cours, au lieu d'en lancer chacun une.
  ///
  /// PERSONNES-PERF (20/11/2026) : jamais deux lectures qui se chevauchent.
  /// Un appel qui arrive pendant une lecture partie depuis plus de
  /// [AppDelais.jonctionListeFils] (ou avant une ecriture d'ici) ne lance pas
  /// une seconde lecture en parallele : il attend la fin de celle-ci, puis UNE
  /// lecture suivante, partagee par tous les appels arrives entre-temps. Une
  /// lecture partie avant un changement n'en sert donc jamais un appel arrive
  /// apres lui, et cet adaptateur n'a jamais deux lectures de `com_lister_fils`
  /// en meme temps (une par fonction de lecture : la liste et les non-lus ont
  /// chacune leur file).
  ///
  /// Relecture du 21/11 (B1) : une lecture qui ne revient pas dans
  /// [AppDelais.lectureMessagesMax] est abandonnee (erreur de delai) ; sa place
  /// se libere et la demande suivante relance.
  Future<Object?>? _listeSuivante;

  Future<Object?> _listerFils() {
    final DateTime maintenant = _horloge();
    final Future<Object?>? enCours = _listeEnCours;
    if (enCours == null) return _lancerListe();
    if (_listeGeneration == _generation &&
        maintenant.difference(_listeDepart) < AppDelais.jonctionListeFils) {
      return enCours;
    }
    return _listeSuivante ??= enCours
        .then<void>((Object? _) {}, onError: (Object _) {})
        .then((void _) {
          _listeSuivante = null;
          return _lancerListe();
        });
  }

  /// PERF-C (29/11/2026) : vrai quand le serveur ne connait pas
  /// `com_lister_fils_resume` (migration 20261210199500 pas installee, base
  /// de test plus ancienne) : la liste se lit d'un bloc par `com_lister_fils`,
  /// comme avant. Pas garde toute la session : retente apres
  /// [AppDelais.reessaiNonLus], comme les non-lus.
  bool _sansResume = false;
  DateTime _sansResumeDepuis = DateTime.fromMillisecondsSinceEpoch(0);

  /// La premiere page de la liste : `com_lister_fils_resume` (50 fils, chacun
  /// avec son seul dernier message, le seul que lit [resumeFilJson]), sinon
  /// l'ancienne liste entiere.
  Future<_ListeBrute> _lireListeBrute() async {
    if (_sansResume &&
        _horloge().difference(_sansResumeDepuis) >= AppDelais.reessaiNonLus) {
      _sansResume = false;
    }
    if (!_sansResume) {
      try {
        return _ListeBrute(
          await _appel('com_lister_fils_resume', <String, dynamic>{
            'p_limite': PortPagesFils.taillePage,
          }),
          resume: true,
        );
      } on PostgrestException catch (e) {
        if (e.code != 'PGRST202' && e.code != '42883') rethrow;
        _sansResume = true;
        _sansResumeDepuis = _horloge();
      }
    }
    return _ListeBrute(
      await _appel('com_lister_fils', const <String, dynamic>{}),
      resume: false,
    );
  }

  Future<Object?> _lancerListe() {
    final int generation = _generation;
    final Future<Object?> lecture = _lireListeBrute().timeout(
      AppDelais.lectureMessagesMax,
    );
    _listeEnCours = lecture;
    _listeGeneration = generation;
    _listeDepart = _horloge();
    unawaited(
      lecture.then<void>((Object? _) {}, onError: (Object _) {}).whenComplete(
        () {
          if (identical(_listeEnCours, lecture)) _listeEnCours = null;
        },
      ),
    );
    return lecture;
  }

  /// PERSONNES-PERF : vrai quand le serveur ne connait pas encore
  /// `com_non_lus_par_objet` (migration 20261130968000 pas installee) : les
  /// non-lus se tirent de `com_lister_fils`, comme avant, sans erreur visible.
  ///
  /// Relecture du 21/11 (M2) : ce repli n'est pas garde toute la session ;
  /// apres [AppDelais.reessaiNonLus], la lecture legere est retentee.
  bool _sansNonLus = false;
  DateTime _sansNonLusDepuis = DateTime.fromMillisecondsSinceEpoch(0);
  Future<List<NonLusFil>>? _nonLusEnCours;
  Future<List<NonLusFil>>? _nonLusSuivante;
  int _nonLusGeneration = -1;
  DateTime _nonLusDepart = DateTime.fromMillisecondsSinceEpoch(0);

  /// Les non-lus seuls (quelques centaines d'octets au lieu de toute la
  /// messagerie), aux memes droits que [fils] ; les memes regles de jonction
  /// que [_listerFils] (generation comprise : une demande qui suit un
  /// « lu » ne rejoint jamais une lecture partie avant lui), et le meme delai.
  @override
  Future<List<NonLusFil>> nonLus() {
    if (_sansNonLus &&
        _horloge().difference(_sansNonLusDepuis) >= AppDelais.reessaiNonLus) {
      _sansNonLus = false;
    }
    if (_sansNonLus) return fils().then(nonLusDepuisFils);
    final Future<List<NonLusFil>>? enCours = _nonLusEnCours;
    if (enCours == null) return _lancerNonLus();
    if (_nonLusGeneration == _generation &&
        _horloge().difference(_nonLusDepart) < AppDelais.jonctionListeFils) {
      return enCours;
    }
    return _nonLusSuivante ??= enCours
        .then<void>((List<NonLusFil> _) {}, onError: (Object _) {})
        .then((void _) {
          _nonLusSuivante = null;
          return _lancerNonLus();
        });
  }

  Future<List<NonLusFil>> _lancerNonLus() {
    _nonLusDepart = _horloge();
    _nonLusGeneration = _generation;
    final Future<List<NonLusFil>> lecture = _lireNonLus().timeout(
      AppDelais.lectureMessagesMax,
    );
    _nonLusEnCours = lecture;
    unawaited(
      lecture
          .then<void>((List<NonLusFil> _) {}, onError: (Object _) {})
          .whenComplete(() {
            if (identical(_nonLusEnCours, lecture)) _nonLusEnCours = null;
          }),
    );
    return lecture;
  }

  Future<List<NonLusFil>> _lireNonLus() async {
    final Object? brut;
    try {
      brut = await _appel('com_non_lus_par_objet', const <String, dynamic>{});
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202' || e.code == '42883') {
        _sansNonLus = true;
        _sansNonLusDepuis = _horloge();
        return nonLusDepuisFils(await fils());
      }
      if (estRefusOuAbsence(e)) throw _lecture;
      rethrow;
    }
    return <NonLusFil>[
      for (final Map<String, dynamic> l in listeJson(brut))
        if (_nonLu(l) case final NonLusFil n) n,
    ];
  }

  /// Une ligne de `com_non_lus_par_objet`, ou `null` si elle est illisible ou
  /// hors des fils metier (comme [fils], qui ne rend que ceux-la).
  static NonLusFil? _nonLu(Map<String, dynamic> l) {
    final String? fil = texteOptionnel(l, 'fil');
    final String? objet = texteOptionnel(l, 'objet');
    final Object? n = l['non_lus'];
    final TypeObjetLie type = TypeObjetLie.depuis(texteOptionnel(l, 'type'));
    if (fil == null || objet == null || n is! int || n <= 0) return null;
    if (!typesObjetsFilMetier.contains(type)) return null;
    return NonLusFil(filId: fil, type: type, objetId: objet, nonLus: n);
  }

  Future<Object?> _lire(String fonction, Map<String, dynamic> p) async {
    final bool liste = fonction == 'com_lister_fils';
    if (!liste) _generation += 1;
    try {
      return await (liste ? _listerFils() : _appel(fonction, p));
    } on Object catch (e) {
      if (estRefusOuAbsence(e)) throw _lecture;
      rethrow;
    } finally {
      if (!liste) _generation += 1;
    }
  }

  Future<FilMetier?> _filOuNull(String fonction, Map<String, dynamic> p) async {
    try {
      final Object? v = await _lire(fonction, p);
      return v == null ? null : filMetierJson(objetJson(v), libelles);
    } on CapaciteIndisponible {
      return null;
    }
  }

  /// PERF-C : la premiere page de la liste (les 50 fils a l'activite la plus
  /// recente ; toute la liste avec un serveur d'avant).
  @override
  Future<List<ResumeFil>> fils() async => (await pageFils()).fils;

  @override
  Future<PageFils> pageFils({CurseurFils? apres}) async {
    if (apres == null) {
      final Object? v = await _lire(
        'com_lister_fils',
        const <String, dynamic>{},
      );
      return _page(v is _ListeBrute ? v : _ListeBrute(v, resume: false));
    }
    if (_sansResume || !estUuid(apres.id)) {
      return PageFils(fils: const <ResumeFil>[]);
    }
    final Object? brut;
    try {
      brut = await _appel('com_lister_fils_resume', <String, dynamic>{
        'p_limite': PortPagesFils.taillePage,
        'p_avant_activite': apres.activite,
        'p_avant_id': apres.id,
      }).timeout(AppDelais.lectureMessagesMax);
    } on Object catch (e) {
      if (estRefusOuAbsence(e)) throw _lecture;
      rethrow;
    }
    return _page(_ListeBrute(brut, resume: true));
  }

  /// Les fils metier d'une reponse, et le curseur de la page suivante quand
  /// la page est pleine (le serveur ne s'arrete qu'a la limite ou au bout).
  PageFils _page(_ListeBrute b) {
    final List<Map<String, dynamic>> lignes = listeJson(b.brut);
    CurseurFils? suivante;
    if (b.resume && lignes.length >= PortPagesFils.taillePage) {
      final Map<String, dynamic> dernier = lignes.last;
      final String? activite =
          texteOptionnel(dernier, 'dernier_message_le') ??
          texteOptionnel(dernier, 'cree_le');
      final String? id = texteOptionnel(dernier, 'id');
      if (activite != null && id != null) {
        suivante = CurseurFils(activite: activite, id: id);
      }
    }
    return PageFils(
      fils: <ResumeFil>[
        for (final Map<String, dynamic> l in lignes)
          if (_resume(l) case final ResumeFil r when estFilMetier(r)) r,
      ],
      suivante: suivante,
    );
  }

  ResumeFil? _resume(Map<String, dynamic> l) {
    try {
      return resumeFilJson(l, libelles);
    } on FormatException {
      return null;
    }
  }

  /// PE-D1 : vrai quand le serveur ne connait pas encore `com_lire_fil_page`
  /// (migration 20261130960000 pas installee) : le fil se lit d'un bloc, par
  /// `com_lire_fil`, comme avant.
  bool _sansPages = false;

  @override
  Future<FilMetier?> fil(String filId) async {
    if (!estUuid(filId)) return null;
    if (!_sansPages) {
      try {
        return await _filOuNullSansRepli('com_lire_fil_page', <String, dynamic>{
          'p_fil_id': filId,
          'p_limite': PortPagesFil.taillePage,
        });
      } on _FonctionAbsente {
        _sansPages = true;
      }
    }
    return _filOuNull('com_lire_fil', <String, dynamic>{'p_fil_id': filId});
  }

  /// Comme [_filOuNull], mais une fonction absente du serveur leve
  /// [_FonctionAbsente] au lieu de passer pour un refus.
  Future<FilMetier?> _filOuNullSansRepli(
    String fonction,
    Map<String, dynamic> p,
  ) async {
    final Object? v;
    _generation += 1;
    try {
      v = await _appel(fonction, p);
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202' || e.code == '42883') {
        throw const _FonctionAbsente();
      }
      if (estRefusOuAbsence(e)) return null;
      rethrow;
    } finally {
      _generation += 1;
    }
    return v == null ? null : filMetierJson(objetJson(v), libelles);
  }

  @override
  Future<PageMessagesFil> messagesAvant(
    String filId,
    String avantId, {
    int limite = PortPagesFil.taillePage,
  }) async {
    if (!estUuid(filId) || !estUuid(avantId) || _sansPages) {
      return PageMessagesFil(
        messages: const <MessageCommunication>[],
        plusAnciens: false,
      );
    }
    final FilMetier? page = await _filOuNullSansRepli(
      'com_lire_fil_page',
      <String, dynamic>{
        'p_fil_id': filId,
        'p_avant': avantId,
        'p_limite': limite,
      },
    );
    return PageMessagesFil(
      messages: page?.messages ?? const <MessageCommunication>[],
      plusAnciens: page?.plusAnciens ?? false,
    );
  }

  @override
  Future<FilMetier?> filPourObjet(TypeObjetLie type, String objetId) async {
    if (!_typesServeur.contains(type) || !estUuid(objetId)) return null;
    return _filOuNull('com_fil_pour_objet', <String, dynamic>{
      'p_type': type.name,
      'p_objet_id': objetId,
    });
  }

  @override
  Future<FilMetier?> ouvrirConversation(
    ConversationPossible conversation,
  ) async {
    final ObjetLie objet = conversation.objet;
    if (!_typesServeur.contains(objet.type) || !estUuid(objet.id)) {
      return null;
    }
    return _filOuNull('com_ouvrir_conversation', <String, dynamic>{
      'p_type': objet.type.name,
      'p_objet_id': objet.id,
      'p_interlocuteur': conversation.interlocuteur.id,
    });
  }

  @override
  Future<List<ConversationPossible>> conversationsPourObjet(
    TypeObjetLie type,
    String objetId,
  ) async {
    if (!_typesServeur.contains(type) || !estUuid(objetId)) {
      return const <ConversationPossible>[];
    }
    final List<Map<String, dynamic>> lignes = listeJson(
      await _lire('com_conversations_pour_objet', <String, dynamic>{
        'p_type': type.name,
        'p_objet_id': objetId,
      }),
    );
    return List<ConversationPossible>.unmodifiable(<ConversationPossible>[
      for (final Map<String, dynamic> l in lignes)
        ConversationPossible(
          interlocuteur: participantJson(
            objetJson(l['interlocuteur']),
            libelles,
            candidat: type == TypeObjetLie.candidature,
          ),
          objet: objetLieJson(objetJson(l['objet']), libelles),
          nature: switch (l['nature']) {
            'famille' => NatureInterlocuteur.famille,
            'administration' => NatureInterlocuteur.administration,
            _ => NatureInterlocuteur.personne,
          },
          filId: texteOptionnel(l, 'fil_id'),
          attention: _attention(l['non_lus']),
        ),
    ]);
  }

  @override
  Future<void> marquerLu(String filId) async {
    if (!estUuid(filId)) throw ArgumentError.value(filId, 'filId');
    await _lire('com_marquer_lu', <String, dynamic>{'p_fil_id': filId});
  }

  @override
  Future<void> envoyer(
    String filId,
    String texte,
    String cleIdempotence,
  ) async {
    await _poster(filId, texte, cleIdempotence);
  }

  /// Poste le message ; rend son identifiant.
  Future<String> _poster(String filId, String texte, String cle) async {
    final String message = texte.trim();
    if (message.isEmpty) throw ArgumentError.value(texte, 'texte');
    if (!estUuid(filId)) throw ArgumentError.value(filId, 'filId');
    // Un refus d'envoi reste un echec (« non confirme ») : il n'est pas
    // converti en capacite indisponible.
    final Object? reponse;
    _generation += 1;
    try {
      // PE-D1 : un envoi qui ne repond pas finit en coupure (reessayee sous
      // la meme cle), jamais en attente sans fin.
      reponse = await _appel('com_envoyer_message', <String, dynamic>{
        'p_fil_id': filId,
        'p_texte': message,
        'p_cle_idempotence': cleServeur(cle),
      }).timeout(AppDelais.requeteMax);
    } on Object catch (e) {
      // PE-D1 : un refus du serveur se dit par sa vraie phrase et n'est jamais
      // reessaye ; une coupure en route est reessayee seule par le fil, sous
      // la meme cle (jamais deux messages).
      // Session finie (deconnexion ailleurs, jeton qui ne se renouvelle
      // plus) : un echec ordinaire, brouillon garde et « Reessayer », avec la
      // phrase qui demande de se reconnecter, jamais « conversation fermee ».
      final bool Function()? session = sessionOuverte;
      if (session != null && !session()) {
        throw EnvoiNonConfirme(t.commun.etats.sessionExpiree.phrase);
      }
      final Exception? classe = echecEnvoiMessage(e);
      if (classe == null) rethrow;
      throw classe;
    } finally {
      _generation += 1;
    }
    return texteJson(objetJson(reponse), 'id');
  }

  @override
  Future<void> envoyerImage(
    String filId,
    String texte,
    String cleIdempotence,
    ImagePrete image, {
    ProgressionImage? progression,
  }) async {
    final AppelFonction? fonctions = _fonctions;
    if (fonctions == null) throw const CapaciteIndisponible('COM-BR-02');
    final Stopwatch total = Stopwatch()..start();
    final Stopwatch etape = Stopwatch()..start();
    void temps(String nom) {
      // Mesure du temps de l'envoi (IMAGES-CORRECTIF, B) : lue dans la console.
      journalDev(
        '[images-temps] $nom : ${etape.elapsedMilliseconds} ms '
        '(cumul ${total.elapsedMilliseconds} ms)',
      );
      etape
        ..reset()
        ..start();
    }

    // C3 (revue) : chaque etape laisse une trace (nom et classe d'erreur).
    EtapeEnvoiImage enCours = EtapeEnvoiImage.message;
    void marquer(EtapeEnvoiImage e) {
      enCours = e;
      debutEtapeEnvoiImage(e);
    }

    try {
      marquer(EtapeEnvoiImage.message);
      await _envoyerImageParEtapes(
        fonctions,
        filId,
        texte,
        cleIdempotence,
        image,
        progression,
        temps,
        marquer,
      );
      finEnvoiImage();
    } on Object catch (e) {
      echecEtapeEnvoiImage(enCours, e);
      // C3 (revue du 04/12) : une etape figee est arretee a sa borne ; la
      // bulle dit qu'il est possible que l'image ne soit pas arrivee, et
      // propose « Reessayer ».
      if (e is TimeoutException) throw const EchecImage(RefusImage.reseau);
      rethrow;
    }
  }

  Future<void> _envoyerImageParEtapes(
    AppelFonction fonctions,
    String filId,
    String texte,
    String cleIdempotence,
    ImagePrete image,
    ProgressionImage? progression,
    void Function(String) temps,
    void Function(EtapeEnvoiImage) etape,
  ) async {
    final String messageId = await _poster(filId, texte, cleIdempotence);
    temps('message cree');
    progression?.messageCree(messageId);
    progression?.call(0.05);
    // C3 (revue du 04/12) : chaque etape a sa borne ; au-dela, l'envoi
    // s'arrete et la trace dit ou ([TimeoutException], puis « Reessayer »).
    etape(EtapeEnvoiImage.demandeDepot);
    final Map<String, dynamic> depot;
    try {
      depot = await fonctions('message-image-depot', <String, dynamic>{
        'action': 'demander',
        'message_id': messageId,
        'image': <String, dynamic>{
          'mime': image.mime,
          'octets': image.octets.length,
          'largeur': image.largeur,
          'hauteur': image.hauteur,
          if (image.couleurMoyenne != null)
            'couleur_moyenne': image.couleurMoyenne,
        },
        'miniature': <String, dynamic>{
          'mime': image.mimeMiniature,
          'octets': image.miniature.length,
        },
      }).timeout(AppDelais.requeteMax);
    } on EchecImage catch (e) {
      // C3 (revue du 04/12, point 4) : un nouvel essai du MEME message (meme
      // cle) que le serveur refuse par `deja_une_image` : si l'image de ce
      // message est confirmee, elle est arrivee (la confirmation avait
      // abouti, sa reponse s'etait perdue). Elle est montree envoyee, jamais
      // renvoyee.
      if (e.refus != RefusImage.dejaUneImage ||
          !await _imageConfirmee(messageId)) {
        rethrow;
      }
      temps('image deja confirmee');
      progression?.call(1);
      unawaited(_miniatures.remove(filId));
      return;
    }
    temps('demande du depot');
    final String imageId = texteJson(depot, 'image_id');
    progression?.depotCree(imageId);
    progression?.call(0.1);
    etape(EtapeEnvoiImage.depotImage);
    await _deposer(
      cleIdempotence,
      objetJson(depot['image']),
      image.octets,
      AppDelais.depotImageMax,
    );
    temps('PUT image (${image.octets.length} o)');
    progression?.call(0.85);
    etape(EtapeEnvoiImage.depotMiniature);
    await _deposer(
      cleIdempotence,
      objetJson(depot['miniature']),
      image.miniature,
      AppDelais.requeteMax,
    );
    temps('PUT miniature (${image.miniature.length} o)');
    progression?.call(0.95);
    etape(EtapeEnvoiImage.confirmation);
    await fonctions('message-image-depot', <String, dynamic>{
      'action': 'confirmer',
      'image_id': imageId,
    }).timeout(AppDelais.requeteMax);
    temps('confirmation');
    progression?.call(1);
    unawaited(_miniatures.remove(filId));
  }

  /// Vrai si l'image du message [messageId] est confirmee (relue, bornee).
  Future<bool> _imageConfirmee(String messageId) async {
    final EtatImageDuMessage? lire = etatImageDuMessage;
    if (lire == null) return false;
    try {
      return await lire(messageId).timeout(AppDelais.requeteMax) == 'confirmee';
    } on Object {
      return false;
    }
  }

  @override
  Future<void> annulerImage(String imageId) async {
    final AppelFonction? fonctions = _fonctions;
    if (fonctions == null || !estUuid(imageId)) return;
    await fonctions('message-image-depot', <String, dynamic>{
      'action': 'annuler',
      'image_id': imageId,
    });
  }

  /// C3 (revue du 04/12, point 5) : les `PUT` encore ouverts, par cle
  /// d'idempotence du message : un nouvel essai attend leur fermeture (jamais
  /// deux envois de 2 Mo pour la meme photo).
  final Map<String, Future<void>> _depotsOuverts = <String, Future<void>>{};

  /// Le `PUT` signe : exactement les en-tetes exiges par le serveur. C3 (revue
  /// du 04/12, point 5) : a [borne], la requete est VRAIMENT interrompue
  /// (`AbortableRequest`), puis [TimeoutException] ; un `PUT` encore ouvert
  /// pour la meme [cle] est attendu avant d'en lancer un autre.
  Future<void> _deposer(
    String cle,
    Map<String, dynamic> cible,
    Uint8List octets,
    Duration borne,
  ) async {
    final Uri url = Uri.parse(texteJson(cible, 'url'));
    final Object? exiges = cible['en_tetes_exiges'];
    if (url.scheme != 'https' || exiges is! Map) {
      throw const EchecImage(RefusImage.depotImpossible);
    }
    for (
      Future<void>? ouvert = _depotsOuverts[cle];
      ouvert != null;
      ouvert = _depotsOuverts[cle]
    ) {
      await ouvert;
    }
    final Completer<void> ferme = Completer<void>();
    _depotsOuverts[cle] = ferme.future;
    final Completer<void> interrompre = Completer<void>();
    bool interrompu = false;
    final Timer minuterie = Timer(borne, () {
      interrompu = true;
      interrompre.complete();
    });
    try {
      await _envoyerPut(url, exiges, octets, interrompre.future);
    } on EchecImage {
      if (interrompu) throw TimeoutException('depot', borne);
      rethrow;
    } finally {
      minuterie.cancel();
      if (identical(_depotsOuverts[cle], ferme.future)) {
        unawaited(_depotsOuverts.remove(cle));
      }
      ferme.complete();
    }
  }

  Future<void> _envoyerPut(
    Uri url,
    Map<Object?, Object?> exiges,
    Uint8List octets,
    Future<void> interrompre,
  ) async {
    final http.StreamedResponse reponse;
    try {
      final http.Request demande =
          http.AbortableRequest('PUT', url, abortTrigger: interrompre)
            ..headers.addAll(<String, String>{
              for (final MapEntry<Object?, Object?> e in exiges.entries)
                if (e.key is String &&
                    e.value is String &&
                    e.key != 'content-length')
                  e.key! as String: e.value! as String,
            })
            ..bodyBytes = octets;
      reponse = await _transport.send(demande);
      await reponse.stream.drain<void>();
    } on Object {
      // Aucune reponse du stockage : l'envoi a coupe, ou l'origine du seau
      // refuse cette adresse.
      throw const EchecImage(RefusImage.envoiStockage);
    }
    if (reponse.statusCode < 200 || reponse.statusCode >= 300) {
      throw const EchecImage(RefusImage.envoiStockage);
    }
  }

  @override
  Future<Map<String, AdresseImage>> urlsMiniatures(
    String filId, {
    bool frais = false,
  }) {
    final AppelFonction? fonctions = _fonctions;
    if (fonctions == null || !estUuid(filId)) {
      return Future<Map<String, AdresseImage>>.value(
        const <String, AdresseImage>{},
      );
    }
    _verifierCompte();
    // IMAGES-CORRECTIF : la liste gardee ne connait pas une image arrivee
    // depuis sa lecture ; [frais] la jette.
    if (frais) _miniatures.remove(filId);
    final Future<Map<String, AdresseImage>>? gardees = _miniatures[filId];
    if (gardees != null) {
      return gardees.then((Map<String, AdresseImage> m) {
        final bool perimees = m.values.any(
          (AdresseImage a) => !a.expireLe.isAfter(DateTime.now()),
        );
        if (!perimees) return m;
        _miniatures.remove(filId);
        return urlsMiniatures(filId);
      });
    }
    while (_miniatures.length >= _filsGardes) {
      _miniatures.remove(_miniatures.keys.first);
    }
    final Future<Map<String, AdresseImage>> demande = _lireAdresses(
      fonctions,
      <String, dynamic>{'fil_id': filId},
    );
    _miniatures[filId] = demande;
    // Un echec ne reste pas en memoire : la prochaine ouverture redemande.
    unawaited(
      demande.then<void>((_) {}, onError: (_) => _miniatures.remove(filId)),
    );
    return demande;
  }

  @override
  Future<AdresseImage?> urlImage(String filId, String imageId) async {
    final AppelFonction? fonctions = _fonctions;
    if (fonctions == null || !estUuid(filId) || !estUuid(imageId)) return null;
    _verifierCompte();
    final Map<String, AdresseImage> lues = await _lireAdresses(
      fonctions,
      <String, dynamic>{'fil_id': filId, 'image_id': imageId},
    );
    return lues[imageId];
  }

  @override
  Future<AdresseImage?> octetsMiniature(String filId, String imageId) {
    final AppelFonction? fonctions = _fonctions;
    if (fonctions == null || !estUuid(filId) || !estUuid(imageId)) {
      return Future<AdresseImage?>.value();
    }
    _verifierCompte();
    final String cle = _cle('m', imageId);
    final Future<AdresseImage?>? garde = _dejaLu(cle);
    if (garde != null) return garde;
    final _LotOctets lot = _lots.putIfAbsent(filId, () {
      final _LotOctets neuf = _LotOctets();
      neuf.minuterie = Timer(
        AppMouvement.regroupementSecoursImages,
        () => _envoyerLot(fonctions, filId, neuf),
      );
      return neuf;
    });
    final Completer<AdresseImage?> attente = Completer<AdresseImage?>();
    lot.attentes[imageId] = attente;
    _garder(cle, attente.future);
    if (lot.attentes.length >= secoursMiniaturesMax) {
      _envoyerLot(fonctions, filId, lot);
    }
    return attente.future;
  }

  @override
  Future<AdresseImage?> octetsImage(String filId, String imageId) {
    final AppelFonction? fonctions = _fonctions;
    if (fonctions == null || !estUuid(filId) || !estUuid(imageId)) {
      return Future<AdresseImage?>.value();
    }
    _verifierCompte();
    final String cle = _cle('c', imageId);
    final Future<AdresseImage?>? garde = _dejaLu(cle);
    if (garde != null) {
      _toursEnFile[cle]?.attentes += 1;
      return garde;
    }
    // C3 (revue du 04/12) : au plus [_completesParalleles] images completes
    // en vol ; les autres attendent leur tour (jamais une rafale de 2 Mo).
    final Future<AdresseImage?> lecture = _aSonTour(
      cle,
      () =>
          _diagnostic(
                _adressesDonnees['c:$imageId'] ??
                    _adressesDonnees['m:$imageId'],
              )
              .then(
                (String? diag) => _lireOctets(fonctions, <String, dynamic>{
                  'fil_id': filId,
                  'octets': true,
                  'image_id': imageId,
                  'diag': ?diag,
                }, 'c'),
              )
              .then(
                (_LuesOctets r) => r.passageres.contains(imageId)
                    ? throw const EchecImage(RefusImage.stockageIndisponible)
                    : r.lues[imageId],
              ),
    );
    _garder(cle, lecture);
    return lecture;
  }

  /// Revue adverse finale du 04/12, point 2 : l'age du depot, calcule par la
  /// base (`message_image_lire_depot` rend `age_s`, depuis le dernier lien
  /// signe). Revue adverse finale 2, point 5 : un depot que la base ne rend
  /// plus (`ImageIntentionIndisponible`) n'est JAMAIS lu comme abandonne sans
  /// relire son etat : confirme entre-temps, l'age est inconnu (`null`, la
  /// photo arrive a la relecture du fil) ; encore en attente (plus d'un jour)
  /// ou deja retire, il est hors delai. Etat illisible, toute autre erreur :
  /// `null`, l'abandon n'est pas declare.
  @override
  Future<Duration?> ageDepotImage(String imageId) async {
    if (!estUuid(imageId)) return null;
    try {
      final Object? r = await _appel(
        'message_image_lire_depot',
        <String, dynamic>{'p_image_id': imageId},
      ).timeout(AppDelais.requeteMax);
      final Object? age = r is Map ? r['age_s'] : null;
      return age is num && age >= 0 ? Duration(seconds: age.floor()) : null;
    } on PostgrestException catch (e) {
      if (!e.message.contains('ImageIntentionIndisponible')) return null;
      final ({String etat, DateTime? creeLe})? lu = await _lireDepot(imageId);
      return switch (lu?.etat) {
        'en_attente' || 'supprimee' => AppDelais.depotImageAbandonne,
        _ => null,
      };
    } on Object {
      return null;
    }
  }

  Future<({String etat, DateTime? creeLe})?> _lireDepot(String imageId) async {
    final LireDepotImage? lire = lireDepot;
    if (lire == null || !estUuid(imageId)) return null;
    try {
      return await lire(imageId).timeout(AppDelais.requeteMax);
    } on Object {
      return null;
    }
  }

  /// Revue adverse finale 2 du 04/12, point 1 : « Supprimer » pose d'abord
  /// l'intention d'abandon EN BASE (`message_image_poser_abandon`), a tout
  /// age : le message n'est plus rendu a son auteur, a aucune lecture et sur
  /// aucun appareil, le depot ne peut plus etre confirme, et la purge de nuit
  /// retire ses objets une fois son dernier lien expire. La RPC rend l'etat
  /// lu sous le verrou de la ligne : confirmee, l'image s'affiche ; retiree,
  /// le message n'est plus montre. Puis l'abandon par la fonction Edge
  /// (`annuler`) n'est qu'une acceleration : sous 10 minutes il est refuse
  /// (`depot_en_cours`, le fil le relancera a la borne) ; tout autre echec est
  /// sans suite, l'intention etant deja enregistree. Sans la migration
  /// 20261210212000 (fonction absente), seul l'abandon par la fonction Edge
  /// reste, comme avant.
  @override
  Future<IssueAbandon> abandonnerDepotImage(String imageId) async {
    final AppelFonction? fonctions = _fonctions;
    if (fonctions == null || !estUuid(imageId)) {
      throw const EchecImage(RefusImage.demandeInvalide);
    }
    final Object? intention;
    try {
      intention = await _appel('message_image_poser_abandon', <String, dynamic>{
        'p_image_id': imageId,
      }).timeout(AppDelais.requeteMax);
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202' || e.code == '42883') {
        return _annulerParFonction(fonctions, imageId);
      }
      throw EchecImage(_refusIntention(e));
    }
    final Object? etat = intention is Map ? intention['etat'] : null;
    switch (etat) {
      case 'confirmee':
        return IssueAbandon.confirmee;
      case 'supprimee':
        return IssueAbandon.retiree;
      case 'en_attente'
          when intention is Map && intention['abandon_demande'] == true:
        break;
      default:
        throw const EchecImage(RefusImage.depotImpossible);
    }
    try {
      return await _annulerParFonction(fonctions, imageId);
    } on EchecImage catch (e) {
      if (e.refus == RefusImage.depotEnCours) rethrow;
      return IssueAbandon.abandonne;
    } on Object {
      return IssueAbandon.abandonne;
    }
  }

  /// Le refus de `message_image_poser_abandon`, par cause ; jamais
  /// « connexion » pour un refus du serveur.
  static RefusImage _refusIntention(PostgrestException e) {
    final String m = e.message;
    if (m.contains('ImageIntentionIndisponible')) {
      return RefusImage.depotIndisponible;
    }
    if (m.contains('ImageParametresInvalides')) {
      return RefusImage.demandeInvalide;
    }
    if (m.contains('ImageNonAutorise')) return RefusImage.nonAutorise;
    return RefusImage.depotImpossible;
  }

  /// L'abandon par la fonction Edge (`annuler`) : apres 10 minutes, la RPC
  /// d'abandon passe la ligne a « supprimee » sous son verrou, puis les objets
  /// sont retires (revue adverse finale 2, point 3).
  Future<IssueAbandon> _annulerParFonction(
    AppelFonction fonctions,
    String imageId,
  ) async {
    try {
      final Map<String, dynamic> r = await fonctions(
        'message-image-depot',
        <String, dynamic>{'action': 'annuler', 'image_id': imageId},
      ).timeout(AppDelais.requeteMax);
      if (r['annule'] == true) return IssueAbandon.abandonne;
      // Revue adverse finale 3, point 1 : depot de moins de 10 minutes,
      // l'intention est posee en base ; la purge le retire passe la borne.
      if (r['abandon_pose'] == true) return IssueAbandon.abandonne;
      // Le depot n'etait plus en attente au moment de l'abandon.
      return await _issueRelue(
        imageId,
        const EchecImage(RefusImage.depotIndisponible),
      );
    } on EchecImage catch (e) {
      // Verification du 04/12, point 1 : `depot_indisponible` (410) dit un
      // depot qui n'est plus en attente (confirme, retire) ou de plus d'un
      // jour ; l'etat de l'image est relu pour dire ce qu'il est devenu.
      if (e.refus != RefusImage.depotIndisponible) rethrow;
      return _issueRelue(imageId, e);
    }
  }

  /// L'issue d'un abandon refuse, relue sur l'image ; illisible : [echec].
  Future<IssueAbandon> _issueRelue(String imageId, EchecImage echec) async {
    final ({String etat, DateTime? creeLe})? lu = await _lireDepot(imageId);
    return switch (lu?.etat) {
      'confirmee' => IssueAbandon.confirmee,
      // Retiree, ou encore en attente mais de plus d'un jour (seul cas ou la
      // base refuse un depot en attente) : la purge de nuit la retirera.
      'supprimee' || 'en_attente' => IssueAbandon.retiree,
      _ => throw echec,
    };
  }

  @override
  void abandonnerOctetsImage(String filId, String imageId) {
    final String cle = _cle('c', imageId);
    final _TourComplet? tour = _toursEnFile[cle];
    if (tour == null) return;
    tour.attentes -= 1;
    if (tour.attentes > 0) return;
    tour.abandonne = true;
    _toursEnFile.remove(cle);
    _fileCompletes.remove(tour.reveil);
    tour.reveil.complete();
  }

  @override
  AdresseImage? octetsMiniatureGardes(String filId, String imageId) {
    _verifierCompte();
    final AdresseImage? a = _octetsLus[_cle('m', imageId)];
    return a != null && a.expireLe.isAfter(_horloge()) ? a : null;
  }

  @override
  AdresseImage? octetsImageGardes(String filId, String imageId) {
    _verifierCompte();
    final AdresseImage? a = _octetsLus[_cle('c', imageId)];
    return a != null && a.expireLe.isAfter(_horloge()) ? a : null;
  }

  /// C3 (revue) : les images d'un compte ne servent jamais a un autre. Au
  /// changement de compte (ou a la deconnexion), tout ce qui est garde est
  /// oublie, et les lots en attente sont rendus vides.
  void _verifierCompte() {
    final String? u = utilisateur?.call();
    if (_compteLu && u == _compte) return;
    if (_compteLu) _oublierImages();
    _compte = u;
    _compteLu = true;
  }

  void _oublierImages() {
    for (final _LotOctets lot in _lots.values) {
      lot.minuterie?.cancel();
      lot.envoye = true;
      for (final Completer<AdresseImage?> c in lot.attentes.values) {
        if (!c.isCompleted) c.complete();
      }
    }
    _generationCompte += 1;
    _lots.clear();
    _octets.clear();
    _octetsLus.clear();
    _vides.clear();
    _miniatures.clear();
    _adressesDonnees.clear();
    _diag = null;
  }

  /// La cle d'une image gardee, prefixee par le compte.
  String _cle(String sorte, String imageId) =>
      '${_compte ?? '-'}|$sorte:$imageId';

  /// Ce qui est deja garde pour [cle] : une lecture en cours ou lue (encore
  /// valable), ou `null` tout de suite si le serveur a PROUVE qu'il n'avait
  /// rien il y a moins de [AppDelais.secoursVideGarde] ; sinon rien (il faut
  /// demander). Un echec (reseau, delai) n'est jamais retenu.
  Future<AdresseImage?>? _dejaLu(String cle) {
    final DateTime maintenant = _horloge();
    final DateTime? vide = _vides[cle];
    if (vide != null) {
      if (maintenant.difference(vide) < AppDelais.secoursVideGarde) {
        return Future<AdresseImage?>.value();
      }
      _vides.remove(cle);
    }
    final AdresseImage? lu = _octetsLus.remove(cle);
    if (lu != null) {
      if (!lu.expireLe.isAfter(maintenant)) {
        _octets.remove(cle);
        return null;
      }
      // La plus recemment servie passe en fin : elle part la derniere.
      _octetsLus[cle] = lu;
    }
    return _octets[cle];
  }

  /// Garde [lecture] sous [cle]. Un vide prouve par le serveur est retenu deux
  /// minutes ([_vides]) ; un echec ne l'est pas (la prochaine bulle redemande).
  void _garder(String cle, Future<AdresseImage?> lecture) {
    _octets[cle] = lecture;
    unawaited(
      lecture.then<void>(
        (AdresseImage? a) {
          if (!identical(_octets[cle], lecture)) return;
          if (a == null) {
            _octets.remove(cle);
            _vides[cle] = _horloge();
          } else {
            _retenir(cle, a);
          }
        },
        onError: (Object _) {
          if (identical(_octets[cle], lecture)) _octets.remove(cle);
        },
      ),
    );
  }

  /// Retient [a] : les miniatures dans un budget en OCTETS
  /// ([_miniaturesBudgetOctets], plusieurs centaines de bulles : un fil
  /// parcouru deux fois ne redemande rien), les images completes au plus
  /// [_completesGardees]. Les plus anciennement servies partent d'abord.
  void _retenir(String cle, AdresseImage a) {
    _octetsLus
      ..remove(cle)
      ..[cle] = a;
    _arrivees.value += 1;
    final bool complete = cle.contains('|c:');
    final List<String> memes = <String>[
      for (final String k in _octetsLus.keys)
        if (k.contains('|c:') == complete) k,
    ];
    if (complete) {
      for (int i = 0; i < memes.length - _completesGardees; i++) {
        _octetsLus.remove(memes[i]);
        _octets.remove(memes[i]);
      }
      return;
    }
    int total = 0;
    for (final String k in memes) {
      total += _octetsLus[k]?.octets?.length ?? 0;
    }
    for (final String k in memes) {
      if (total <= _miniaturesBudgetOctets) break;
      if (k == cle) continue;
      total -= _octetsLus.remove(k)?.octets?.length ?? 0;
      _octets.remove(k);
    }
  }

  /// Lance [lecture] des qu'une place est libre parmi les
  /// [_completesParalleles] lectures d'images completes. Revue finale du
  /// 04/12, point 4 : tant qu'elle attend, la lecture de [cle] peut etre
  /// abandonnee ([abandonnerOctetsImage]) ; elle ne part alors jamais.
  Future<AdresseImage?> _aSonTour(
    String cle,
    Future<AdresseImage?> Function() lecture,
  ) async {
    while (_completesEnVol >= _completesParalleles) {
      final _TourComplet tour = _TourComplet();
      _toursEnFile[cle] = tour;
      _fileCompletes.add(tour.reveil);
      await tour.reveil.future;
      if (identical(_toursEnFile[cle], tour)) _toursEnFile.remove(cle);
      if (tour.abandonne) throw const EchecImage(RefusImage.reseau);
    }
    // Verification du 04/12, point 4 : la reponse tardive d'une lecture
    // precedente est peut-etre arrivee pendant l'attente ; la relance ne part
    // pas, et la place passe a la suivante.
    final AdresseImage? deja = _octetsLus[cle];
    if (deja != null) {
      if (_completesEnVol < _completesParalleles && _fileCompletes.isNotEmpty) {
        _fileCompletes.removeFirst().complete();
      }
      return deja;
    }
    _completesEnVol += 1;
    try {
      return await lecture();
    } finally {
      void liberer() {
        _completesEnVol -= 1;
        if (_fileCompletes.isNotEmpty) _fileCompletes.removeFirst().complete();
      }

      // Relecture adverse du 04/12, point 3 : apres la borne, l'appel continue
      // (sa reponse sera gardee) ; sa place n'est rendue qu'a sa vraie fin.
      // Verification du 04/12, point 3 : au plus tard
      // [AppDelais.finTardiveMax] apres la borne, meme si l'appel ne finit
      // jamais.
      final Future<void>? fin = _finsTardives.remove(cle);
      if (fin == null) {
        liberer();
      } else {
        unawaited(
          fin
              .timeout(AppDelais.finTardiveMax, onTimeout: () {})
              .whenComplete(liberer),
        );
      }
    }
  }

  void _envoyerLot(AppelFonction fonctions, String filId, _LotOctets lot) {
    if (identical(_lots[filId], lot)) _lots.remove(filId);
    lot.minuterie?.cancel();
    if (lot.envoye) return;
    lot.envoye = true;
    final Map<String, Completer<AdresseImage?>> attentes = lot.attentes;
    final List<String> ids = attentes.keys.toList();
    final int generation = _generationCompte;

    /// Rend ce que [r] dit de chaque attente encore ouverte : ses octets, un
    /// vide prouve, ou (lecture R2 passagere) une erreur que la bulle relira.
    /// [garder] : les passageres restent ouvertes pour la seconde tentative.
    void rendre(_LuesOctets r, {bool garder = false}) {
      attentes.forEach((String id, Completer<AdresseImage?> c) {
        if (c.isCompleted) return;
        if (r.passageres.contains(id)) {
          if (!garder) {
            c.completeError(const EchecImage(RefusImage.stockageIndisponible));
          }
          return;
        }
        c.complete(r.lues[id]);
      });
    }

    void echouer(Object erreur) {
      attentes.forEach((String id, Completer<AdresseImage?> c) {
        if (!c.isCompleted) c.completeError(erreur);
      });
    }

    Future<_LuesOctets> lire(List<String> quels) =>
        _diagnostic(_adressesDonnees['m:${quels.first}']).then(
          (String? diag) => _lireOctets(fonctions, <String, dynamic>{
            'fil_id': filId,
            'octets': true,
            'image_ids': quels,
            'diag': ?diag,
          }, 'm'),
        );

    // C3 (revue du 04/12) : un lot en echec passager (tout le lot, ou les
    // seules images dont la lecture R2 a echoue un instant) est reessaye UNE
    // fois, groupe, apres [AppDelais.reessaiSecoursImages] ; ensuite chaque
    // bulle recoit l'erreur et montre « Reessayer » (jamais N lectures en
    // parallele).
    Future<void> tour() async {
      List<String> encore = ids;
      try {
        final _LuesOctets r = await lire(ids);
        rendre(r, garder: true);
        if (r.passageres.isEmpty) return;
        encore = <String>[
          for (final String id in ids)
            if (r.passageres.contains(id)) id,
        ];
      } on Object catch (erreur) {
        if (!erreurPassagereImage(erreur)) return echouer(erreur);
      }
      await Future<void>.delayed(AppDelais.reessaiSecoursImages);
      if (generation != _generationCompte) {
        return echouer(const EchecImage(RefusImage.reseau));
      }
      try {
        rendre(await lire(encore));
      } on Object catch (erreur) {
        echouer(erreur);
      }
    }

    unawaited(tour());
  }

  /// C3 : ce que le NAVIGATEUR voit en lisant une adresse signee qui n'a pas
  /// peint, une fois par session et par compte, transmis au serveur dans
  /// `diag` : `http:<statut>`, ou la classe d'une erreur sans statut
  /// (`erreur:ClientException` dans un navigateur : refus CORS ou reseau).
  /// Jamais l'adresse.
  Future<String?> _diagnostic(String? url) {
    if (url == null) return Future<String?>.value(_diagLu);
    return _diag ??= _sonder(url).then((String d) => _diagLu = d);
  }

  Future<String> _sonder(String url) async {
    try {
      final http.Response r = await _transport
          .get(Uri.parse(url))
          .timeout(AppDelais.sondeImageNavigateur);
      return 'http:${r.statusCode}';
    } on TimeoutException {
      return 'erreur:Timeout';
    } on http.ClientException {
      return 'erreur:ClientException';
    } on Object {
      return 'erreur:autre';
    }
  }

  /// La borne d'un appel de secours. C3 (revue finale du 04/12, point 2) :
  /// une image complete pese jusqu'a 2,7 Mo en base64, elle a la borne du
  /// depot ([AppDelais.depotImageMax], 90 s) ; les miniatures gardent
  /// [AppDelais.requeteMax].
  @visibleForTesting
  static Duration borneOctets(String sorte) =>
      sorte == 'c' ? AppDelais.depotImageMax : AppDelais.requeteMax;

  /// Un appel de secours : `{ images: [{ id, mime, octets_base64 }] }`, borne
  /// par [borneOctets] (au-dela : [TimeoutException], une panne
  /// passagere). C3 (revue du 04/12, point 3) : `{ id, erreur:
  /// 'lecture_passagere' }` dit une lecture de R2 en echec pour cette image ;
  /// elle va dans `passageres`, jamais dans les vides. C3 (revue finale du
  /// 04/12, point 2) : une reponse arrivee apres la borne n'est pas jetee ;
  /// ses octets vont dans la memoire (meme compte), et une bulle qui ecoute
  /// [octetsArrives] les peint.
  Future<_LuesOctets> _lireOctets(
    AppelFonction fonctions,
    Map<String, dynamic> corps,
    String sorte,
  ) async {
    final Stopwatch chrono = Stopwatch()..start();
    final int generation = _generationCompte;
    final Future<Map<String, dynamic>> appel = fonctions(
      'message-images-lecture',
      corps,
    );
    final Map<String, dynamic> reponse;
    try {
      reponse = await appel.timeout(borneOctets(sorte));
    } on TimeoutException {
      final Future<void> fin = appel.then<void>((Map<String, dynamic> tard) {
        if (generation != _generationCompte) return;
        _analyserOctets(tard, sorte).lues.forEach((String id, AdresseImage a) {
          final String cle = _cle(sorte, id);
          if (_octetsLus.containsKey(cle)) return;
          // Relecture adverse du 04/12, point 3 : le futur d'une relance deja
          // en vol ou en file n'est jamais ecrase ; les octets sont gardes.
          _octets.putIfAbsent(cle, () => Future<AdresseImage?>.value(a));
          _retenir(cle, a);
        });
      }, onError: (Object _) {});
      if (corps['image_id'] case final String id when sorte == 'c') {
        _finsTardives[_cle('c', id)] = fin;
      } else {
        unawaited(fin);
      }
      rethrow;
    }
    final _LuesOctets lu = _analyserOctets(reponse, sorte);
    journalDev(
      '[images-secours] ${lu.lues.length} image(s) lues par le serveur '
      '(${sorte == 'c' ? 'complete' : 'miniatures'}, '
      'diag ${corps['diag'] ?? '-'}, ${lu.passageres.length} passagere(s)) : '
      '${chrono.elapsedMilliseconds} ms',
    );
    return lu;
  }

  /// Lit la reponse d'un appel de secours : les octets rendus, et les images
  /// dont la lecture de R2 a echoue un instant.
  _LuesOctets _analyserOctets(Map<String, dynamic> reponse, String sorte) {
    final DateTime garde = _horloge().add(const Duration(hours: 12));
    final Map<String, AdresseImage> rendues = <String, AdresseImage>{};
    final Set<String> passageres = <String>{};
    for (final Map<String, dynamic> l in listeJson(reponse['images'])) {
      final Object? id = l['id'];
      if (id is String && l['erreur'] == 'lecture_passagere') {
        passageres.add(id);
        continue;
      }
      final Object? b64 = l['octets_base64'];
      if (id is! String || b64 is! String || b64.isEmpty) continue;
      final Uint8List octets;
      try {
        octets = base64Decode(b64);
      } on FormatException {
        continue;
      }
      rendues[id] = AdresseImage(
        url: 'octets:$sorte:$id',
        expireLe: garde,
        octets: octets,
      );
    }
    return (lues: rendues, passageres: passageres);
  }

  Future<Map<String, AdresseImage>> _lireAdresses(
    AppelFonction fonctions,
    Map<String, dynamic> corps,
  ) async {
    final Stopwatch chrono = Stopwatch()..start();
    final Map<String, dynamic> reponse = await fonctions(
      'message-images-lecture',
      corps,
    ).timeout(AppDelais.requeteMax);
    journalDev(
      '[images-temps] lecture des adresses signees '
      '(${corps.containsKey('image_id') ? 'image' : 'miniatures'}) : '
      '${chrono.elapsedMilliseconds} ms',
    );
    final DateTime maintenant = DateTime.now();
    final Map<String, AdresseImage> rendues = <String, AdresseImage>{};
    for (final Map<String, dynamic> l in listeJson(reponse['images'])) {
      final Object? url = l['url'];
      final Object? id = l['id'];
      if (id is! String || url is! String) continue;
      final Object? duree = l['expire_dans_secondes'];
      // Une minute de marge : on renouvelle avant l'expiration reelle.
      final int secondes = (duree is int ? duree : 3600) - 60;
      rendues[id] = AdresseImage(
        url: url,
        expireLe: maintenant.add(Duration(seconds: secondes)),
      );
      _adressesDonnees['${corps.containsKey('image_id') ? 'c' : 'm'}:$id'] =
          url;
    }
    return rendues;
  }

  @override
  Future<EtatCoeur> aimer(String messageId) =>
      _coeur('aimer_message', messageId);

  @override
  Future<EtatCoeur> nePlusAimer(String messageId) =>
      _coeur('ne_plus_aimer_message', messageId);

  Future<EtatCoeur> _coeur(String fonction, String messageId) async {
    if (!estUuid(messageId)) throw ArgumentError.value(messageId, 'messageId');
    final Map<String, dynamic> r = objetJson(
      await _appel(fonction, <String, dynamic>{'p_message': messageId}),
    );
    final Object? n = r['coeurs'];
    return EtatCoeur(
      coeurs: n is int && n > 0 ? n : 0,
      aimeParMoi: r['aime_par_moi'] == true,
    );
  }
}

/// PE-D1 : la fonction n'existe pas encore sur le serveur.
class _FonctionAbsente implements Exception {
  const _FonctionAbsente();
}

/// PE-D1 (MESSAGERIE-FIABLE) : ce que devient une erreur de
/// `com_envoyer_message` pour le fil.
///
/// - un refus CONNU du serveur (`com_envoyer_message` et
///   `com_envoyer_message_interne` ne levent que ceux-la) : [EnvoiRefuse], sa
///   vraie phrase, jamais reessaye ni dit « connexion » : 42501 (plus le droit
///   d'ecrire, conversation fermee), 22023 et 23514 (texte vide ou trop long),
///   53400 (limite du jour d'un candidat) ;
/// - une panne passagere (aucune reponse, delai depasse, passerelle en 5xx,
///   session a renouveler, base surchargee, requete annulee, conflit de
///   verrou, connexion perdue) : [EnvoiCoupe], reessaye par le fil sous la
///   meme cle (jamais deux messages) ;
/// - tout autre code : `null`, l'erreur reste un echec ordinaire, avec
///   « Reessayer » et le brouillon garde (la regle K-59 n'est pas elargie).
///
/// Le classement se fait par TYPE (`is`), jamais par le nom du type : le nom
/// est illisible dans le JavaScript minifie de l'application web.
Exception? echecEnvoiMessage(Object e) {
  if (e is EnvoiRefuse) return e;
  if (e is EnvoiCoupe) return e;
  final m = t.com.messages;
  if (e is PostgrestException) {
    final String code = e.code ?? '';
    switch (code) {
      case '53400':
        return EnvoiRefuse(m.candidature.plafond);
      case '42501':
        return EnvoiRefuse(m.fil.refusFerme);
      case '22023' || '23514':
        return EnvoiRefuse(m.fil.refusTexte);
    }
    return codePassager(code) ? EnvoiCoupe(e) : null;
  }
  if (e is TimeoutException ||
      e is http.ClientException ||
      e is AuthRetryableFetchException) {
    return EnvoiCoupe(e);
  }
  return null;
}

/// PE-D1 : vrai pour un code d'erreur de PostgREST ou de Postgres qui dit une
/// panne passagere, qu'un nouvel essai sous la meme cle peut lever.
bool codePassager(String code) {
  if (code.isEmpty) return true;
  // Un statut HTTP a trois chiffres (passerelle), jamais un SQLSTATE a cinq.
  final int? statut = code.length == 3 ? int.tryParse(code) : null;
  if (statut != null) return statut >= 500 || statut == 408 || statut == 429;
  return const <String>{
        // PostgREST : base injoignable, connexion perdue, delai du pool.
        'PGRST000', 'PGRST001', 'PGRST002', 'PGRST003',
        // Requete annulee (delai), serialisation, verrou mortel, trop de
        // connexions, verrou non obtenu.
        '57014', '40001', '40P01', '53300', '55P03',
      }.contains(code) ||
      // Session a renouveler (jeton expire), connexion perdue (classe 08),
      // arret du serveur (57P01 a 57P03).
      code.startsWith('PGRST3') ||
      code.startsWith('08') ||
      code.startsWith('57P');
}

IndicateurAttention _attention(Object? nonLus) {
  final int n = nonLus is int && nonLus > 0 ? nonLus : 0;
  return n == 0
      ? IndicateurAttention.aucun
      : IndicateurAttention(nonLus: n, niveau: NiveauAttention.aLire);
}

/// Un fil de candidature : son objet est une candidature.
bool _estCandidature(Map<String, dynamic> fil) =>
    TypeObjetLie.depuis(texteOptionnel(objetJson(fil['objet']), 'type')) ==
    TypeObjetLie.candidature;

List<Participant> _parties(
  Map<String, dynamic> fil,
  LibellesCommunication libelles,
) => <Participant>[
  for (final Map<String, dynamic> p in listeJson(fil['parties']))
    participantJson(p, libelles, candidat: _estCandidature(fil)),
];

/// Le resume d'un fil rendu par `com_lister_fils`.
ResumeFil resumeFilJson(
  Map<String, dynamic> fil,
  LibellesCommunication libelles,
) {
  final List<Map<String, dynamic>> messages = listeJson(fil['messages']);
  final String? dernierTexte = messages.isEmpty
      ? null
      : texteOptionnel(messages.last, 'texte');
  // IMAGES-CORRECTIF : une photo sans legende (texte de remplissage) s'apercoit
  // « Photo » ; le serveur ne rend ni une image en attente ni un depot annule.
  final bool photoSeule =
      dernierTexte != null &&
      ImageMessage.depuisJson(messages.last['image']) != null &&
      estTexteImageSeule(dernierTexte);
  final String? dernier = photoSeule ? null : dernierTexte;
  return ResumeFil(
    id: texteJson(fil, 'id'),
    objet: objetLieJson(objetJson(fil['objet']), libelles),
    interlocuteurs: <Participant>[
      for (final Participant p in _parties(fil, libelles))
        if (!p.estSoi) p,
    ],
    apercu: dernier == null || dernier.length <= longueurApercuFil
        ? dernier
        : dernier.substring(0, longueurApercuFil),
    apercuPhoto: photoSeule,
    dernierMessageLe: instantOptionnel(fil, 'dernier_message_le'),
    attention: _attention(fil['non_lus']),
    // NOUVEAU-FILS : un serveur plus ancien ne rend pas la cle (faux).
    nouveau: fil['nouveau'] == true,
  );
}

/// Un fil complet rendu par `com_lire_fil` ou `com_ouvrir_conversation`.
FilMetier filMetierJson(
  Map<String, dynamic> fil,
  LibellesCommunication libelles,
) {
  final ObjetLie objet = objetLieJson(objetJson(fil['objet']), libelles);
  return FilMetier(
    id: texteJson(fil, 'id'),
    contexte: <ElementContexteFil>[
      ElementContexteFil(objet: objet, accessible: fil['accessible'] == true),
    ],
    participants: _parties(fil, libelles),
    messages: <MessageCommunication>[
      for (final Map<String, dynamic> m in listeJson(fil['messages']))
        MessageCommunication(
          id: texteJson(m, 'id'),
          auteur: participantJson(
            objetJson(m['auteur']),
            libelles,
            candidat: _estCandidature(fil),
          ),
          texte: texteJson(m, 'texte'),
          envoyeLe: instantJson(m, 'envoye_le'),
          image: ImageMessage.depuisJson(m['image']),
          coeurs: m['coeurs'] is int && (m['coeurs'] as int) > 0
              ? m['coeurs'] as int
              : 0,
          aimeParMoi: m['aime_par_moi'] == true,
          // PE-D1 : rendue par `com_lire_fil_page`, pour mes messages seuls.
          cleIdempotence: texteOptionnel(m, 'cle_idempotence'),
        ),
    ],
    attention: _attention(fil['non_lus']),
    capacites: <CapaciteFil>{
      if (fil['peut_ecrire'] == true) CapaciteFil.ecrire,
    },
    luParAutresLe: instantOptionnel(fil, 'lu_par_autres_le'),
    plusAnciens: fil['plus_anciens'] == true,
  );
}

/// C3 PHOTOS DU CHAT : les miniatures d'un fil en attente d'un appel groupe.
/// Ce qu'un appel de secours rend : les images lues, et celles dont la
/// lecture de R2 a echoue un instant (C3, revue du 04/12, point 3).
typedef _LuesOctets = ({
  Map<String, AdresseImage> lues,
  Set<String> passageres,
});

class _LotOctets {
  final Map<String, Completer<AdresseImage?>> attentes =
      <String, Completer<AdresseImage?>>{};
  Timer? minuterie;
  bool envoye = false;
}

/// Revue finale du 04/12, point 4 : une lecture d'image complete qui attend
/// son tour.
class _TourComplet {
  /// Reveillee quand une place se libere, ou a l'abandon.
  final Completer<void> reveil = Completer<void>();

  /// Les bulles qui attendent cette image.
  int attentes = 1;

  /// Vrai : plus personne ne l'attend, elle ne part pas.
  bool abandonne = false;
}
