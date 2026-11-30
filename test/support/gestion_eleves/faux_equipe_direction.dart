// GESTION-ELEVES, V1-E-EQUIPE : le faux port de l'equipe de la direction et
// ses lignes de test (donnees de test seulement : aucun nom reel).
// `retenue` simule le chargement, `erreurLecture` et `erreurGeste` les echecs,
// `gestes` garde ce que le port a recu.
import 'dart:async';

import 'package:rewayah_academy/core/gestion_eleves/modeles_equipe_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_personnes.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_equipe_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';

/// Le catalogue de la vague 1 (contrat §2.2), tel que le serveur le rend.
const List<RubriqueCapacites> catalogueDeTest = <RubriqueCapacites>[
  RubriqueCapacites(
    rubrique: 'inscriptions',
    ordre: 1,
    capacites: <CapaciteCatalogue>[
      CapaciteCatalogue(
        code: 'inscriptions.voir',
        defaut: true,
        delegable: true,
        copieSuperAdmin: false,
        disponible: true,
      ),
      CapaciteCatalogue(
        code: 'inscriptions.decider',
        defaut: true,
        delegable: true,
        copieSuperAdmin: false,
        disponible: true,
      ),
      CapaciteCatalogue(
        code: 'inscriptions.contacter',
        defaut: true,
        delegable: true,
        copieSuperAdmin: false,
        disponible: true,
      ),
      CapaciteCatalogue(
        code: 'inscriptions.inviter',
        defaut: true,
        delegable: true,
        copieSuperAdmin: false,
        disponible: false,
      ),
    ],
  ),
  RubriqueCapacites(
    rubrique: 'eleves',
    ordre: 2,
    capacites: <CapaciteCatalogue>[
      CapaciteCatalogue(
        code: 'eleves.voir',
        defaut: true,
        delegable: true,
        copieSuperAdmin: false,
        disponible: true,
      ),
      CapaciteCatalogue(
        code: 'eleves.voir_contact',
        defaut: true,
        delegable: true,
        copieSuperAdmin: false,
        disponible: true,
      ),
      CapaciteCatalogue(
        code: 'eleves.enregistrer_depart',
        defaut: true,
        delegable: true,
        copieSuperAdmin: false,
        disponible: true,
      ),
      CapaciteCatalogue(
        code: 'eleves.signalements',
        defaut: true,
        delegable: true,
        copieSuperAdmin: true,
        disponible: false,
      ),
      CapaciteCatalogue(
        code: 'eleves.traiter_signalements',
        defaut: false,
        delegable: true,
        copieSuperAdmin: true,
        disponible: false,
      ),
      CapaciteCatalogue(
        code: 'eleves.noter',
        defaut: true,
        delegable: true,
        copieSuperAdmin: false,
        disponible: false,
      ),
      CapaciteCatalogue(
        code: 'eleves.pause',
        defaut: false,
        delegable: true,
        copieSuperAdmin: false,
        disponible: false,
      ),
      CapaciteCatalogue(
        code: 'eleves.suspendre',
        defaut: false,
        delegable: true,
        copieSuperAdmin: true,
        disponible: false,
      ),
      CapaciteCatalogue(
        code: 'eleves.radier',
        defaut: false,
        delegable: true,
        copieSuperAdmin: true,
        disponible: false,
      ),
      CapaciteCatalogue(
        code: 'eleves.changer_titulaire',
        defaut: false,
        delegable: true,
        copieSuperAdmin: true,
        disponible: false,
      ),
    ],
  ),
  RubriqueCapacites(
    rubrique: 'classes',
    ordre: 3,
    capacites: <CapaciteCatalogue>[
      CapaciteCatalogue(
        code: 'classes.voir',
        defaut: true,
        delegable: true,
        copieSuperAdmin: false,
        disponible: true,
      ),
      CapaciteCatalogue(
        code: 'classes.placer',
        defaut: true,
        delegable: true,
        copieSuperAdmin: false,
        disponible: true,
      ),
      CapaciteCatalogue(
        code: 'classes.transferer',
        defaut: true,
        delegable: true,
        copieSuperAdmin: false,
        disponible: true,
      ),
      CapaciteCatalogue(
        code: 'classes.gerer',
        defaut: false,
        delegable: true,
        copieSuperAdmin: false,
        disponible: true,
      ),
    ],
  ),
  RubriqueCapacites(
    rubrique: 'evaluation',
    ordre: 4,
    capacites: <CapaciteCatalogue>[
      CapaciteCatalogue(
        code: 'evaluation.organiser',
        defaut: true,
        delegable: true,
        copieSuperAdmin: false,
        disponible: false,
      ),
      CapaciteCatalogue(
        code: 'evaluation.evaluer',
        defaut: false,
        delegable: true,
        copieSuperAdmin: false,
        disponible: false,
      ),
      CapaciteCatalogue(
        code: 'evaluation.publier',
        defaut: false,
        delegable: true,
        copieSuperAdmin: false,
        disponible: false,
      ),
    ],
  ),
  RubriqueCapacites(
    rubrique: 'argent',
    ordre: 5,
    capacites: <CapaciteCatalogue>[
      CapaciteCatalogue(
        code: 'argent.voir',
        defaut: false,
        delegable: true,
        copieSuperAdmin: false,
        disponible: false,
      ),
      CapaciteCatalogue(
        code: 'argent.encaisser',
        defaut: false,
        delegable: true,
        copieSuperAdmin: true,
        disponible: false,
      ),
      CapaciteCatalogue(
        code: 'argent.rembourser',
        defaut: false,
        delegable: true,
        copieSuperAdmin: true,
        disponible: false,
      ),
      CapaciteCatalogue(
        code: 'argent.tarifs',
        defaut: false,
        delegable: true,
        copieSuperAdmin: true,
        disponible: false,
      ),
      CapaciteCatalogue(
        code: 'argent.annuler_facture',
        defaut: false,
        delegable: true,
        copieSuperAdmin: true,
        disponible: false,
      ),
    ],
  ),
  RubriqueCapacites(
    rubrique: 'messages',
    ordre: 6,
    capacites: <CapaciteCatalogue>[
      CapaciteCatalogue(
        code: 'messages.ecrire_familles',
        defaut: false,
        delegable: true,
        copieSuperAdmin: false,
        disponible: false,
      ),
      CapaciteCatalogue(
        code: 'messages.annoncer',
        defaut: false,
        delegable: true,
        copieSuperAdmin: false,
        disponible: false,
      ),
      CapaciteCatalogue(
        code: 'messages.signalements_contact',
        defaut: false,
        delegable: true,
        copieSuperAdmin: true,
        disponible: true,
      ),
      CapaciteCatalogue(
        code: 'messages.lire_litige',
        defaut: false,
        delegable: false,
        copieSuperAdmin: true,
        disponible: true,
      ),
    ],
  ),
  RubriqueCapacites(
    rubrique: 'equipe',
    ordre: 7,
    capacites: <CapaciteCatalogue>[
      CapaciteCatalogue(
        code: 'equipe.voir',
        defaut: false,
        delegable: true,
        copieSuperAdmin: false,
        disponible: true,
      ),
      CapaciteCatalogue(
        code: 'equipe.inviter',
        defaut: false,
        delegable: true,
        copieSuperAdmin: true,
        disponible: true,
      ),
      CapaciteCatalogue(
        code: 'equipe.capacites',
        defaut: false,
        delegable: false,
        copieSuperAdmin: false,
        disponible: true,
      ),
      CapaciteCatalogue(
        code: 'equipe.attribuer_dossiers',
        defaut: false,
        delegable: true,
        copieSuperAdmin: false,
        disponible: true,
      ),
      CapaciteCatalogue(
        code: 'equipe.prendre_dossier',
        defaut: true,
        delegable: true,
        copieSuperAdmin: false,
        disponible: true,
      ),
      CapaciteCatalogue(
        code: 'equipe.notifications',
        defaut: false,
        delegable: false,
        copieSuperAdmin: false,
        disponible: true,
      ),
    ],
  ),
  RubriqueCapacites(
    rubrique: 'comptes',
    ordre: 8,
    capacites: <CapaciteCatalogue>[
      CapaciteCatalogue(
        code: 'comptes.corriger',
        defaut: false,
        delegable: true,
        copieSuperAdmin: true,
        disponible: true,
      ),
      CapaciteCatalogue(
        code: 'comptes.fusionner',
        defaut: false,
        delegable: true,
        copieSuperAdmin: true,
        disponible: false,
      ),
      CapaciteCatalogue(
        code: 'comptes.supprimer',
        defaut: false,
        delegable: true,
        copieSuperAdmin: true,
        disponible: false,
      ),
      CapaciteCatalogue(
        code: 'comptes.importer',
        defaut: false,
        delegable: true,
        copieSuperAdmin: false,
        disponible: false,
      ),
    ],
  ),
  RubriqueCapacites(
    rubrique: 'reglages',
    ordre: 9,
    capacites: <CapaciteCatalogue>[
      CapaciteCatalogue(
        code: 'reglages.mixite_enfants',
        defaut: false,
        delegable: false,
        copieSuperAdmin: false,
        disponible: true,
      ),
      CapaciteCatalogue(
        code: 'reglages.generaux',
        defaut: false,
        delegable: true,
        copieSuperAdmin: false,
        disponible: false,
      ),
    ],
  ),
];

/// Les codes des capacites par defaut d'un collaborateur.
Set<String> codesParDefaut() => <String>{
  for (final RubriqueCapacites r in catalogueDeTest)
    for (final CapaciteCatalogue c in r.capacites)
      if (c.defaut) c.code,
};

/// Un collaborateur de test, valeurs par defaut sauf [accordees] et [retirees].
Collaborateur collaborateurPourTest(
  String id,
  String prenom,
  String nom, {
  Set<String> accordees = const <String>{},
  Set<String> retirees = const <String>{},
  List<DossierAttribue> dossiers = const <DossierAttribue>[],
  List<DecisionCapacite> historique = const <DecisionCapacite>[],
}) {
  final Set<String> defauts = codesParDefaut();
  bool decide(String c) => accordees.contains(c) || retirees.contains(c);
  final List<CapaciteEffective> valeurs = <CapaciteEffective>[
    for (final RubriqueCapacites r in catalogueDeTest)
      for (final CapaciteCatalogue c in r.capacites)
        CapaciteEffective(
          code: c.code,
          effective: accordees.contains(c.code)
              ? true
              : retirees.contains(c.code)
              ? false
              : defauts.contains(c.code),
          source: accordees.contains(c.code)
              ? SourceCapacite.accordee
              : retirees.contains(c.code)
              ? SourceCapacite.retiree
              : SourceCapacite.defaut,
          decidePar: decide(c.code) ? 'Direction D.' : '',
          le: decide(c.code) ? DateTime.utc(2026, 11, 20) : null,
          motif: accordees.contains(c.code) ? 'Aide aux inscriptions' : '',
        ),
  ];
  return Collaborateur(
    ligne: LigneCollaborateur(
      id: id,
      prenom: prenom,
      nom: nom,
      role: 'associe',
      genre: 'female',
      compte: 'active',
      capacites: valeurs.where((CapaciteEffective v) => v.effective).length,
      dossiers: dossiers.length,
      missions: 0,
      depuisLe: DateTime.utc(2026, 11, 2),
    ),
    capacites: valeurs,
    dossiers: dossiers,
    historique: historique,
  );
}

/// Un collaborateur aux decisions particulieres (captures).
final Collaborateur sara = collaborateurPourTest(
  'p-sara',
  'Sara',
  'Test',
  accordees: <String>{'argent.voir', 'eleves.pause'},
  retirees: <String>{'classes.transferer'},
  dossiers: <DossierAttribue>[
    DossierAttribue(
      id: 'f-1',
      nom: 'Famille Exemple',
      attribueLe: DateTime.utc(2026, 11, 21),
    ),
    DossierAttribue(
      id: 'f-2',
      nom: 'Famille Modele',
      attribueLe: DateTime.utc(2026, 11, 24),
    ),
  ],
  historique: <DecisionCapacite>[
    DecisionCapacite(
      capacite: 'argent.voir',
      donnee: true,
      par: 'Direction D.',
      le: DateTime.utc(2026, 11, 20),
      motif: 'Aide aux inscriptions',
    ),
  ],
);

/// Un second collaborateur, sans decision particuliere.
final Collaborateur omar = collaborateurPourTest('p-omar', 'Omar', 'Test');

/// Une invitation en cours.
final InvitationCollaborateur invitationDeTest = InvitationCollaborateur(
  id: 'i-1',
  nom: 'Yasmine',
  courriel: 'yasmine@example.test',
  expireLe: DateTime.utc(2026, 12, 6),
  capacitesPrevues: const <String>['inscriptions.voir', 'eleves.voir'],
);

/// Le routage de depart (contrat §3.5).
const List<RoutageNotification> routageDeTest = <RoutageNotification>[
  RoutageNotification(
    evenement: 'admission_recue',
    capacite: 'inscriptions.decider',
    mode: ModeRoutage.responsablePuisCapacite,
    copieSuperAdmin: false,
  ),
  RoutageNotification(
    evenement: 'fuite_signalee',
    capacite: 'messages.signalements_contact',
    mode: ModeRoutage.tousCapacite,
    copieSuperAdmin: true,
  ),
  RoutageNotification(
    evenement: 'depart_enregistre_equipe',
    capacite: 'eleves.enregistrer_depart',
    mode: ModeRoutage.responsablePuisCapacite,
    copieSuperAdmin: false,
  ),
  RoutageNotification(
    evenement: 'paiement_en_retard',
    capacite: 'argent.voir',
    mode: ModeRoutage.superAdminSeul,
    copieSuperAdmin: false,
    actif: false,
  ),
];

/// Un geste recu par le faux.
class GesteRecu {
  /// Cree la trace.
  const GesteRecu(this.nom, this.valeurs);

  /// `inviter`, `donner`, `retirer`, `regler`, `attribuer`, `routage`.
  final String nom;

  /// Les parametres recus.
  final Map<String, Object?> valeurs;
}

/// Le faux port.
class FauxEquipeDirection implements PortEquipeDirection {
  /// Cree le faux.
  FauxEquipeDirection({
    List<Collaborateur>? collaborateurs,
    this.invitations = const <InvitationCollaborateur>[],
    this.routages = routageDeTest,
    this.mesFamilles = const <MarqueFamille>[
      MarqueFamille(id: 'f-1', nom: 'Famille Exemple', membres: 2, couleur: 0),
    ],
    this.invitables = const <PersonneInvitable>[],
    this.donneesInviter = const <String, Object?>{},
    this.donneesRepondre = const <String, Object?>{},
    this.monInvitationDeTest,
    this.retenue,
    this.erreurLecture,
    this.erreurGeste,
  }) : collaborateurs = collaborateurs ?? <Collaborateur>[sara, omar];

  /// Les collaborateurs.
  final List<Collaborateur> collaborateurs;

  /// Les invitations.
  final List<InvitationCollaborateur> invitations;

  /// Les reglages de notification.
  final List<RoutageNotification> routages;

  /// Les personnes deja inscrites que la recherche peut trouver.
  final List<PersonneInvitable> invitables;

  /// L'invitation en attente de la personne connectee, ou `null`.
  final MonInvitationEquipe? monInvitationDeTest;

  /// Ce que `inviter` rend dans `donnees` (`basculee` : l'adresse etait un compte).
  final Map<String, Object?> donneesInviter;

  /// Ce que `repondreInvitation` rend dans `donnees` (`mission` : la mission
  /// rattachee, accordee ou non, et pourquoi).
  final Map<String, Object?> donneesRepondre;

  /// Les dossiers de la personne connectee.
  final List<MarqueFamille> mesFamilles;

  /// Tant qu'il n'est pas complete, toute lecture attend.
  final Completer<void>? retenue;

  /// Leve a chaque lecture.
  final Exception? erreurLecture;

  /// Leve a chaque geste (apres l'avoir enregistre).
  final Exception? erreurGeste;

  /// Ce que le port a recu.
  final List<GesteRecu> gestes = <GesteRecu>[];

  Future<T> _lire<T>(T Function() v) async {
    if (retenue != null) await retenue!.future;
    if (erreurLecture != null) throw erreurLecture!;
    return v();
  }

  Future<ReponseGeste> _geste(String nom, Map<String, Object?> v) async {
    gestes.add(GesteRecu(nom, v));
    if (erreurGeste != null) throw erreurGeste!;
    return const ReponseGeste(ok: true, code: 'fait');
  }

  @override
  Future<List<RubriqueCapacites>> catalogue() => _lire(() => catalogueDeTest);

  @override
  Future<EquipeDirection> lister() => _lire(
    () => EquipeDirection(
      collaborateurs: <LigneCollaborateur>[
        for (final Collaborateur c in collaborateurs) c.ligne,
      ],
      invitations: invitations,
    ),
  );

  @override
  Future<Collaborateur?> lire(String profil) => _lire(() {
    for (final Collaborateur c in collaborateurs) {
      if (c.ligne.id == profil) return c;
    }
    return null;
  });

  @override
  Future<ReponseGeste> inviter(
    String courriel,
    String nom, {
    List<String>? capacites,
    MissionDemandee? mission,
    required String motif,
    required String cle,
  }) async {
    final ReponseGeste r = await _geste('inviter', <String, Object?>{
      'courriel': courriel,
      'nom': nom,
      'capacites': capacites,
      'mission': mission?.versJson(),
      'motif': motif,
      'cle': cle,
    });
    return ReponseGeste(ok: r.ok, code: r.code, donnees: donneesInviter);
  }

  @override
  Future<List<PersonneInvitable>> chercherInvitables(String recherche) {
    gestes.add(GesteRecu('chercher', <String, Object?>{'q': recherche}));
    return _lire(
      () => <PersonneInvitable>[
        for (final PersonneInvitable p in invitables)
          if ('${p.nomComplet} ${p.matricule}'.toLowerCase().contains(
            recherche.toLowerCase(),
          ))
            p,
      ],
    );
  }

  @override
  Future<ReponseGeste> inviterInscrit(
    String profil, {
    List<String>? capacites,
    MissionDemandee? mission,
    required String motif,
    required String cle,
  }) => _geste('inviterInscrit', <String, Object?>{
    'profil': profil,
    'capacites': capacites,
    'mission': mission?.versJson(),
    'motif': motif,
    'cle': cle,
  });

  @override
  Future<ReponseGeste> revoquerInvitationCompte(
    String invitation, {
    required String motif,
    required String cle,
  }) => _geste('revoquerInvitationCompte', <String, Object?>{
    'invitation': invitation,
    'motif': motif,
    'cle': cle,
  });

  @override
  Future<MonInvitationEquipe?> monInvitation() =>
      _lire(() => monInvitationDeTest);

  @override
  Future<ReponseGeste> repondreInvitation(
    String invitation, {
    required bool accepter,
    required String cle,
  }) async {
    final ReponseGeste r = await _geste('repondreInvitation', <String, Object?>{
      'invitation': invitation,
      'accepter': accepter,
      'cle': cle,
    });
    return ReponseGeste(ok: r.ok, code: r.code, donnees: donneesRepondre);
  }

  @override
  Future<ReponseGeste> donner(
    String profil,
    String code, {
    required String motif,
    required String cle,
  }) => _geste('donner', <String, Object?>{
    'profil': profil,
    'code': code,
    'motif': motif,
    'cle': cle,
  });

  @override
  Future<ReponseGeste> retirer(
    String profil,
    String code, {
    required String motif,
    required String cle,
  }) => _geste('retirer', <String, Object?>{
    'profil': profil,
    'code': code,
    'motif': motif,
    'cle': cle,
  });

  @override
  Future<ReponseGeste> regler(
    String profil, {
    required List<String> accordees,
    required List<String> retirees,
    required String motif,
    required String cle,
  }) => _geste('regler', <String, Object?>{
    'profil': profil,
    'accordees': accordees,
    'retirees': retirees,
    'motif': motif,
    'cle': cle,
  });

  @override
  Future<ReponseGeste> attribuerDossier(
    String foyer,
    String? responsable, {
    required String motif,
    required String cle,
  }) => _geste('attribuer', <String, Object?>{
    'foyer': foyer,
    'responsable': responsable,
    'motif': motif,
    'cle': cle,
  });

  @override
  Future<PageCurseur<MarqueFamille>> mesDossiers({String? curseur}) => _lire(
    () => PageCurseur<MarqueFamille>(
      lignes: mesFamilles,
      total: mesFamilles.length,
      suivant: null,
      taille: mesFamilles.length,
    ),
  );

  @override
  Future<List<RoutageNotification>> routage() => _lire(() => routages);

  @override
  Future<ReponseGeste> reglerRoutage(
    String evenement,
    ModeRoutage mode,
    bool copieSuperAdmin, {
    required String motif,
    required String cle,
  }) => _geste('routage', <String, Object?>{
    'evenement': evenement,
    'mode': mode.code,
    'copie': copieSuperAdmin,
    'motif': motif,
    'cle': cle,
  });
}
