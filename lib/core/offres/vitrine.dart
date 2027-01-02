/// VT-F : ce que la famille lit de la vitrine des classes.
///
/// **Une liste blanche, des deux cotes.** Le serveur construit sa reponse cle
/// par cle ; ce fichier ne lit que ces cles-la ([ClesVitrine]). Un champ ajoute
/// un jour au serveur (un identifiant de classe, un effectif, un score) n'a ni
/// attribut ici ni lecture : il ne peut pas atteindre un ecran. Le test
/// `vitrine_liste_blanche_test.dart` espionne chaque lecture de ces modeles.
///
/// **Le client ne classe rien, ne filtre rien** : l'ordre des cartes est celui
/// du serveur, et aucun modele ici ne porte de rang, de score ni d'effectif.
library;

import 'package:flutter/foundation.dart';

/// Les seules cles que le client lit, par objet.
abstract final class ClesVitrine {
  /// La reponse entiere.
  static const Set<String> reponse = <String>{
    'version',
    'sujet',
    'cartes',
    'suite',
    'page',
  };

  /// Le sujet : l'eleve pour qui la famille choisit.
  static const Set<String> sujet = <String>{
    'prenom',
    'type_public',
    'fuseau',
    'voeu',
    'prerequis',
  };

  /// Le voeu connu du serveur.
  static const Set<String> voeu = <String>{'mode', 'creneaux'};

  /// Un prerequis du sujet.
  static const Set<String> prerequis = <String>{'code'};

  /// Une carte.
  static const Set<String> carte = <String>{
    'carte',
    'sorte',
    'etat',
    'conseillee',
    'creneaux',
    'langue',
    'langue_secours',
    'cote',
    'enseignant',
    'raisons',
    'nb_enseignants',
    'nb_langues',
    'langues',
    // CY-S1 : moins d'une classe de places restantes.
    'dernieres_places',
    // Des demandes vivantes sur ce creneau ; un booleen, jamais leur nombre
    // (R11).
    'ouvre_plus_vite',
  };

  /// Un creneau, chez la famille.
  static const Set<String> creneau = <String>{
    'jour',
    'heure',
    'minute',
    'duree',
    'varie_selon_saison',
  };

  /// L'enseignant d'une carte : son titre public, jamais son nom.
  static const Set<String> enseignant = <String>{'titre_public'};

  /// Une raison du classement.
  static const Set<String> raison = <String>{'code', 'sens'};

  /// Ce qui suit la liste.
  static const Set<String> suite = <String>{'code'};

  /// La pagination.
  static const Set<String> page = <String>{'taille', 'curseur_suivant', 'fin'};

  /// La reponse de `choisir_carte_vitrine`.
  static const Set<String> choix = <String>{'ok', 'code', 'donnees'};

  /// Les donnees d'un choix reussi.
  static const Set<String> choixDonnees = <String>{'etat'};

  /// Toutes les cles de la liste blanche, tous objets confondus.
  static final Set<String> toutes = <String>{
    ...reponse,
    ...sujet,
    ...voeu,
    ...prerequis,
    ...carte,
    ...creneau,
    ...enseignant,
    ...raison,
    ...suite,
    ...page,
    ...choix,
    ...choixDonnees,
  };
}

/// L'etat d'une carte tel que le serveur le rend. VT-STOCK : l'ecran dit «
/// Place disponible » pour toute carte rendue ; l'etat ne sert qu'a lire le
/// serveur, jamais a dire qu'on cherche.
enum EtatCarteVitrine {
  /// Une place : classe ouverte, ou cellule de la vitrine.
  place,

  /// Une classe dont la direction prepare l'ouverture.
  ouvreBientot,

  /// Un creneau publie par la direction.
  publie;

  /// Lit la valeur du serveur ; un mot inconnu se lit comme [publie].
  static EtatCarteVitrine depuisSql(Object? valeur) => switch (valeur) {
    'place' => EtatCarteVitrine.place,
    'ouvre_bientot' => EtatCarteVitrine.ouvreBientot,
    _ => EtatCarteVitrine.publie,
  };
}

/// D'ou vient une carte (cle `sorte`) : une classe, un creneau publie, ou une
/// cellule produite par le moteur a la lecture.
enum SorteCarteVitrine {
  /// Une classe ouverte.
  classe,

  /// Un creneau publie.
  offre,

  /// Une cellule : un triplet de jours, une heure, des enseignants prets.
  cellule,

  /// Une sorte que cette version ne connait pas : la carte reste lisible.
  autre;

  /// Lit la valeur du serveur.
  static SorteCarteVitrine depuisSql(Object? valeur) => switch (valeur) {
    'classe' => SorteCarteVitrine.classe,
    'offre' || 'creneau' => SorteCarteVitrine.offre,
    'cellule' => SorteCarteVitrine.cellule,
    _ => SorteCarteVitrine.autre,
  };
}

/// Le cote d'une classe, tel que la carte le dit (jamais une contrainte).
enum CoteVitrine {
  /// Classe de filles.
  filles,

  /// Classe de garcons.
  garcons,

  /// Classe de femmes.
  femmes,

  /// Classe d'hommes.
  hommes,

  /// Classe mixte (la carte ne le dit pas).
  mixte;

  /// Lit la valeur du serveur ; `null` quand le creneau n'a pas de cote.
  static CoteVitrine? depuisSql(Object? valeur) => switch (valeur) {
    'filles' => CoteVitrine.filles,
    'garcons' => CoteVitrine.garcons,
    'femmes' => CoteVitrine.femmes,
    'hommes' => CoteVitrine.hommes,
    'mixte' => CoteVitrine.mixte,
    _ => null,
  };
}

/// Un creneau d'une carte, lu chez la famille.
@immutable
class CreneauVitrine {
  /// Cree un creneau.
  const CreneauVitrine({
    required this.jour,
    required this.heure,
    this.minute = 0,
    this.duree,
    this.varieSelonSaison = false,
  });

  /// Le jour ISO, 1 pour lundi.
  final int jour;

  /// L'heure chez la famille.
  final int heure;

  /// La minute.
  final int minute;

  /// La duree d'une seance, en minutes.
  final int? duree;

  /// Vrai quand l'heure change avec l'heure d'ete et d'hiver.
  final bool varieSelonSaison;

  /// Lit un creneau, cles de la liste blanche seulement.
  factory CreneauVitrine.depuisJson(Map<String, dynamic> json) =>
      CreneauVitrine(
        jour: _entier(json['jour']),
        heure: _entier(json['heure']),
        minute: _entier(json['minute']),
        duree: json['duree'] is num ? (json['duree'] as num).toInt() : null,
        varieSelonSaison: json['varie_selon_saison'] == true,
      );

  @override
  bool operator ==(Object other) =>
      other is CreneauVitrine &&
      other.jour == jour &&
      other.heure == heure &&
      other.minute == minute &&
      other.duree == duree &&
      other.varieSelonSaison == varieSelonSaison;

  @override
  int get hashCode => Object.hash(jour, heure, minute, duree, varieSelonSaison);
}

/// Une raison du classement, dite sans chiffre.
@immutable
class RaisonVitrine {
  /// Cree une raison.
  const RaisonVitrine({required this.code});

  /// Le code (liste fermee cote serveur : horaire, niveau, etape).
  final String code;

  /// Lit une raison. Seules les raisons « plus » sont rendues par le serveur ;
  /// le sens n'est donc pas garde.
  factory RaisonVitrine.depuisJson(Map<String, dynamic> json) =>
      RaisonVitrine(code: json['code'] as String? ?? '');

  @override
  bool operator ==(Object other) =>
      other is RaisonVitrine && other.code == code;

  @override
  int get hashCode => code.hashCode;
}

/// Une carte de la vitrine : **un creneau**, jamais une classe.
///
/// Elle ne porte ni identifiant de classe ni d'offre, ni effectif, ni rang :
/// son [jeton] est un pointeur opaque que le serveur recalcule au choix.
@immutable
class CarteVitrine {
  /// Cree une carte.
  const CarteVitrine({
    required this.jeton,
    required this.etat,
    required this.creneaux,
    this.sorte = SorteCarteVitrine.autre,
    this.conseillee = false,
    this.langue,
    this.deuxiemeLangue = false,
    this.cote,
    this.titrePublic,
    this.raisons = const <RaisonVitrine>[],
    this.nbEnseignants,
    this.nbLangues,
    this.langues,
    this.dernieresPlaces = false,
    this.ouvrePlusVite = false,
  });

  /// Le pointeur opaque de la carte (cle `carte`).
  final String jeton;

  /// L'etat lu du serveur.
  final EtatCarteVitrine etat;

  /// D'ou vient la carte (une cellule du moteur, une classe, un creneau).
  final SorteCarteVitrine sorte;

  /// Vrai quand le serveur conseille cette carte.
  final bool conseillee;

  /// Les creneaux, chez la famille, dans l'ordre du serveur.
  final List<CreneauVitrine> creneaux;

  /// Le code de la langue du cours.
  final String? langue;

  /// Vrai quand c'est la deuxieme langue de l'eleve (cle `langue_secours`).
  final bool deuxiemeLangue;

  /// Le cote de la classe.
  final CoteVitrine? cote;

  /// Le titre public de l'enseignant (« sayyida », « ustadh »), jamais son nom.
  final String? titrePublic;

  /// Au plus deux raisons, dites sans chiffre.
  final List<RaisonVitrine> raisons;

  /// Le nombre d'enseignants du creneau (D9), de 0 a 21 (21 : « Plus de 20 »),
  /// **nul quand le serveur ne le rend pas** (OF-S4a) : la carte n'affiche alors aucune ligne.
  /// Jamais calcule ici. Le nom de la cle (`nb_enseignants`) est a confirmer.
  final int? nbEnseignants;

  /// Le nombre de langues possibles du creneau (D10), nul tant que le serveur
  /// ne le rend pas (OF-E2). Cle `nb_langues`, a confirmer.
  final int? nbLangues;

  /// Les codes des langues du creneau, tries, ou `null` (OF-S4a). Le detail
  /// les nomme : jamais un code a l'ecran.
  final List<String>? langues;

  /// CY-S1 : vrai quand il reste moins d'une classe de places sur ce
  /// creneau (le serveur le dit) ; la carte affiche « Dernieres places ».
  final bool dernieresPlaces;

  /// Vrai quand d'autres familles ont deja demande ce creneau (le serveur le
  /// dit, sans jamais en donner le nombre) ; la carte affiche « Ce creneau
  /// ouvre plus vite ». Le serveur la range aussi devant, a pertinence egale ;
  /// le client ne range rien.
  final bool ouvrePlusVite;

  /// Lit une carte, cles de la liste blanche seulement.
  factory CarteVitrine.depuisJson(Map<String, dynamic> json) {
    final Object? enseignant = json['enseignant'];
    return CarteVitrine(
      jeton: json['carte'] as String? ?? '',
      sorte: SorteCarteVitrine.depuisSql(json['sorte']),
      etat: EtatCarteVitrine.depuisSql(json['etat']),
      conseillee: json['conseillee'] == true,
      creneaux: <CreneauVitrine>[
        for (final Object? c in _liste(json['creneaux']))
          if (c is Map) CreneauVitrine.depuisJson(_carte(c)),
      ],
      langue: json['langue'] as String?,
      deuxiemeLangue: json['langue_secours'] == true,
      cote: CoteVitrine.depuisSql(json['cote']),
      dernieresPlaces: json['dernieres_places'] == true,
      ouvrePlusVite: json['ouvre_plus_vite'] == true,
      titrePublic: enseignant is Map
          ? _carte(enseignant)['titre_public'] as String?
          : null,
      raisons: <RaisonVitrine>[
        for (final Object? r in _liste(json['raisons']))
          if (r is Map) RaisonVitrine.depuisJson(_carte(r)),
      ],
      nbEnseignants: json['nb_enseignants'] is num
          ? (json['nb_enseignants'] as num).toInt()
          : null,
      nbLangues: json['nb_langues'] is num
          ? (json['nb_langues'] as num).toInt()
          : null,
      langues: json['langues'] is List
          ? <String>[
              for (final Object? l in json['langues'] as List<Object?>)
                if (l is String) l,
            ]
          : null,
    );
  }
}

/// Ce que la famille doit regler avant de pouvoir choisir.
enum PrerequisVitrine {
  /// La photo de l'enfant manque.
  photoManquante,

  /// Un paiement de la famille est en attente.
  familleEnDette,

  /// Le compte n'est pas encore valide.
  compteNonValide,

  /// Le genre de l'eleve n'est pas connu : la fiche est a completer.
  ficheACompleter,

  /// Le dossier demande une verification de la direction.
  dossierAVerifier,

  /// L'eleve n'est pas encore accepte.
  pasEncoreAccepte,

  /// L'eleve a deja une classe.
  dejaEnClasse,

  /// Le fuseau n'est pas connu.
  fuseauInconnu,

  /// Un prerequis que cette version ne sait pas nommer.
  autre;

  /// Lit le code du serveur.
  static PrerequisVitrine depuisSql(Object? code) => switch (code) {
    'PHOTO_ENFANT_MANQUANTE' => PrerequisVitrine.photoManquante,
    'FAMILLE_EN_DETTE' => PrerequisVitrine.familleEnDette,
    'COMPTE_NON_VALIDE' => PrerequisVitrine.compteNonValide,
    'GENRE_INCONNU' => PrerequisVitrine.ficheACompleter,
    'DOSSIER_INCOHERENT' => PrerequisVitrine.dossierAVerifier,
    'ELEVE_NON_OFFICIEL' ||
    'PAS_ENCORE_ACCEPTE' => PrerequisVitrine.pasEncoreAccepte,
    'DEJA_EN_CLASSE' => PrerequisVitrine.dejaEnClasse,
    'FUSEAU_INCONNU' => PrerequisVitrine.fuseauInconnu,
    _ => PrerequisVitrine.autre,
  };
}

/// Comment le serveur a connu les heures de l'eleve.
enum ModeVoeuVitrine {
  /// Une demande vivante.
  demande,

  /// Des disponibilites saisies.
  disponibilites,

  /// Des moments de la journee.
  moments,

  /// Un voeu simule (rien n'est ecrit).
  simule,

  /// Le serveur ne connait aucun voeu : le parcours demande les jours et
  /// l'heure.
  inconnu;

  /// Lit la valeur du serveur ; un mot inconnu se lit comme « inconnu ».
  static ModeVoeuVitrine depuisSql(Object? valeur) => switch (valeur) {
    'demande' => ModeVoeuVitrine.demande,
    'disponibilites' => ModeVoeuVitrine.disponibilites,
    'moments' => ModeVoeuVitrine.moments,
    'simule' => ModeVoeuVitrine.simule,
    _ => ModeVoeuVitrine.inconnu,
  };
}

/// Un jour et une heure donnes par la famille, chez elle.
@immutable
class CreneauVoeu {
  /// Cree un creneau de voeu.
  const CreneauVoeu({required this.jour, required this.heure, this.minute = 0});

  /// Le jour ISO, 1 pour lundi.
  final int jour;

  /// L'heure chez la famille, 0 a 23.
  final int heure;

  /// La minute chez la famille.
  final int minute;

  /// Le JSON envoye au serveur : la minute seulement quand elle n'est pas 0
  /// (un voeu a l'heure pile garde la forme d'avant).
  Map<String, Object> versJson() => <String, Object>{
    'jour': jour,
    'heure': heure,
    if (minute != 0) 'minute': minute,
  };

  @override
  bool operator ==(Object other) =>
      other is CreneauVoeu &&
      other.jour == jour &&
      other.heure == heure &&
      other.minute == minute;

  @override
  int get hashCode => Object.hash(jour, heure, minute);
}

/// Le voeu de la recherche : les trois jours et l'heure choisis dans le
/// parcours. Rien n'est ecrit : il sert au serveur a ranger les places.
@immutable
class VoeuVitrine {
  /// Cree un voeu.
  const VoeuVitrine({required this.creneaux, this.fuseau});

  /// Les jours et heures.
  final List<CreneauVoeu> creneaux;

  /// Le fuseau de la famille.
  final String? fuseau;

  /// Le JSON envoye au serveur.
  Map<String, Object> versJson() => <String, Object>{
    'creneaux': <Map<String, Object>>[
      for (final CreneauVoeu c in creneaux) c.versJson(),
    ],
    'fuseau': ?fuseau,
  };
}

/// L'eleve pour qui la famille choisit.
@immutable
class SujetVitrine {
  /// Cree un sujet.
  const SujetVitrine({
    required this.prenom,
    required this.typePublic,
    required this.fuseau,
    required this.modeVoeu,
    required this.voeu,
    required this.prerequis,
  });

  /// Le prenom.
  final String prenom;

  /// `enfant` ou `adulte`.
  final String typePublic;

  /// Le fuseau d'affichage retenu par le serveur.
  final String? fuseau;

  /// Comment le serveur connait les heures de l'eleve.
  final ModeVoeuVitrine modeVoeu;

  /// Les jours et heures connus du serveur (vides quand il n'en connait pas).
  final List<CreneauVoeu> voeu;

  /// Ce qui bloque le choix, dans l'ordre du serveur.
  final List<PrerequisVitrine> prerequis;

  /// Lit un sujet, cles de la liste blanche seulement.
  factory SujetVitrine.depuisJson(Map<String, dynamic> json) {
    final Object? v = json['voeu'];
    final Map<String, dynamic> voeu = v is Map
        ? _carte(v)
        : const <String, dynamic>{};
    return SujetVitrine(
      prenom: json['prenom'] as String? ?? '',
      typePublic: json['type_public'] as String? ?? 'enfant',
      fuseau: json['fuseau'] as String?,
      modeVoeu: ModeVoeuVitrine.depuisSql(voeu['mode']),
      voeu: <CreneauVoeu>[
        for (final Object? c in _liste(voeu['creneaux']))
          if (c is Map)
            CreneauVoeu(
              jour: _entier(_carte(c)['jour']),
              heure: _entier(_carte(c)['heure']),
              minute: _entier(_carte(c)['minute']),
            ),
      ],
      prerequis: <PrerequisVitrine>[
        for (final Object? p in _liste(json['prerequis']))
          if (p is Map) PrerequisVitrine.depuisSql(_carte(p)['code']),
      ],
    );
  }
}

/// Ce que le serveur dit apres la liste.
enum SuiteVitrine {
  /// Aucune place n'existe pour cet eleve.
  aucunCreneauPublie,

  /// D'autres places peuvent suivre (page suivante).
  autres;

  /// Lit le code du serveur.
  static SuiteVitrine depuisSql(Object? code) => code == 'AUCUN_CRENEAU_PUBLIE'
      ? SuiteVitrine.aucunCreneauPublie
      : SuiteVitrine.autres;
}

/// Une page de la vitrine, telle que le serveur la rend.
@immutable
class PageVitrine {
  /// Cree une page.
  const PageVitrine({
    required this.sujet,
    required this.cartes,
    required this.suite,
    this.curseurSuivant,
  });

  /// L'eleve.
  final SujetVitrine sujet;

  /// Les cartes, **dans l'ordre du serveur**.
  final List<CarteVitrine> cartes;

  /// Ce qui suit la liste.
  final SuiteVitrine suite;

  /// Le curseur de la page suivante ; `null` a la fin.
  final String? curseurSuivant;

  /// Lit une page, cles de la liste blanche seulement.
  factory PageVitrine.depuisJson(Map<String, dynamic> json) {
    final Object? sujet = json['sujet'];
    if (sujet is! Map) {
      throw const FormatException('vitrine : sujet absent');
    }
    final Object? suite = json['suite'];
    final Object? page = json['page'];
    final Map<String, dynamic> p = page is Map
        ? _carte(page)
        : const <String, dynamic>{};
    return PageVitrine(
      sujet: SujetVitrine.depuisJson(_carte(sujet)),
      cartes: <CarteVitrine>[
        for (final Object? c in _liste(json['cartes']))
          if (c is Map) CarteVitrine.depuisJson(_carte(c)),
      ],
      suite: SuiteVitrine.depuisSql(
        suite is Map ? _carte(suite)['code'] : null,
      ),
      curseurSuivant: p['fin'] == true ? null : p['curseur_suivant'] as String?,
    );
  }
}

/// Pourquoi un choix est refuse, dit en termes d'ecran (un code par phrase).
enum RefusChoixVitrine {
  /// L'eleve n'est pas encore accepte.
  eleveNonOfficiel,

  /// L'eleve a deja une classe.
  dejaEnClasse,

  /// Le compte n'est pas valide.
  compteNonValide,

  /// Un paiement de la famille est en attente.
  familleEnDette,

  /// La photo de l'enfant manque.
  photoManquante,

  /// Le fuseau n'est pas connu.
  fuseauInconnu,

  /// La langue du cours n'est pas connue.
  langueInconnue,

  /// Le serveur n'a recu ni jours ni heure.
  creneauManquant,

  /// La carte n'existe plus (les cartes ont change).
  cartePerimee,

  /// La derniere place vient d'etre prise.
  placePrise,

  /// Une demande deja validee par la direction ne se remplace pas ici.
  demandeEnCours,

  /// La cle d'envoi a deja servi pour un autre choix.
  cleDejaUtilisee,

  /// Le prix, la duree ou le nombre de seances du cours individuel ont change
  /// depuis que la famille les a lus.
  offreChangee,

  /// Le serveur refuse pour une autre raison (genre, fratrie, etc.), jamais
  /// dite : la carte n'est plus proposee a cet eleve.
  autre;

  /// Lit le code du serveur.
  static RefusChoixVitrine depuisSql(Object? code) => switch (code) {
    'eleve_non_officiel' => RefusChoixVitrine.eleveNonOfficiel,
    'deja_en_classe' => RefusChoixVitrine.dejaEnClasse,
    'compte_non_valide' => RefusChoixVitrine.compteNonValide,
    'famille_en_dette' => RefusChoixVitrine.familleEnDette,
    'photo_manquante' => RefusChoixVitrine.photoManquante,
    'fuseau_inconnu' => RefusChoixVitrine.fuseauInconnu,
    'langue_inconnue' => RefusChoixVitrine.langueInconnue,
    'creneau_manquant' => RefusChoixVitrine.creneauManquant,
    'offre_changee' => RefusChoixVitrine.offreChangee,
    'carte_perimee' => RefusChoixVitrine.cartePerimee,
    'place_prise' => RefusChoixVitrine.placePrise,
    'demande_en_cours' => RefusChoixVitrine.demandeEnCours,
    'cle_deja_utilisee' => RefusChoixVitrine.cleDejaUtilisee,
    _ => RefusChoixVitrine.autre,
  };
}

/// Le resultat de `choisir_carte_vitrine`.
@immutable
class ChoixVitrine {
  /// Un choix qui a abouti : une demande est envoyee (ou deja envoyee).
  const ChoixVitrine.reussi() : refus = null;

  /// Un choix refuse par le serveur.
  const ChoixVitrine.refuse(RefusChoixVitrine this.refus);

  /// Le refus, ou `null` quand le choix a abouti.
  final RefusChoixVitrine? refus;

  /// Vrai quand la demande est envoyee.
  bool get reussi => refus == null;

  /// Lit la reponse du serveur, cles de la liste blanche seulement.
  factory ChoixVitrine.depuisJson(Map<String, dynamic> json) =>
      json['ok'] == true
      ? const ChoixVitrine.reussi()
      : ChoixVitrine.refuse(RefusChoixVitrine.depuisSql(json['code']));
}

int _entier(Object? v) => v is num ? v.toInt() : 0;

List<Object?> _liste(Object? v) => v is List ? v : const <Object?>[];

/// Le meme objet JSON, vu comme une table de cles texte. La table d'origine
/// est gardee telle quelle (pas de copie) : c'est ce qui permet au test de la
/// liste blanche d'espionner les lectures.
Map<String, dynamic> _carte(Map<dynamic, dynamic> m) =>
    m.cast<String, dynamic>();
