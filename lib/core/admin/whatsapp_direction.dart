// Une seule lecture, `whatsapp_fiche_direction` (migration 20261214500000) : le
// numero, et ce qui est ecrit sur l'objet (qui l'a demande ou ajoute, et
// quand), et ce que le serveur permet (`peutDemander`, `peutAjouter`, ou la
// raison pour laquelle aucun geste ne peut aboutir). L'adaptateur lit, il ne
// calcule rien : direction active seulement, rien sous masquage d'identite,
// lecture journalisee cote serveur.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../auth/agent_utilisateur.dart';
import '../fichiers/ouvrir_onglet.dart';
import '../gestion_eleves/reponse_geste.dart';
import '../magasin/appareil_magasin_natif.dart'
    if (dart.library.js_interop) '../magasin/appareil_magasin_web.dart';
import '../recrutement/ouvreur_lien.dart' show copierLien;

/// Ce que la direction lit : le numero d'une demande d'admission, ou celui du
/// titulaire du foyer d'un eleve.
typedef CibleWhatsapp = ({String? candidatureId, String? profilId});

/// Un geste ecrit sur l'objet : qui, et quand.
typedef FaitWhatsapp = ({String par, DateTime? le});

/// Pourquoi aucun geste ne peut aboutir sur ce numero.
enum RaisonWhatsapp {
  /// Aucune demande d'admission : le numero n'a pas de place ou s'ecrire.
  sansDemandeAdmission,

  /// La demande existe, mais la personne n'a pas encore de compte famille :
  /// on ne peut ni la prevenir ni ranger le numero sous son foyer.
  sansFamille,
}

/// La fiche du numero, telle que le serveur la rend.
class FicheWhatsapp {
  /// Cree la fiche.
  const FicheWhatsapp({
    this.masque = false,
    this.candidatureId,
    this.numero,
    this.raison,
    this.demande,
    this.demandeAujourdhui = false,
    this.ajout,
    this.ajoutParLaFamille = false,
    this.peutDemander = false,
    this.peutAjouter = false,
  });

  /// Lit la reponse de `whatsapp_fiche_direction`.
  factory FicheWhatsapp.depuisJson(Object? json) {
    if (json is! Map) {
      throw const FormatException('fiche WhatsApp illisible');
    }
    FaitWhatsapp? fait(Object? v) {
      if (v is! Map) return null;
      final Object? par = v['par'];
      return (
        par: par is String ? par : '',
        le: DateTime.tryParse((v['le'] as String?) ?? ''),
      );
    }

    final Object? numero = json['numero'];
    final Object? ajout = json['ajout'];
    return FicheWhatsapp(
      masque: json['masque'] == true,
      candidatureId: json['candidature'] as String?,
      numero: numero is String && numero.isNotEmpty ? numero : null,
      raison: switch (json['raison']) {
        'sans_demande_admission' => RaisonWhatsapp.sansDemandeAdmission,
        'sans_famille' => RaisonWhatsapp.sansFamille,
        _ => null,
      },
      demande: fait(json['demande']),
      demandeAujourdhui: json['demandeAujourdhui'] == true,
      ajout: fait(ajout),
      ajoutParLaFamille: ajout is Map && ajout['source'] == 'famille',
      peutDemander: json['peutDemander'] == true,
      peutAjouter: json['peutAjouter'] == true,
    );
  }

  /// Vrai sous masquage d'identite : rien n'est montre.
  final bool masque;

  /// La demande d'admission sur laquelle le numero est range.
  final String? candidatureId;

  /// Le numero international (`+33612345678`), ou `null`.
  final String? numero;

  /// Pourquoi aucun geste ne peut aboutir ; nul sinon.
  final RaisonWhatsapp? raison;

  /// La derniere demande du numero (seulement tant qu'il manque).
  final FaitWhatsapp? demande;

  /// Vrai si le numero a deja ete demande aujourd'hui (une fois par jour).
  final bool demandeAujourdhui;

  /// Le dernier ajout du numero (seulement quand il est la).
  final FaitWhatsapp? ajout;

  /// Vrai si c'est la famille qui a donne le numero.
  final bool ajoutParLaFamille;

  /// Vrai si « Demander le numero » peut aboutir.
  final bool peutDemander;

  /// Vrai si « Ajouter le numero » (ou le corriger) peut aboutir.
  final bool peutAjouter;
}

/// La lecture du numero et ses deux gestes.
abstract interface class PortWhatsappDirection {
  /// La fiche du numero de [cible].
  Future<FicheWhatsapp> lire(CibleWhatsapp cible);

  /// `demander_whatsapp_famille` : la famille est prevenue dans
  /// l'application. Leve [GesteRefuse] ou [CapaciteManquante].
  Future<ReponseGeste> demander(String candidatureId, {required String cle});

  /// `ajouter_whatsapp_famille` : le numero est range sur la demande
  /// d'admission. Leve [GesteRefuse] ou [CapaciteManquante].
  Future<ReponseGeste> ajouter(
    String candidatureId,
    String numero, {
    required String motif,
    required String cle,
  });
}

/// L'adaptateur Supabase.
class WhatsappDirectionSupabase implements PortWhatsappDirection {
  /// Cree l'adaptateur.
  const WhatsappDirectionSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<FicheWhatsapp> lire(CibleWhatsapp cible) async {
    final Object? brut = await _client.rpc<Object?>(
      'whatsapp_fiche_direction',
      params: <String, dynamic>{
        'p_candidature': ?cible.candidatureId,
        'p_profil': ?cible.profilId,
      },
    );
    return FicheWhatsapp.depuisJson(brut);
  }

  @override
  Future<ReponseGeste> demander(String candidatureId, {required String cle}) =>
      appelerGeste(_client, 'demander_whatsapp_famille', <String, Object?>{
        'p_candidature': candidatureId,
        'p_cle': cle,
      });

  @override
  Future<ReponseGeste> ajouter(
    String candidatureId,
    String numero, {
    required String motif,
    required String cle,
  }) => appelerGeste(_client, 'ajouter_whatsapp_famille', <String, Object?>{
    'p_candidature': candidatureId,
    'p_numero': numero,
    'p_motif': motif,
    'p_cle': cle,
  });
}

/// La source du numero, posee par `main.dart` ; `null` hors production.
final Provider<PortWhatsappDirection?> portWhatsappDirectionProvider =
    Provider<PortWhatsappDirection?>((Ref _) => null);

/// La fiche du numero d'une cible ; une source absente est une erreur, jamais
/// un numero vide.
final FutureProviderFamily<FicheWhatsapp, CibleWhatsapp>
whatsappDirectionProvider = FutureProvider.family<FicheWhatsapp, CibleWhatsapp>(
  (Ref ref, CibleWhatsapp cible) async {
    final PortWhatsappDirection? port = ref.watch(
      portWhatsappDirectionProvider,
    );
    if (port == null) {
      throw StateError('whatsapp : aucune source');
    }
    return port.lire(cible);
  },
);

// OUVRIR-WHATSAPP (directeur, video du 14/12/2026, telephone Android, PWA) :
// la seule facon d'ouvrir une conversation WhatsApp dans l'application.
//
// Avant : `window.open('https://wa.me/<numero>')` partout. Sur Android, cela
// ouvre un onglet vide sur wa.me, qui redirige vers api.whatsapp.com, qui
// lance enfin l'application ; l'onglet vide reste derriere. Maintenant :
// - Android : une adresse `intent://send/?phone=<chiffres>` (schema
//   `whatsapp`), ouverte dans la fenetre courante, sans onglet. Le paquet
//   WhatsApp Business (`com.whatsapp.w4b`) est impose (directeur, 14/12/2026 :
//   le compte de l'academie est dans WhatsApp Business ; un choix « Toujours »
//   fait par erreur sur le WhatsApp ordinaire personnel ouvrait tous les
//   contacts de l'application sur ce compte). Android ne distingue pas deux
//   copies de WhatsApp Business (double messagerie) : entre elles, c'est lui
//   qui demande. Si WhatsApp Business manque, le navigateur suit le repli
//   `S.browser_fallback_url`, `https://wa.me/<chiffres>`.
//   L'application installee sur Android comprend la meme adresse
//   (`MainActivity.kt`) et suit le meme repli.
// - iOS : `https://wa.me/<chiffres>` dans un nouvel onglet, comme avant.
// - Ordinateur : WhatsApp Web, `https://web.whatsapp.com/send?phone=<chiffres>`,
//   dans un nouvel onglet (pas d'application de bureau necessaire).
// Si rien ne s'ouvre, le lien wa.me est copie.
//
// Ce que ce fichier ne maitrise pas : « Recherche en cours… » puis
// « Impossible de se connecter » sont affiches par WhatsApp lui-meme, quand
// il verifie le numero sur ses serveurs.
/// Le systeme de l'appareil : lu dans l'agent utilisateur du navigateur, ou
/// connu d'avance dans l'application installee.
enum SystemeAppareil {
  /// Android : l'application s'ouvre par une adresse `intent:`.
  android,

  /// iPhone, iPad, iPod.
  ios,

  /// Ordinateur, ou agent illisible.
  autre,
}

/// Le systeme lu dans [agent] (`navigator.userAgent`).
SystemeAppareil systemeDeLAgent(String? agent) {
  if (agent == null) {
    return SystemeAppareil.autre;
  }
  if (agent.contains('Android')) {
    return SystemeAppareil.android;
  }
  if (RegExp('iPhone|iPad|iPod').hasMatch(agent)) {
    return SystemeAppareil.ios;
  }
  return SystemeAppareil.autre;
}

/// Le systeme de cet appareil (surchargeable en test).
final Provider<SystemeAppareil> systemeAppareilProvider =
    Provider<SystemeAppareil>((Ref _) => systemeIci());

/// Le systeme de cet appareil : sans navigateur, l'application installee dit
/// elle-meme si elle est sur Android ou sur iPhone.
SystemeAppareil systemeIci() {
  if (surIphone()) return SystemeAppareil.ios;
  if (surAppareilDesMagasins()) return SystemeAppareil.android;
  return systemeDeLAgent(agentUtilisateur());
}

String _chiffres(String numero) => numero.replaceAll(RegExp('[^0-9]'), '');

/// Le lien web de la conversation avec [numero] : `https://wa.me/<chiffres>`,
/// sans le « + » ni rien qui ne soit un chiffre. Avec [texte], le message est
/// pose dans la zone de saisie (`?text=`) ; sans lui, le lien est celui
/// d'avant, a l'octet pres.
Uri lienWhatsapp(String numero, {String? texte}) =>
    _avecTexte(Uri.https('wa.me', '/${_chiffres(numero)}'), texte);

/// Ajoute `text=` a [lien], espaces en `%20` et non en `+` : `%20` est lu
/// comme une espace partout (wa.me, WhatsApp Web, Android), `+` ne l'est pas
/// toujours. Sans [texte], [lien] tel quel.
Uri _avecTexte(Uri lien, String? texte) => texte == null
    ? lien
    : Uri.parse(
        '$lien${lien.hasQuery ? '&' : '?'}text=${Uri.encodeComponent(texte)}',
      );

/// Le paquet Android de WhatsApp Business, ou est le compte de l'academie.
const String paquetWhatsappBusiness = 'com.whatsapp.w4b';

/// Le lien qui ouvre la conversation avec [numero] sur [systeme] : sur
/// Android, l'adresse `intent:` vers WhatsApp Business, wa.me en repli ;
/// sur iOS, wa.me ; sur ordinateur, WhatsApp Web. Avec [texte], le message
/// est pose dans la zone de saisie (`text`) ; sans lui, le lien est celui
/// d'avant, a l'octet pres. [professionnel] faux : la personne n'est pas la
/// direction ; Android choisit son WhatsApp, l'ordinateur passe par wa.me.
Uri lienOuvertureWhatsapp(
  String numero,
  SystemeAppareil systeme, {
  String? texte,
  bool professionnel = true,
}) {
  final Uri web = lienWhatsapp(numero, texte: texte);
  if (systeme == SystemeAppareil.autre && professionnel) {
    // Ordinateur : WhatsApp Web directement sur la conversation, sans la page
    // intermediaire de wa.me.
    return _avecTexte(
      Uri.https('web.whatsapp.com', '/send', <String, String>{
        'phone': _chiffres(numero),
      }),
      texte,
    );
  }
  if (systeme != SystemeAppareil.android) {
    return web;
  }
  final String repli = Uri.encodeComponent(web.toString());
  final String message = texte == null
      ? ''
      : '&text=${Uri.encodeComponent(texte)}';
  return Uri.parse(
    'intent://send/?phone=${_chiffres(numero)}$message'
    '#Intent;scheme=whatsapp;'
    '${professionnel ? 'package=$paquetWhatsappBusiness;' : ''}'
    'S.browser_fallback_url=$repli;end',
  );
}

/// Ouvre la conversation WhatsApp avec un numero, et, avec [texte], le
/// message pose dans la zone de saisie (la personne relit et envoie
/// elle-meme dans WhatsApp).
typedef OuvreurWhatsapp = Future<void> Function(
  String numero, {
  String? texte,
  bool professionnel,
});

/// L'ouvreur unique d'une conversation WhatsApp : Android dans la fenetre
/// courante, ailleurs un nouvel onglet ; le lien wa.me copie si rien ne
/// s'ouvre.
final Provider<OuvreurWhatsapp> ouvreurWhatsappProvider =
    Provider<OuvreurWhatsapp>((Ref ref) {
      return (String numero, {String? texte, bool professionnel = true}) async {
        final SystemeAppareil systeme = ref.read(systemeAppareilProvider);
        final OuvreurOnglet ouvrir = systeme == SystemeAppareil.android
            ? ref.read(ouvreurFenetreProvider)
            : ref.read(ouvreurOngletProvider);
        if (!await ouvrir(
          lienOuvertureWhatsapp(
            numero,
            systeme,
            texte: texte,
            professionnel: professionnel,
          ),
        )) {
          await copierLien(lienWhatsapp(numero, texte: texte));
        }
      };
    });

// Ecrire a une famille avec un modele, et noter le contact apres coup.
//
// Le serveur remplit chaque modele (prenoms, classe, jours, heures chez la
// famille puis a La Mecque, ce qui manque, mois et jour de suspension) et dit
// pourquoi un modele est impossible : l'application ne compose aucun texte et
// n'ouvre jamais un texte a trous. Les textes se modifient dans les reglages
// (`reglages.generaux`). Regarder les modeles n'ecrit rien ; seul « Oui, noter
// le contact » ecrit une note (`noter_contact_whatsapp`, capacite
// `eleves.noter`).

/// Un modele rempli pour la famille d'un eleve.
typedef ModeleWhatsapp = ({
  String code,
  bool possible,
  String? raison,
  String? texte,
});

/// Le dernier contact WhatsApp note sur un eleve.
typedef ContactWhatsapp = ({String par, DateTime? le, String? modele});

/// Les modeles d'un eleve, dans une langue.
class ModelesWhatsappEleve {
  /// Cree la lecture.
  const ModelesWhatsappEleve({
    required this.langue,
    this.masque = false,
    this.adulte = false,
    this.propose,
    this.dernierContact,
    this.peutNoter = false,
    this.modeles = const <ModeleWhatsapp>[],
  });

  /// Lit la reponse de `whatsapp_modeles_eleve`.
  factory ModelesWhatsappEleve.depuisJson(Object? json) {
    if (json is! Map) {
      throw const FormatException('modeles WhatsApp illisibles');
    }
    final Object? d = json['dernierContact'];
    final Object? liste = json['modeles'];
    return ModelesWhatsappEleve(
      langue: (json['langue'] as String?) ?? 'fr',
      masque: json['masque'] == true,
      adulte: json['adulte'] == true,
      propose: json['propose'] as String?,
      dernierContact: d is Map
          ? (
              par: (d['par'] as String?) ?? '',
              le: DateTime.tryParse((d['le'] as String?) ?? ''),
              modele: d['modele'] as String?,
            )
          : null,
      peutNoter: json['peutNoter'] == true,
      modeles: <ModeleWhatsapp>[
        if (liste is List)
          for (final Object? m in liste)
            if (m is Map && m['code'] is String)
              (
                code: m['code'] as String,
                possible: m['possible'] == true && m['texte'] is String,
                raison: m['raison'] as String?,
                texte: m['texte'] as String?,
              ),
      ],
    );
  }

  /// `fr`, `en` ou `ar`.
  final String langue;

  /// Vrai sous masquage d'identite : rien n'est montre.
  final bool masque;

  /// Vrai quand on ecrit a l'eleve adulte lui-meme.
  final bool adulte;

  /// Le modele que la situation demande le plus ; nul si aucun.
  final String? propose;

  /// Le dernier contact WhatsApp note ; nul si aucun.
  final ContactWhatsapp? dernierContact;

  /// Vrai si la personne connectee peut noter le contact.
  final bool peutNoter;

  /// Les modeles, dans l'ordre du catalogue.
  final List<ModeleWhatsapp> modeles;
}

/// Un modele tel que les reglages le montrent.
typedef ModeleReglage = ({
  String code,
  List<String> variables,
  Map<String, String> textes,
  FaitWhatsapp? modifie,
});

/// Lecture et gestes des modeles WhatsApp.
abstract interface class PortModelesWhatsapp {
  /// Les modeles remplis pour la famille de [eleveId], dans [langue] (nulle :
  /// la langue de communication de la personne).
  Future<ModelesWhatsappEleve> pourEleve(String eleveId, {String? langue});

  /// Note le contact : le texte ouvert, son modele, le moment.
  Future<ReponseGeste> noterContact(
    String eleveId, {
    required String modele,
    required String texte,
    required DateTime le,
    required String cle,
  });

  /// Les modeles, pour les reglages.
  Future<List<ModeleReglage>> pourReglages();

  /// Modifie le texte d'un modele dans une langue.
  Future<ReponseGeste> modifier(
    String code,
    String langue,
    String texte, {
    required String cle,
  });
}

/// L'adaptateur Supabase des modeles WhatsApp.
class ModelesWhatsappSupabase implements PortModelesWhatsapp {
  /// Cree l'adaptateur.
  const ModelesWhatsappSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<ModelesWhatsappEleve> pourEleve(
    String eleveId, {
    String? langue,
  }) async {
    final Object? brut = await _client.rpc<Object?>(
      'whatsapp_modeles_eleve',
      params: <String, dynamic>{'p_eleve': eleveId, 'p_langue': ?langue},
    );
    return ModelesWhatsappEleve.depuisJson(brut);
  }

  @override
  Future<ReponseGeste> noterContact(
    String eleveId, {
    required String modele,
    required String texte,
    required DateTime le,
    required String cle,
  }) => appelerGeste(_client, 'noter_contact_whatsapp', <String, Object?>{
    'p_eleve': eleveId,
    'p_modele': modele,
    'p_texte': texte,
    'p_contact_le': le.toUtc().toIso8601String(),
    'p_cle_idempotence': cle,
  });

  @override
  Future<List<ModeleReglage>> pourReglages() async {
    final Object? brut = await _client.rpc<Object?>(
      'whatsapp_modeles_direction',
    );
    return modelesReglagesDepuisJson(brut);
  }

  @override
  Future<ReponseGeste> modifier(
    String code,
    String langue,
    String texte, {
    required String cle,
  }) => appelerGeste(_client, 'modifier_whatsapp_modele', <String, Object?>{
    'p_code': code,
    'p_langue': langue,
    'p_texte': texte,
    'p_cle': cle,
  });
}

/// Lit la reponse de `whatsapp_modeles_direction`.
List<ModeleReglage> modelesReglagesDepuisJson(Object? brut) {
  if (brut is! List) {
    throw const FormatException('modeles WhatsApp illisibles');
  }
  return <ModeleReglage>[
    for (final Object? m in brut)
      if (m is Map && m['code'] is String)
        (
          code: m['code'] as String,
          variables: <String>[
            for (final Object? v
                in (m['variables'] as List?) ?? const <Object?>[])
              if (v is String) v,
          ],
          textes: <String, String>{
            for (final MapEntry<Object?, Object?> e
                in ((m['textes'] as Map?) ?? const <Object?, Object?>{})
                    .entries)
              if (e.key is String && e.value is String)
                e.key! as String: e.value! as String,
          },
          modifie: m['modifie'] is Map
              ? (
                  par: ((m['modifie'] as Map)['par'] as String?) ?? '',
                  le: DateTime.tryParse(
                    ((m['modifie'] as Map)['le'] as String?) ?? '',
                  ),
                )
              : null,
        ),
  ];
}

/// La source des modeles, posee par `main.dart` ; `null` hors production.
final Provider<PortModelesWhatsapp?> portModelesWhatsappProvider =
    Provider<PortModelesWhatsapp?>((Ref _) => null);

/// La cle d'une lecture : l'eleve et la langue choisie (nulle : celle de la
/// personne).
typedef CibleModelesWhatsapp = ({String eleveId, String? langue});

/// Les modeles remplis pour un eleve.
final FutureProviderFamily<ModelesWhatsappEleve, CibleModelesWhatsapp>
modelesWhatsappEleveProvider =
    FutureProvider.family<ModelesWhatsappEleve, CibleModelesWhatsapp>((
      Ref ref,
      CibleModelesWhatsapp cible,
    ) async {
      final PortModelesWhatsapp? port = ref.watch(portModelesWhatsappProvider);
      if (port == null) {
        throw StateError('modeles WhatsApp : aucune source');
      }
      return port.pourEleve(cible.eleveId, langue: cible.langue);
    });

/// Les modeles, pour les reglages ; une liste vide quand aucune source
/// n'est posee (la section n'est pas montree).
final FutureProvider<List<ModeleReglage>> modelesWhatsappReglagesProvider =
    FutureProvider<List<ModeleReglage>>((Ref ref) async {
      final PortModelesWhatsapp? port = ref.watch(portModelesWhatsappProvider);
      if (port == null) return const <ModeleReglage>[];
      return port.pourReglages();
    });
