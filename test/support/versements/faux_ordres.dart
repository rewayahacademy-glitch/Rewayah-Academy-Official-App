// Le serveur des versements, en memoire, pour les tests des ecrans : memes
// etapes et memes refus que les fonctions SQL (`scenarios_versements_gestes`),
// partage par deux personnes. Noms inventes.

import 'dart:async';
import 'dart:io';

import 'package:rewayah_academy/core/capacites/port_coordonnees_versement.dart'
    show LienTitulaire;
import 'package:rewayah_academy/core/capacites/port_validations_finance.dart';
import 'package:rewayah_academy/core/capacites/port_versement_ordres.dart';
import 'package:rewayah_academy/core/comptable/modeles_comptable.dart';
import 'package:rewayah_academy/core/comptable/statuts_comptable.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';

/// Le jour des tests.
final DateTime jourVersements = DateTime(2026, 12, 24, 10, 30);

/// Le mois de paie des tests.
final DateTime moisVersements = DateTime(2026, 11);

/// Un montant en dollars, en centimes.
Montant usd(int centimes) => Montant(centimes, 'USD');

/// Une etape faite par [par] il y a [jours] jours.
EtapeVersement etape(String par, {int jours = 0, String? motif}) =>
    EtapeVersement(
      par: par,
      le: jourVersements.subtract(Duration(days: jours)),
      motif: motif,
    );

/// Une copie de [o] a l'etat [etat].
OrdreVersement copie(
  OrdreVersement o, {
  EtatOrdreVersement? etat,
  EtapeVersement? decide,
  EtapeVersement? commence,
  bool? commenceParMoi,
  EtapeVersement? annule,
  EtapeVersement? note,
  DateTime? verseLe,
  String? reference,
  EtapeVersement? retour,
}) {
  final EtatOrdreVersement e = etat ?? o.etat;
  return OrdreVersement(
    id: o.id,
    enseignantId: o.enseignantId,
    nom: o.nom,
    matricule: o.matricule,
    mois: o.mois,
    voie: o.voie,
    montant: o.montant,
    etat: e,
    enCours: const <EtatOrdreVersement>{
      EtatOrdreVersement.aValider,
      EtatOrdreVersement.valide,
      EtatOrdreVersement.aConfirmer,
    }.contains(e),
    prepare: o.prepare,
    titulaire: o.titulaire,
    lienTitulaire: o.lienTitulaire,
    numeroMasque: o.numeroMasque,
    pays: o.pays,
    motifAutreVoie: o.motifAutreVoie,
    fichierWiseLe: o.fichierWiseLe,
    decide: decide ?? o.decide,
    commence: commence ?? o.commence,
    commenceParMoi: commenceParMoi ?? o.commenceParMoi,
    annule: annule ?? o.annule,
    note: note ?? o.note,
    verseLe: verseLe ?? o.verseLe,
    reference: reference ?? o.reference,
    retour: retour ?? o.retour,
    precedent: o.precedent,
  );
}

/// Un versement de test, prepare par Karima Essai.
OrdreVersement ordre({
  String id = 'o1',
  String enseignantId = 'e1',
  String nom = 'Fatou Essai',
  String matricule = 'RA-26-4817',
  DateTime? mois,
  VoieVersement? voie = VoieVersement.verto,
  int centimes = 12000,
  EtatOrdreVersement etat = EtatOrdreVersement.aValider,
  String? motifAutreVoie,
  DateTime? fichierWiseLe,
  PrecedentVersement? precedent,
  LienTitulaire? lien,
}) => copie(
  OrdreVersement(
    id: id,
    enseignantId: enseignantId,
    nom: nom,
    matricule: matricule,
    mois: mois ?? moisVersements,
    voie: voie,
    montant: usd(centimes),
    etat: etat,
    enCours: false,
    prepare: etape('Karima Essai', jours: 2),
    titulaire: nom,
    lienTitulaire: lien,
    numeroMasque: '••••1234',
    pays: 'SN',
    motifAutreVoie: motifAutreVoie,
    fichierWiseLe: fichierWiseLe,
    precedent: precedent,
  ),
);

/// Les prestataires allumes dans les tests.
const List<VoieVersement> voiesAllumees = <VoieVersement>[
  VoieVersement.wise,
  VoieVersement.verto,
  VoieVersement.payoneer,
];

/// Une personne a payer.
PersonneAVerser personne({
  String id = 'e1',
  String nom = 'Fatou Essai',
  String? matricule = 'RA-26-4817',
  int centimes = 12000,
  DateTime? fichierWiseLe,
  Map<VoieVersement, String?>? refus,
}) => PersonneAVerser(
  enseignantId: id,
  nom: nom,
  matricule: matricule,
  reste: usd(centimes),
  fichierWiseLe: fichierWiseLe,
  refus:
      refus ??
      <VoieVersement, String?>{
        for (final VoieVersement v in voiesAllumees)
          v: fichierWiseLe != null && v != VoieVersement.wise
              ? RefusVersement.dejaDansWise
              : null,
      },
);

/// Le serveur.
class ServeurVersements {
  /// Cree le serveur.
  ServeurVersements({
    List<PersonneAVerser> personnes = const <PersonneAVerser>[],
    List<OrdreVersement> ordres = const <OrdreVersement>[],
    this.voies = voiesAllumees,
    this.refus,
  }) : personnes = <PersonneAVerser>[...personnes],
       ordres = <OrdreVersement>[...ordres];

  /// Ce qui reste a verser pour [moisVersements].
  final List<PersonneAVerser> personnes;

  /// Les versements.
  final List<OrdreVersement> ordres;

  /// Les prestataires allumes.
  List<VoieVersement> voies;

  /// Pourquoi rien ne se prepare du tout.
  String? refus;

  /// Combien de fois l'argent a ete note dans la paie, par versement.
  final Map<String, int> notes = <String, int>{};

  final Map<String, String> _cles = <String, String>{};

  OrdreVersement _lire(String id) => ordres.firstWhere(
    (OrdreVersement o) => o.id == id,
    orElse: () => throw const RefusVersement(RefusVersement.introuvable),
  );

  /// Les refus de `versement_ordre_pret`, dans le meme ordre.
  void _pret(OrdreVersement o, Set<EtatOrdreVersement> etats) {
    if (o.note != null) throw const RefusVersement(RefusVersement.dejaParti);
    if (o.etat == EtatOrdreVersement.aValider) {
      throw const RefusVersement('versement_sans_validation');
    }
    if (!etats.contains(o.etat)) {
      throw const RefusVersement('versement_etat_interdit');
    }
  }

  OrdreVersement _poser(OrdreVersement o) {
    final int i = ordres.indexWhere((OrdreVersement x) => x.id == o.id);
    return ordres[i] = o;
  }
}

/// Le port d'une personne connectee, [moi], sur un [serveur] partage.
class FauxOrdres implements PortVersementOrdres {
  /// Cree le port.
  FauxOrdres(this.serveur, {this.moi = 'Karima Essai'});

  /// Le serveur, partage.
  final ServeurVersements serveur;

  /// La personne connectee.
  String moi;

  /// Les appels recus, dans l'ordre : « envoi:o1:VRT-1 ».
  final List<String> appels = <String>[];

  /// Les cles d'idempotence recues, meme quand le geste echoue.
  final List<String> cles = <String>[];

  /// L'erreur que jette la prochaine lecture, puis plus rien.
  Object? erreurLecture;

  /// L'erreur que jette le prochain geste, sans rien enregistrer.
  Object? erreurGeste;

  /// La reponse du prochain geste se perd : il est enregistre, personne ne le
  /// sait.
  bool reponsePerdue = false;

  /// Non nul : les gestes attendent.
  Completer<void>? attente;

  /// Non nul : les lectures attendent.
  Completer<void>? attenteLecture;

  Future<T> _geste<T>(String appel, T Function() faire, {String? cle}) async {
    appels.add(appel);
    if (cle != null) cles.add(cle);
    await attente?.future;
    if (erreurGeste case final Object e) {
      erreurGeste = null;
      Error.throwWithStackTrace(e, StackTrace.current);
    }
    final T rendu = faire();
    if (reponsePerdue) {
      reponsePerdue = false;
      throw TimeoutException('reponse perdue');
    }
    return rendu;
  }

  OrdreVersement _pourMoi(OrdreVersement o) =>
      copie(o, commenceParMoi: o.commence?.par == moi);

  @override
  Future<TableauVersements> tableau({DateTime? mois}) async {
    appels.add(mois == null ? 'tableau' : 'tableau:${mois.month}');
    await attenteLecture?.future;
    if (erreurLecture case final Object e) {
      erreurLecture = null;
      Error.throwWithStackTrace(e, StackTrace.current);
    }
    final Iterable<OrdreVersement> ordres = serveur.ordres.map(_pourMoi);
    if (mois == null) {
      return TableauVersements(
        voies: serveur.voies,
        refus: serveur.refus,
        ordres: <OrdreVersement>[
          for (final OrdreVersement o in ordres)
            if (o.enCours) o,
        ],
      );
    }
    final Set<String> retenus = <String>{
      for (final OrdreVersement o in ordres)
        if (o.enCours && o.mois == mois) o.enseignantId,
    };
    return TableauVersements(
      voies: serveur.voies,
      refus: serveur.refus,
      ordres: <OrdreVersement>[
        for (final OrdreVersement o in ordres)
          if (o.mois == mois) o,
      ],
      personnes: serveur.refus != null || mois != moisVersements
          ? const <PersonneAVerser>[]
          : <PersonneAVerser>[
              for (final PersonneAVerser p in serveur.personnes)
                if (retenus.contains(p.enseignantId))
                  PersonneAVerser(
                    enseignantId: p.enseignantId,
                    nom: p.nom,
                    matricule: p.matricule,
                    reste: p.reste,
                    fichierWiseLe: p.fichierWiseLe,
                    refus: <VoieVersement, String?>{
                      for (final VoieVersement v in serveur.voies)
                        v: RefusVersement.ordreEnCours,
                    },
                  )
                else
                  p,
            ],
    );
  }

  @override
  Future<OrdreVersement> preparer({
    required String enseignantId,
    required DateTime mois,
    required VoieVersement voie,
    required String cle,
    String? motif,
  }) => _geste(
    'preparer:$enseignantId:${voie.name}:${motif ?? ''}',
    cle: cle,
    () {
      if (serveur._cles[cle] case final String id) return serveur._lire(id);
      if (serveur.ordres.any(
        (OrdreVersement o) =>
            o.enCours && o.enseignantId == enseignantId && o.mois == mois,
      )) {
        throw const RefusVersement(RefusVersement.ordreEnCours);
      }
      final PersonneAVerser p = serveur.personnes.firstWhere(
        (PersonneAVerser p) => p.enseignantId == enseignantId,
      );
      final OrdreVersement o = copie(
        OrdreVersement(
          id: 'n${serveur.ordres.length + 1}',
          enseignantId: enseignantId,
          nom: p.nom,
          matricule: p.matricule,
          mois: mois,
          voie: voie,
          montant: p.reste,
          etat: EtatOrdreVersement.aValider,
          enCours: true,
          prepare: etape(moi),
          titulaire: p.nom,
          numeroMasque: '••••1234',
          pays: 'SN',
          motifAutreVoie: motif,
          fichierWiseLe: p.fichierWiseLe,
        ),
      );
      serveur.ordres.add(o);
      serveur._cles[cle] = o.id;
      return o;
    },
  );

  @override
  Future<(OrdreVersement, CompteAPayer)> commencer(
    String ordreId, {
    bool reprendre = false,
  }) => _geste('commencer:$ordreId:$reprendre', () {
    final OrdreVersement o = _pourMoi(serveur._lire(ordreId));
    serveur._pret(o, <EtatOrdreVersement>{
      EtatOrdreVersement.valide,
      EtatOrdreVersement.aConfirmer,
    });
    if (o.etat == EtatOrdreVersement.aConfirmer &&
        !o.commenceParMoi &&
        !reprendre) {
      throw const RefusVersement(RefusVersement.dejaPris);
    }
    return (
      _pourMoi(
        serveur._poser(
          copie(
            o,
            etat: EtatOrdreVersement.aConfirmer,
            commence: o.commenceParMoi ? null : etape(moi),
          ),
        ),
      ),
      CompteAPayer(
        libelle: 'Rewayah paie ${o.mois.year}-${o.mois.month}',
        titulaire: o.titulaire,
        numeroCompte: '0000911234',
        swift: 'ABCDSNDA',
        pays: 'SN',
        ville: 'Dakar',
        // Sans isolat, la parenthese passerait du mauvais cote en arabe.
        adresse: '12 rue des Écoles (Plateau)',
        courriel: 'fatou@test.invalid',
      ),
    );
  });

  @override
  Future<OrdreVersement> noterEnvoi({
    required String ordreId,
    required DateTime verseLe,
    required String reference,
    required String cle,
  }) => _geste('envoi:$ordreId:$reference:${verseLe.day}', cle: cle, () {
    final OrdreVersement o = serveur._lire(ordreId);
    if (o.etat == EtatOrdreVersement.parti && serveur._cles[cle] == ordreId) {
      return _pourMoi(o);
    }
    serveur._pret(o, <EtatOrdreVersement>{EtatOrdreVersement.aConfirmer});
    serveur._cles[cle] = ordreId;
    serveur.notes[ordreId] = (serveur.notes[ordreId] ?? 0) + 1;
    serveur.personnes.removeWhere(
      (PersonneAVerser p) => p.enseignantId == o.enseignantId,
    );
    return _pourMoi(
      serveur._poser(
        copie(
          o,
          etat: EtatOrdreVersement.parti,
          note: etape(moi),
          verseLe: verseLe,
          reference: reference,
        ),
      ),
    );
  });

  @override
  Future<OrdreVersement> noterRetour({
    required String ordreId,
    required String motif,
  }) => _geste('retour:$ordreId:$motif', () {
    final OrdreVersement o = serveur._lire(ordreId);
    if (o.etat != EtatOrdreVersement.parti) {
      throw const RefusVersement('versement_pas_parti');
    }
    serveur.personnes.add(
      personne(
        id: o.enseignantId,
        nom: o.nom,
        matricule: o.matricule,
        centimes: o.montant.mineur,
      ),
    );
    return _pourMoi(
      serveur._poser(
        copie(
          o,
          etat: EtatOrdreVersement.retourne,
          retour: etape(moi, motif: motif),
        ),
      ),
    );
  });

  @override
  Future<OrdreVersement> annuler({
    required String ordreId,
    required String motif,
  }) => _geste('annuler:$ordreId:$motif', () {
    final OrdreVersement o = serveur._lire(ordreId);
    if (!o.enCours) {
      throw const RefusVersement('versement_ordre_non_annulable');
    }
    return _pourMoi(
      serveur._poser(
        copie(
          o,
          etat: EtatOrdreVersement.annule,
          annule: etape(moi, motif: motif),
        ),
      ),
    );
  });
}

/// « A valider », lu par [moi] sur le meme [serveur] : la demande d'un
/// versement suit le versement.
class FauxValidations implements PortValidationsFinance {
  /// Cree le port.
  FauxValidations(this.serveur, {this.moi = 'Aicha Essai'});

  /// Le serveur, partage.
  final ServeurVersements serveur;

  /// La personne connectee.
  String moi;

  /// L'erreur que jette la prochaine decision, sans rien enregistrer.
  Object? erreur;

  /// Les decisions recues : « valider:o1 ».
  final List<String> decisions = <String>[];

  /// La demande de [o].
  DemandeValidation demande(OrdreVersement o) {
    final bool laMienne = o.prepare.par == moi;
    final bool enAttente = o.etat == EtatOrdreVersement.aValider;
    return DemandeValidation(
      id: o.id,
      nature: NatureDemandeValidation.versement,
      date: o.prepare.le,
      demandeur: o.prepare.par,
      objet: '${o.nom} (${o.matricule})',
      montant: o.montant,
      raison: RaisonBlocage.validationRequise,
      etat: enAttente
          ? EtatDemandeValidation.enAttente
          : o.etat == EtatOrdreVersement.refuse
          ? EtatDemandeValidation.refusee
          : EtatDemandeValidation.validee,
      decideur: o.decide?.par,
      dateDecision: o.decide?.le,
      motifDecision: o.decide?.motif,
      permissions: PermissionsFinance(
        actions: <ActionFinance>{
          if (enAttente && !laMienne) ActionFinance.approuver,
        },
        blocages: <ActionFinance, RaisonBlocage>{
          if (enAttente && laMienne)
            ActionFinance.approuver: RaisonBlocage.autoPaiement,
        },
      ),
      versement: o,
    );
  }

  @override
  Future<List<DemandeValidation>> demandes(
    FiltreDemandesValidation filtre,
  ) async => <DemandeValidation>[
    for (final OrdreVersement o in serveur.ordres)
      if (o.etat != EtatOrdreVersement.annule) demande(o),
  ];

  @override
  Future<DemandeValidation> decider({
    required String demandeId,
    required DecisionValidation decision,
    required String cleIdempotence,
    String? motif,
  }) async {
    decisions.add('${decision.name}:$demandeId');
    if (erreur case final Object e) {
      erreur = null;
      Error.throwWithStackTrace(e, StackTrace.current);
    }
    final OrdreVersement o = serveur._lire(demandeId);
    if (o.prepare.par == moi) {
      throw const RefusDecision(MotifRefusDecision.demandeurNePeutPasValider);
    }
    return demande(
      serveur._poser(
        copie(
          o,
          etat: decision == DecisionValidation.valider
              ? EtatOrdreVersement.valide
              : EtatOrdreVersement.refuse,
          decide: etape(moi, motif: motif),
        ),
      ),
    );
  }

  /// Comme `finance_validation_journal` : la demande, puis la decision.
  @override
  Future<List<EntreeJournal>> journal(String demandeId) async {
    final OrdreVersement o = serveur._lire(demandeId);
    final j = t.comptable.validation.journal;
    return <EntreeJournal>[
      EntreeJournal(
        id: '$demandeId:demande',
        date: o.prepare.le,
        initiateur: o.prepare.par,
        objet: j.demandee,
        montant: o.montant,
        reference:
            'Rewayah paie ${o.mois.year}-${o.mois.month} (${o.voie?.name})',
      ),
      if (o.decide case final EtapeVersement d)
        EntreeJournal(
          id: '$demandeId:decision',
          date: d.le,
          initiateur: d.par,
          objet: o.etat == EtatOrdreVersement.refuse ? j.refusee : j.validee,
        ),
    ];
  }
}

/// Les cles de refus que levent les deux migrations des versements, relues dans
/// le SQL de leurs sept morceaux.
Set<String> clesRefusDuServeur() => <String>{
  for (final String nom in const <String>[
    '20261226390520_versements_ordres_01.sql',
    '20261226390525_versements_ordres_02.sql',
    '20261226390530_versements_ordres_03.sql',
    '20261226390535_versements_ordres_04.sql',
    '20261226390620_versements_gestes_01.sql',
    '20261226390625_versements_gestes_02.sql',
    '20261226390630_versements_gestes_03.sql',
  ])
    for (final RegExpMatch m in RegExp(
      "RAISE EXCEPTION '(versement_[a-z_]+)'",
    ).allMatches(File('supabase/migrations/$nom').readAsStringSync()))
      m.group(1)!,
};
