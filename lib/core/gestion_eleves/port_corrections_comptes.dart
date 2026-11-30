// V1-E-ELEVES-FAMILLES : corrections de comptes K1 a K5 (CONTRAT-V1 §3.1).
// Apercu d'abord (rien n'est ecrit), puis confirmation avec motif et cle
// d'idempotence creee a l'ouverture de la feuille de confirmation.
//
// V1-FAMILLE-GESTES (29/11/2026) : K7 (le tuteur suit aussi des cours), le
// profil en double et son inverse ; la personne visee ([CibleCorrection]) et
// la seule regle qui dit quels gestes lui proposer ([gestesCorrection]), pour
// la page Famille comme pour le dossier de l'eleve.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'corrections_comptes_supabase.dart';
import 'modeles_eleves_familles.dart';
import 'reponse_geste.dart';

/// Les gestes de correction.
enum GesteCorrection {
  /// K1.
  changerEleveEnTuteur('changer_eleve_en_tuteur'),

  /// K2.
  retirerProfilEleve('retirer_profil_eleve'),

  /// K2 inverse.
  retablirProfilEleve('retablir_profil_eleve'),

  /// K3.
  corrigerIdentite('corriger_identite'),

  /// K4 a.
  ajouterEnfant('ajouter_enfant_famille'),

  /// K4 b.
  rattacherEnfant('rattacher_enfant_famille'),

  /// K5.
  changerType('changer_type_eleve'),

  /// K7 : un tuteur qui n'a jamais eu de profil d'eleve suit aussi des cours.
  ajouterProfilEleveAdulte('ajouter_profil_eleve_adulte'),

  /// K11 : retirer un profil en double (la meme personne inscrite deux fois).
  retirerProfilDouble('retirer_profil_double'),

  /// K11 inverse : retablir un profil retire comme double.
  retablirProfilDouble('retablir_profil_double');

  const GesteCorrection(this.nomSql);

  /// Le nom de la fonction serveur.
  final String nomSql;
}

/// Le type d'un eleve (K5).
enum TypeEleve {
  /// Enfant.
  mineur('minor'),

  /// Adulte autonome.
  autonome('autonomous');

  const TypeEleve(this.valeurSql);

  /// La valeur serveur.
  final String valeurSql;
}

/// Ce qui empeche un geste : un code de reponse et ses valeurs
/// (`{"code": "autre_titulaire", "params": {}}`).
class BlocageCorrection {
  /// Cree un blocage.
  const BlocageCorrection({
    required this.code,
    this.params = const <String, Object?>{},
  });

  /// Le code (`ge.codes.<code>`).
  final String code;

  /// Les valeurs de la phrase.
  final Map<String, Object?> params;
}

/// Ce qu'un geste ferait, sans rien ecrire (`apercu_correction`, migration
/// `20261210120000_ge_comptes.sql`) :
/// `{geste, profil, possible, blocage: {code, params} | null, effets: {...}}`.
class ApercuCorrection {
  /// Cree.
  const ApercuCorrection({required this.effets, this.blocage});

  /// Lit la reponse serveur.
  factory ApercuCorrection.depuisJson(Object? json) {
    final Map<String, dynamic> m = ((json as Map?) ?? const <String, dynamic>{})
        .cast<String, dynamic>();
    final Object? b = m['blocage'];
    final Object? e = m['effets'];
    return ApercuCorrection(
      effets: e is Map ? e.cast<String, Object?>() : const <String, Object?>{},
      blocage: b is Map && b['code'] is String
          ? BlocageCorrection(
              code: b['code'] as String,
              params: ((b['params'] as Map?) ?? const <String, Object?>{})
                  .cast<String, Object?>(),
            )
          : (m['possible'] == false
                ? const BlocageCorrection(code: 'etat_incompatible')
                : null),
    );
  }

  /// Compteurs et faits que le geste changerait (`classesQuittees`,
  /// `facturesAnnulees`, `factureMoisCourant`...).
  final Map<String, Object?> effets;

  /// Ce qui empeche le geste, nul s'il est possible.
  final BlocageCorrection? blocage;

  /// Le geste est permis.
  bool get permis => blocage == null;
}

/// Les corrections de comptes.
abstract interface class PortCorrectionsComptes {
  /// Ce que le geste ferait.
  Future<ApercuCorrection> apercu(
    GesteCorrection geste,
    String profil,
    Map<String, Object?> parametres,
  );

  /// K1.
  Future<ReponseGeste> changerEleveEnTuteur(
    String profil, {
    required String motif,
    required String cle,
  });

  /// K2.
  Future<ReponseGeste> retirerProfilEleve(
    String profil, {
    required String motif,
    required String cle,
  });

  /// K2 inverse.
  Future<ReponseGeste> retablirProfilEleve(
    String profil, {
    required String motif,
    required String cle,
  });

  /// K3 : un parametre nul est inchange.
  Future<ReponseGeste> corrigerIdentite(
    String profil, {
    String? prenom,
    String? nom,
    String? genre,
    int? anneeNaissance,
    required String motif,
    required String cle,
  });

  /// K4 a : sans nom, l'enfant prend celui du titulaire (`p_nom` vide).
  Future<ReponseGeste> ajouterEnfant(
    String foyer, {
    required String prenom,
    String? nom,
    required String genre,
    required int anneeNaissance,
    String? niveau,
    required String motif,
    required String cle,
  });

  /// K4 b.
  Future<ReponseGeste> rattacherEnfant(
    String eleve,
    String foyer, {
    required String motif,
    required String cle,
  });

  /// K5.
  Future<ReponseGeste> changerType(
    String eleve,
    TypeEleve type, {
    int? anneeNaissance,
    required String preuve,
    required String motif,
    required String cle,
  });

  /// K7 : [langueCours] est un code de `langues_cours` (celles que
  /// l'inscription propose) ; [niveau] est facultatif.
  Future<ReponseGeste> ajouterProfilEleveAdulte(
    String profil, {
    required String langueCours,
    String? niveau,
    required String motif,
    required String cle,
  });

  /// K11 : [double] est retire, [garde] est le profil de la meme personne.
  Future<ReponseGeste> retirerProfilDouble(
    String double,
    String garde, {
    required String motif,
    required String cle,
  });

  /// K11 inverse.
  Future<ReponseGeste> retablirProfilDouble(
    String double, {
    required String motif,
    required String cle,
  });
}

/// Une personne de la famille, nommee (le choix du profil a garder).
@immutable
class PersonneFamille {
  /// Cree.
  const PersonneFamille({
    required this.id,
    required this.prenom,
    required this.nom,
    this.matricule,
  });

  /// Le profil.
  final String id;

  /// Le prenom.
  final String prenom;

  /// Le nom.
  final String nom;

  /// Le matricule, quand il est connu.
  final String? matricule;
}

/// D'ou la feuille est ouverte : la page Famille ou le dossier de l'eleve.
enum OrigineCorrection {
  /// La carte d'une personne, sur la page Famille.
  famille,

  /// Le dossier de l'eleve.
  dossier,
}

/// La personne visee par une correction : ce que le serveur dit d'elle
/// (`lire_famille`, `fiche_eleve_direction`), rien de devine.
@immutable
class CibleCorrection {
  /// Cree.
  const CibleCorrection({
    required this.id,
    required this.prenom,
    required this.nom,
    required this.mineur,
    this.role,
    this.apprend = true,
    this.profilRetire = false,
    this.titulaire = false,
    this.foyerId,
    this.autresEleves = const <PersonneFamille>[],
  });

  /// Un adulte de l'arbre d'une famille.
  factory CibleCorrection.adulte(
    NoeudAdulte a,
    Famille f, {
    required bool titulaire,
  }) => CibleCorrection(
    id: a.id,
    prenom: a.prenom,
    nom: a.nom,
    mineur: false,
    role: a.role,
    apprend: a.apprend,
    profilRetire: a.profilRetire,
    titulaire: titulaire,
    foyerId: f.id,
    autresEleves: _autresEleves(f, a.id),
  );

  /// Un enfant de l'arbre d'une famille.
  factory CibleCorrection.enfant(NoeudEnfant e, Famille f) => CibleCorrection(
    id: e.id,
    prenom: e.prenom,
    nom: e.nom,
    mineur: true,
    role: 'student',
    foyerId: f.id,
    autresEleves: _autresEleves(f, e.id),
  );

  /// La personne [id] dans la famille [f], ou nul si elle n'y est pas.
  static CibleCorrection? dansFamille(Famille f, String id) {
    if (f.titulaire.id == id) {
      return CibleCorrection.adulte(f.titulaire, f, titulaire: true);
    }
    final NoeudAdulte? second = f.secondAdulte;
    if (second != null && second.id == id) {
      return CibleCorrection.adulte(second, f, titulaire: false);
    }
    for (final NoeudAdulte a in f.autresAdultes) {
      if (a.id == id) return CibleCorrection.adulte(a, f, titulaire: false);
    }
    for (final NoeudEnfant e in f.enfants) {
      if (e.id == id) return CibleCorrection.enfant(e, f);
    }
    return null;
  }

  /// Le profil.
  final String id;

  /// Le prenom.
  final String prenom;

  /// Le nom.
  final String nom;

  /// Un enfant (profil d'eleve `minor`).
  final bool mineur;

  /// Le role du compte (`guardian`, `student`) ; nul s'il n'est pas connu.
  final String? role;

  /// La personne a un profil d'eleve actif.
  final bool apprend;

  /// Un profil d'eleve adulte retire existe.
  final bool profilRetire;

  /// La personne est titulaire de sa famille.
  final bool titulaire;

  /// Sa famille, quand elle est connue.
  final String? foyerId;

  /// Les autres eleves de la famille (le choix du profil a garder).
  final List<PersonneFamille> autresEleves;

  /// Vrai pour un compte de tuteur.
  bool get tuteur => role == 'guardian';
}

/// Les eleves de la famille [f], nommes : les adultes qui apprennent (leur
/// profil d'eleve porte leur identifiant, et leur nom est celui de leur noeud)
/// puis les enfants. Une seule liste pour le choix du profil a garder et pour
/// les freres et soeurs du dossier.
List<PersonneFamille> elevesDeFamille(Famille f) => <PersonneFamille>[
  for (final NoeudAdulte a in <NoeudAdulte>[
    f.titulaire,
    ?f.secondAdulte,
    ...f.autresAdultes,
  ])
    if (a.apprend && a.id.isNotEmpty)
      PersonneFamille(
        id: a.eleve?.id ?? a.id,
        prenom: a.prenom,
        nom: a.nom,
        matricule: a.matricule,
      ),
  for (final NoeudEnfant e in f.enfants)
    PersonneFamille(
      id: e.id,
      prenom: e.prenom,
      nom: e.nom,
      matricule: e.matricule,
    ),
];

/// Les eleves de la famille [f], sauf [sauf].
List<PersonneFamille> _autresEleves(Famille f, String sauf) =>
    <PersonneFamille>[
      for (final PersonneFamille p in elevesDeFamille(f))
        if (p.id != sauf) p,
    ];

/// Les gestes a proposer pour [c], dans l'ordre du menu (le destructif en
/// dernier). Une seule regle pour la page Famille et le dossier ; seuls
/// different ce qui n'a de sens qu'a un endroit (ajouter un enfant depuis le
/// dossier, retablir un profil retire et retirer un double depuis la
/// famille). Le serveur reste la barriere : un geste propose peut encore etre
/// refuse, et l'apercu le dit avant toute confirmation.
List<GesteCorrection> gestesCorrection(
  CibleCorrection c,
  OrigineCorrection origine,
) {
  final bool famille = origine == OrigineCorrection.famille;
  final bool adulte = !c.mineur;
  return <GesteCorrection>[
    GesteCorrection.corrigerIdentite,
    // K1 : pour un adulte de role eleve seulement ; pour un tuteur qui
    // apprend, K1 et K2 font la meme chose et K2 suffit.
    if (adulte && c.apprend && c.role == 'student')
      GesteCorrection.changerEleveEnTuteur,
    if (!famille && c.foyerId != null) GesteCorrection.ajouterEnfant,
    if (c.mineur) GesteCorrection.rattacherEnfant,
    // K5 : un enfant, ou un adulte de role eleve ; jamais un tuteur (le
    // serveur refuse qu'un titulaire devienne un enfant).
    if (c.apprend && (c.mineur || c.role == 'student'))
      GesteCorrection.changerType,
    if (famille && adulte && !c.apprend && c.profilRetire)
      GesteCorrection.retablirProfilEleve,
    if (famille && adulte && !c.apprend && !c.profilRetire && c.tuteur)
      GesteCorrection.ajouterProfilEleveAdulte,
    // Le profil en double : seul un compte d'eleve (enfant, ou adulte de role
    // eleve) ; un tuteur qui apprend se corrige par K2 (le serveur refuse).
    if (famille &&
        c.apprend &&
        !c.titulaire &&
        (c.mineur || c.role == 'student') &&
        c.autresEleves.isNotEmpty)
      GesteCorrection.retirerProfilDouble,
    // K2 : jamais pour un mineur (le serveur le refuse).
    if (adulte && c.apprend) GesteCorrection.retirerProfilEleve,
  ];
}

/// Vrai pour un geste apres lequel le dossier de l'eleve n'existe plus (son
/// profil d'eleve est retire) : K1, K2 et le profil en double. Fait depuis le
/// dossier, l'ecran ne reste jamais sur un dossier mort : il va a la page de
/// la famille (V1-GESTES-SUITE, 29/11/2026).
bool dossierDisparait(GesteCorrection g) =>
    g == GesteCorrection.changerEleveEnTuteur ||
    g == GesteCorrection.retirerProfilEleve ||
    g == GesteCorrection.retirerProfilDouble;

/// Le port des corrections de comptes.
final Provider<PortCorrectionsComptes> portCorrectionsComptesProvider =
    Provider<PortCorrectionsComptes>(
      (Ref ref) => CorrectionsComptesSupabase(Supabase.instance.client),
    );
