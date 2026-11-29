import '../gestion_eleves/capacites_direction.dart';
import '../gestion_eleves/capacites_effectives.dart' show capacitesToutes;
import '../gestion_eleves/porte_bureau.dart' show pageBureauPermise;
import '../i18n/strings.g.dart';
import '../icons/app_icons.dart';
import '../router/routes.dart';
import '../router/routes_gestion_eleves.dart';

/// Un domaine de premier niveau du panneau admin (gel d'architecture,
/// `docs/archive/2026-09-pre-remise-a-plat/architecture/ADMIN_IA_AUDIT.md`).
///
/// Dix domaines au plus (onze avec Direction, reserve) : la sidebar admin ne contient jamais rien de plus
/// granulaire que cette liste, quel que soit le nombre d'ecrans qu'elle
/// recouvre. Decision du directeur du 28/11/2026 (DECISIONS C4, etude §9,
/// CONTRAT-V1 §4.5) : le domaine melange « Personnes » cede la place a
/// Inscriptions, Eleves et familles, Classes et Equipe, dans l'ordre du
/// travail ; Operations garde le reste. Voir [domainesAdmin].
enum AdminDomaine {
  /// Le centre de commande (`ADM-01`). Racine `/admin`.
  accueil,

  /// Les demandes des familles et des eleves adultes (GESTION-ELEVES).
  inscriptions,

  /// Les eleves et leurs familles (GESTION-ELEVES).
  elevesFamilles,

  /// Les classes, leur planning et les classes a ouvrir (sorti d'Operations).
  classes,

  /// L'equipe : direction, candidats et enseignants.
  equipe,

  /// Groupes pedagogiques (fonction primaire depuis le pivot du 19 septembre
  /// 2026, migration `0017`), regroupements des demandes et demandes
  /// (reaffectation, regles).
  operations,

  /// Ancien domaine melange, retire de la barre (V1-MENAGE le supprimera) :
  /// ses pages sont rangees dans les quatre domaines ci-dessus
  /// ([domaineAffiche]).
  personnes,

  /// Diagnostics de placement, progression, evaluations, programme
  /// pedagogique versionne et controle qualite -- cinq fonctions livrees le
  /// 19 septembre 2026. Les regles individuelles operationnelles (ADM-06)
  /// restent sous Operations, distinctes des exceptions pedagogiques de ce
  /// domaine.
  pedagogie,

  /// Vue globale et politiques commerciales (FI-1b, guide Finance V4 du
  /// directeur, 02/10/2026), routes du contrat metier
  /// `docs/archive/2026-09-pre-remise-a-plat/architecture/ADMIN_FINANCE_CONFIGURATION.md`.
  /// Sans port branche, chaque onglet dit « Pas encore disponible ».
  finance,

  /// Regles globales du systeme -- distinctes de Finance par nature, jamais
  /// par ecran d'origine (contrat metier du 19 septembre 2026,
  /// `docs/archive/2026-09-pre-remise-a-plat/architecture/ADMIN_FINANCE_CONFIGURATION.md`). Trois fonctions
  /// livrees le 19 septembre 2026 : Regles, Fonctionnalites, Conservation
  /// des donnees. Academie, Classe en ligne, Notifications et Localisation
  /// restent a construire (schema absent ou RPC d'ecriture manquante).
  configuration,

  /// Journal d'audit et acces des agents IA.
  securite,

  /// Reserve. Visible seulement selon permissions -- qui n'existent pas
  /// encore, voir `SessionState.peutVoirDirection`.
  direction,
}

/// Les pages que la barre ouvre pour Eleves, Familles et Equipe **tant que les
/// pages de GESTION-ELEVES ne sont pas enregistrees** (decision du pilote,
/// 29/11/2026 : aucun lien mort). Les lots ELEVES-FAMILLES et EQUIPE
/// remplacent ces trois cibles par `RoutesGestionEleves.eleves`, `.familles` et
/// `.equipe` en enregistrant leurs routes.
const String cibleEleves = RoutesGestionEleves.eleves;

/// Voir [cibleEleves].
const String cibleFamilles = RoutesGestionEleves.familles;

/// Voir [cibleEleves].
const String cibleEquipe = Routes.adminPersonnes;

/// La page de l'equipe de la direction (collaborateurs, capacites, alertes).
const String cibleEquipeDirection = RoutesGestionEleves.equipe;

/// Ce qu'un domaine porte pour se rendre dans la sidebar et le routeur.
extension AdminDomaineX on AdminDomaine {
  /// Le libelle affiche.
  String get libelle => switch (this) {
    AdminDomaine.accueil => t.nav.admin.accueil,
    AdminDomaine.inscriptions => t.nav.admin.inscriptions,
    AdminDomaine.elevesFamilles => t.nav.admin.elevesFamilles,
    AdminDomaine.classes => t.nav.admin.classes,
    AdminDomaine.equipe => t.nav.admin.equipe,
    AdminDomaine.operations => t.nav.admin.operations,
    AdminDomaine.personnes => t.nav.admin.personnes,
    AdminDomaine.pedagogie => t.nav.admin.pedagogie,
    AdminDomaine.finance => t.nav.admin.finance,
    AdminDomaine.configuration => t.nav.admin.configuration,
    AdminDomaine.securite => t.nav.admin.securite,
    AdminDomaine.direction => t.nav.admin.direction,
  };

  /// L'icone du domaine.
  AppIcon get icone => switch (this) {
    AdminDomaine.accueil => AppIcons.tableauDeBord,
    AdminDomaine.inscriptions => AppIcons.dossiers,
    AdminDomaine.elevesFamilles => AppIcons.eleves,
    AdminDomaine.classes => AppIcons.classes,
    AdminDomaine.equipe => AppIcons.profil,
    AdminDomaine.operations => AppIcons.attribution,
    AdminDomaine.personnes => AppIcons.profil,
    AdminDomaine.pedagogie => AppIcons.pedagogie,
    AdminDomaine.finance => AppIcons.finance,
    AdminDomaine.configuration => AppIcons.reglages,
    AdminDomaine.securite => AppIcons.controleQualite,
    AdminDomaine.direction => AppIcons.direction,
  };

  /// La route de domaine cible, ou `null` quand aucune fonction n'est encore
  /// livree.
  ///
  /// **Nul, jamais un ecran vide** : l'audit interdit explicitement de
  /// construire une page pour remplir le chrome d'un domaine sans fonction
  /// reelle. La sidebar montre le libelle, inerte, jusqu'a ce qu'un ecran
  /// existe -- voir `AdminShell`.
  ///
  /// Pour Operations, Personnes, Pedagogie, Configuration et Securite et
  /// audit, cette route est la racine du domaine : elle redirige vers sa
  /// fonction primaire (jamais une seconde page) -- voir les redirections
  /// d'`app_router.dart`. Pour Operations, Personnes et Securite et audit,
  /// la fonction secondaire reste atteinte depuis l'Accueil ; Pedagogie et
  /// Configuration, elles, montrent leurs fonctions pairs via
  /// `SousNavigationDomaine`, jamais depuis un second niveau de la sidebar.
  String? get chemin => switch (this) {
    AdminDomaine.accueil => Routes.admin,
    AdminDomaine.inscriptions => RoutesGestionEleves.inscriptions,
    AdminDomaine.elevesFamilles => cibleEleves,
    // Les classes gardent leurs adresses en vague 1 (CONTRAT-V1 §4.4).
    AdminDomaine.classes => Routes.adminOperationsGroupes,
    AdminDomaine.equipe => cibleEquipe,
    AdminDomaine.operations => Routes.adminOperations,
    AdminDomaine.personnes => Routes.adminPersonnes,
    AdminDomaine.pedagogie => Routes.adminPedagogie,
    AdminDomaine.configuration => Routes.adminConfiguration,
    AdminDomaine.securite => Routes.adminSecuriteAudit,
    AdminDomaine.finance => Routes.adminFinance,
    AdminDomaine.direction => null,
  };

  /// Vrai quand le domaine a une fonction reelle, livree et atteignable.
  bool get actif => chemin != null;
}

/// Les domaines visibles dans la sidebar admin, dans l'ordre impose :
/// Accueil, Inscriptions, Eleves et familles, Classes, Equipe, Operations,
/// Pedagogie, Finance, Configuration, Securite et audit (CONTRAT-V1 §4.5).
///
/// La liste se calcule depuis les capacites ([capacites]) : un domaine de la
/// gestion des eleves n'est montre qu'a qui a la capacite de le voir ;
/// Operations, Pedagogie, Finance, Configuration et Securite sont ceux du
/// super administrateur. [capacites] nul vaut « toutes » (le role `admin`).
/// Direction ne parait meme pas tant que [voitDirection] ne l'accorde pas
/// (regle 6 de l'audit).
List<AdminDomaine> domainesAdmin({
  required bool voitDirection,
  CapacitesDirection? capacites,
}) {
  final CapacitesDirection c = capacites ?? capacitesToutes;
  final bool tout = c.superAdministrateur;
  return <AdminDomaine>[
    AdminDomaine.accueil,
    if (c.a(CapaciteDirection.inscriptionsVoir)) AdminDomaine.inscriptions,
    if (c.a(CapaciteDirection.elevesVoir)) AdminDomaine.elevesFamilles,
    if (c.a(CapaciteDirection.classesVoir)) AdminDomaine.classes,
    if (c.a(CapaciteDirection.equipeVoir)) AdminDomaine.equipe,
    if (tout) ...<AdminDomaine>[
      AdminDomaine.operations,
      AdminDomaine.pedagogie,
      AdminDomaine.finance,
      AdminDomaine.configuration,
      AdminDomaine.securite,
    ],
    if (voitDirection) AdminDomaine.direction,
  ];
}

/// Le domaine que la barre allume pour [domaine] sur la page [chemin].
///
/// L'ancien domaine « Personnes » et les pages de classes d'« Operations »
/// sont rangees dans les nouveaux domaines (CONTRAT-V1 §4.5) sans toucher aux
/// routes : Comptes allume Eleves et familles, Candidatures, Enseignants et
/// l'equipe de recrutement allument Equipe, Invitations et la liste des
/// demandes allument Inscriptions ; Classes, Classes a ouvrir et Planning
/// allument Classes.
AdminDomaine? domaineAffiche(AdminDomaine? domaine, String? chemin) {
  if (domaine == null || chemin == null) return domaine;
  bool sous(String base) => chemin == base || chemin.startsWith('$base/');
  if (domaine == AdminDomaine.personnes) {
    if (sous(Routes.adminPersonnesInvitations) ||
        sous(Routes.adminPersonnesAdmissions) ||
        sous(Routes.adminPersonnesImport)) {
      return AdminDomaine.inscriptions;
    }
    if (chemin == Routes.adminPersonnes ||
        sous(Routes.adminPersonnesCandidatures) ||
        sous(Routes.adminPersonnesEnseignants) ||
        sous(Routes.adminPersonnesDossiers)) {
      return AdminDomaine.equipe;
    }
    return AdminDomaine.elevesFamilles;
  }
  if (domaine == AdminDomaine.operations &&
      (sous(Routes.adminOperationsGroupes) ||
          sous(Routes.adminOperationsRegroupements) ||
          sous(Routes.adminOperationsPlanning))) {
    return AdminDomaine.classes;
  }
  return domaine;
}

/// Les domaines d'un associe (collaborateur) calcules par ses capacites
/// (decision du pilote, 29/11/2026), ou `null` : sans capacites lues (la lecture
/// echoue, ou elle ne rend rien), l'associe garde l'ancienne coquille, une seule
/// page, jamais enferme et jamais avec plus de droits. Equipe est toujours
/// montre, pour que les candidatures restent atteignables s'il les avait.
List<AdminDomaine>? domainesDeLAssocie(CapacitesDirection? capacites) {
  if (capacites == null || capacites.vide) return null;
  final List<AdminDomaine> permis = domainesAdmin(
    voitDirection: false,
    capacites: capacites,
  );
  return <AdminDomaine>[
    for (final AdminDomaine d in domainesAdmin(voitDirection: false))
      if (permis.contains(d) || d == AdminDomaine.equipe) d,
  ];
}

/// Les pages montrees a un associe, domaine par domaine : celles de [tous]
/// pour ses domaines, sauf Equipe, ou seules les candidatures restent quand il
/// n'a pas `equipe.voir`.
Map<AdminDomaine, List<SousLien>> sousLiensDeLAssocie(
  CapacitesDirection capacites,
  Map<AdminDomaine, List<SousLien>> tous,
) {
  final List<AdminDomaine> domaines = domainesDeLAssocie(capacites) ?? const [];
  return <AdminDomaine, List<SousLien>>{
    for (final AdminDomaine d in domaines)
      if (d == AdminDomaine.equipe &&
          !capacites.a(CapaciteDirection.equipeVoir))
        d: <SousLien>[
          (
            libelle: t.admin.candidatures.titre,
            chemin: Routes.adminPersonnesCandidatures,
          ),
        ]
      else if (tous[d] != null)
        d: <SousLien>[
          for (final SousLien l in tous[d]!)
            // Contacts masques : seulement avec sa capacite.
            if (l.chemin != RoutesGestionEleves.contactsMasques ||
                capacites.a(CapaciteDirection.messagesSignalementsContact))
              l,
        ],
  };
}

/// Les domaines montres a un enseignant ou a un comptable qui porte des
/// capacites d'equipe (V1-EQUIPE-INVITER-EXISTANT) : seulement les rubriques
/// que ses capacites ouvrent, jamais l'Accueil ni un domaine du super
/// administrateur. Vide tant que ses capacites ne se lisent pas.
List<AdminDomaine> domainesDuBureau(CapacitesDirection? capacites) {
  if (capacites == null || capacites.vide) return const <AdminDomaine>[];
  return <AdminDomaine>[
    for (final AdminDomaine d in domainesAdmin(
      voitDirection: false,
      capacites: capacites,
    ))
      if (d == AdminDomaine.inscriptions ||
          d == AdminDomaine.elevesFamilles ||
          d == AdminDomaine.classes ||
          d == AdminDomaine.equipe)
        d,
  ];
}

/// Les pages montrees a cette personne : celles de [tous] que ses capacites
/// ouvrent, domaine par domaine (la meme regle que le routeur).
Map<AdminDomaine, List<SousLien>> sousLiensDuBureau(
  CapacitesDirection capacites,
  Map<AdminDomaine, List<SousLien>> tous,
) => <AdminDomaine, List<SousLien>>{
  for (final AdminDomaine d in domainesDuBureau(capacites))
    if (tous[d] != null)
      d: <SousLien>[
        for (final SousLien l in tous[d]!)
          if (pageBureauPermise(capacites, l.chemin)) l,
      ],
};

/// Les cibles de la recherche rapide de la barre superieure admin : les
/// domaines qui ont une route reelle.
///
/// **Une recherche de navigation, pas une recherche metier** : aucune donnee
/// n'est interrogee, seulement des libelles fixes et leurs routes -- ce
/// qu'une coquille a le droit de faire, rien de plus. Un domaine sans
/// fonction (Direction) n'y figure pas : il n'a pas de route a trouver.
///
/// Les Communications (sous Operations, QUESTIONS Q4) et Le Studio (action de
/// l'en-tete, Q1) s'y ajoutent apres les domaines : ce ne sont pas des
/// domaines, mais des ecrans qu'aucun libelle de domaine ne nomme (COM-F).
///
/// [studio] faux retire Le Studio quand il n'a pas de serveur
/// (PORTS-DIRECTION, `studioOuvertProvider`).
List<({String libelle, String chemin})> ciblesRechercheAdmin({
  required bool voitDirection,
  bool studio = true,
  CapacitesDirection? capacites,
}) => <({String libelle, String chemin})>[
  for (final AdminDomaine domaine in domainesAdmin(
    voitDirection: voitDirection,
    capacites: capacites,
  ))
    if (domaine.chemin case final String chemin)
      (libelle: domaine.libelle, chemin: chemin),
  (
    libelle: t.com.socle.navigation.communications,
    chemin: Routes.adminOperationsCommunications,
  ),
  if (studio)
    (libelle: t.com.socle.navigation.studio, chemin: Routes.adminStudio),
  // CHIFFRES-ACADEMIE : trouvable a toutes les largeurs, telephone compris.
  (libelle: t.admin.chiffres.lien, chemin: Routes.adminOperationsChiffres),
];

/// Les cinq fonctions pairs du domaine Pedagogie, dans l'ordre d'affichage
/// impose par la mission -- Diagnostics, Progression, Evaluations,
/// Programmes, Qualite -- jamais l'ordre de construction technique (qui a
/// suivi la dependance au programme : Programmes d'abord, Qualite en
/// dernier). Consommee par `SousNavigationDomaine` dans chacun des cinq
/// ecrans.
List<({String libelle, String chemin})>
ongletsPedagogie() => <({String libelle, String chemin})>[
  (
    libelle: t.admin.diagnostics.titre,
    chemin: Routes.adminPedagogieDiagnostics,
  ),
  (
    libelle: t.admin.progression.titre,
    chemin: Routes.adminPedagogieProgression,
  ),
  (
    libelle: t.admin.evaluations.titre,
    chemin: Routes.adminPedagogieEvaluations,
  ),
  (libelle: t.admin.programmes.titre, chemin: Routes.adminPedagogieProgrammes),
  // CAP29-0 : la bibliotheque est la 6e fonction de Pedagogie, apres
  // Programmes et avant Qualite (aucun neuvieme domaine).
  (
    libelle: t.admin.bibliotheque.titre,
    chemin: Routes.adminPedagogieBibliotheque,
  ),
  (libelle: t.admin.qualite.titre, chemin: Routes.adminPedagogieQualite),
  // CALENDRIER-ET-PAUSES (12/11/2026) : la 7e et derniere fonction du
  // domaine (ONGLETS-1 : sept au plus) ; les pauses y sont une section.
  (libelle: t.calendrier.titre, chemin: Routes.adminPedagogieCalendrier),
];

/// Les quatre fonctions pairs du domaine Finance, dans l'ordre du guide
/// Finance V4 §2 et des maquettes 09 et 10 : Vue globale, puis Politiques
/// commerciales (revue FI-1a, `17_finance/UX_REVIEW_08_FINANCE.md:91`, :297),
/// puis **Reserve et delegation** (Comptable V1, CPT-F : la politique de la
/// Reserve strategique et la delegation financiere, spec Finance
/// operationnelle §37 ; `UX_REVIEW_FINANCE_COMPTABLE_L0.md` §5.9), puis
/// **A valider** (CPT-VAL-1, decision Q-8 = (a) du 05/10 : les demandes du
/// Comptable, valider ou refuser avec motif).
/// Les politiques vivent sous Finance, pas sous Configuration : une
/// politique commerciale est financiere par nature (contrat metier) ; la
/// Reserve et la delegation sont de la gouvernance de tresorerie, un onglet
/// de plus dans le meme domaine, jamais un second systeme Finance.
/// Consommee par `SousNavigationDomaine` dans l'en-tete de `FinancePage`.
List<({String libelle, String chemin})>
ongletsFinance() => <({String libelle, String chemin})>[
  (libelle: t.admin.finance.vueGlobale, chemin: Routes.adminFinance),
  (libelle: t.admin.finance.politiques, chemin: Routes.adminFinancePolitiques),
  (
    libelle: t.admin.finance.reserveDelegation,
    chemin: Routes.adminFinanceReserveDelegation,
  ),
  // CPT-VAL-1 (decision Q-8 = (a) du 05/10) : les demandes du Comptable.
  (libelle: t.admin.finance.aValider, chemin: Routes.adminFinanceAValider),
  // FAC-C-01 (passation du 17/10, point 3) : les paiements recus.
  (libelle: t.admin.finance.paiements, chemin: Routes.adminFinancePaiements),
  // Directeur, 31/10/2026 : la direction voit la paie avec son compte.
  (libelle: t.admin.finance.paieEnseignants, chemin: Routes.adminFinancePaie),
];

/// Les fonctions livrees du domaine Configuration, dans l'ordre du contrat
/// metier (`docs/archive/2026-09-pre-remise-a-plat/architecture/ADMIN_FINANCE_CONFIGURATION.md`) parmi les
/// sept qu'il liste. **Seules celles construites y figurent** : Academie,
/// Classe en ligne, Notifications et Localisation n'ont ni route ni ecran --
/// les y lister ferait echouer la navigation au clic, exactement ce que
/// l'audit interdit pour un domaine sans fonction reelle. Cette liste
/// grandit lot par lot (`CFG-02`, `CFG-03`), jamais d'un coup comme
/// Pedagogie.
///
/// [politiqueRevueKyc] ajoute l'onglet de la politique de genre (AD-9) ; il
/// ne vaut vrai que pour la capacite Super Admin lue par le port.
List<({String libelle, String chemin})> ongletsConfiguration({
  bool politiqueRevueKyc = false,
}) => <({String libelle, String chemin})>[
  (libelle: t.admin.regles.titre, chemin: Routes.adminConfigurationRegles),
  (
    libelle: t.admin.fonctionnalites.titre,
    chemin: Routes.adminConfigurationFonctionnalites,
  ),
  (
    libelle: t.admin.conservationDonnees.titre,
    chemin: Routes.adminConfigurationConservationDonnees,
  ),
  if (politiqueRevueKyc)
    (
      libelle: t.admin.politiqueRevueKyc.titre,
      chemin: Routes.adminConfigurationPolitiqueRevueKyc,
    ),
  // PE : toujours le dernier onglet (apres la politique KYC quand elle existe).
  (
    libelle: t.admin.protectionEnfants.titre,
    chemin: Routes.adminConfigurationProtectionEnfants,
  ),
];

/// Les deux fonctions pairs du domaine Operations (AD-X) : l'Espace de
/// traitement (`ADM-18`, image ADMIN-SHELL-02), racine du domaine, et les
/// Classes (`ADM-09`, image ADMIN-SHELL-03). Regroupements et Demandes restent
/// des fonctions secondaires, atteintes depuis l'Accueil et depuis la file.
/// Consommee par `SousNavigationDomaine` dans l'en-tete des deux ecrans.
List<({String libelle, String chemin})> ongletsOperations() =>
    <({String libelle, String chemin})>[
      (
        libelle: t.admin.traitement.titre,
        chemin: Routes.adminOperationsTraitement,
      ),
      (libelle: t.admin.groupes.titre, chemin: Routes.adminOperationsGroupes),
    ];

/// PERSONNES-UNE-PAGE, etape (e) (pilote, 21/11/2026) : ce que la barre
/// laterale montre sous « Personnes ». La page unique porte les listes de
/// personnes ; il ne reste ici que les outils qui n'en sont pas une.
List<({String libelle, String chemin})> outilsPersonnes() =>
    <({String libelle, String chemin})>[
      (
        libelle: t.admin.importInscriptions.onglet,
        chemin: Routes.adminPersonnesImport,
      ),
      (
        libelle: t.admin.suppressions.onglet,
        chemin: Routes.adminPersonnesSuppressions,
      ),
    ];

/// Toutes les pages d'Operations, celles du panneau de la direction
/// (`sousLiensAdmin`), pour le selecteur de pages des ecrans d'Operations.
///
/// CHIFFRES-ACADEMIE (directeur, 21/11/2026, telephone en portrait) : le
/// panneau ne s'affiche pas sur un ecran etroit, et le selecteur ne montrait
/// que Traitement et Classes ; les huit autres pages, dont « Les chiffres de
/// l'academie », n'etaient atteignables qu'en paysage.
List<SousLien> pagesOperations() {
  final Map<AdminDomaine, List<SousLien>> liens = sousLiensAdmin();
  final List<SousLien> operations =
      liens[AdminDomaine.operations] ?? ongletsOperations();
  // GESTION-ELEVES : les classes ont leur domaine dans la barre, mais leurs
  // pages restent dans le selecteur de pages d'Operations (telephone), qui
  // n'a pas de panneau.
  return <SousLien>[
    ...operations,
    for (final SousLien l in liens[AdminDomaine.classes] ?? const <SousLien>[])
      if (!l.chemin.contains('?')) l,
  ];
}

/// Les deux fonctions pairs du domaine Personnes : Dossiers a valider
/// (`ADM-02`) et Comptes (`ADM-08`), modification UX n°1. Consommee par
/// `SousNavigationDomaine` dans l'en-tete des deux ecrans.
List<({String libelle, String chemin})>
ongletsPersonnes() => <({String libelle, String chemin})>[
  (libelle: t.dossiers.titre, chemin: Routes.adminPersonnesDossiers),
  (libelle: t.admin.comptes.titre, chemin: Routes.adminPersonnesComptes),
  // ADM-20 : la file des candidatures prend le rang de l'onglet Invitations
  // (DEC:27, pas de septieme onglet). La page des invitations reste
  // atteignable par un lien de la file (CAND-F01).
  (
    libelle: t.admin.candidatures.titre,
    chemin: Routes.adminPersonnesCandidatures,
  ),
  // BACK-FRONT-REPRISE-1 : la file des reprises de foyer.
  (libelle: t.reprisesAdmin.onglet, chemin: Routes.adminPersonnesReprises),
  // IMM-ACCUEIL-FRONT : l'import des inscriptions actuelles.
  (
    libelle: t.admin.importInscriptions.onglet,
    chemin: Routes.adminPersonnesImport,
  ),
  // CPT-SUPPR-EXPORT : les demandes de suppression de compte.
  (
    libelle: t.admin.suppressions.onglet,
    chemin: Routes.adminPersonnesSuppressions,
  ),
  // LP-2 (16/11/2026) : la liste des enseignants, pour toute leur vie. Placee
  // avant Invitations pour ne decaler aucun index code en dur (Suppressions
  // = 5, Admissions = derniere).
  (
    libelle: t.admin.listeEnseignants.titre,
    chemin: Routes.adminPersonnesEnseignants,
  ),
  // I1 (02/11/2026, UX-015) : la page des invitations revient dans les
  // sections, juste avant les admissions (qui restent la derniere : leur
  // index se lit `length - 1`), sans decaler les index des autres pages.
  // Huitieme section : `SelecteurSection` passe en menu (ONGLETS-1).
  (
    libelle: t.recrutement.invitations.onglet,
    chemin: Routes.adminPersonnesInvitations,
  ),
  // Admission, lot C : les demandes d'admission, en dernier pour ne pas
  // decaler les index des autres onglets.
  // NAV-SOUS-LIENS (point 3) : « Demandes » seul se confondait avec les
  // demandes des familles d'Operations ; le libelle dit lesquelles.
  (
    libelle: t.nav.admin.sousLiens.admissions,
    chemin: Routes.adminPersonnesAdmissions,
  ),
];

/// Les deux fonctions pairs du domaine Securite et audit : le Journal et
/// l'historique des observations (complement observation du mandat Tuteur
/// V1, section 8 ; mapping des routes, ligne C4). Les acces des agents IA
/// restent une fonction secondaire atteinte depuis l'Accueil.
///
/// Consommee par `SousNavigationDomaine` dans l'en-tete des deux ecrans : le
/// Journal (lot E, `journal_page.dart`) et l'historique des observations (lot
/// E, `observations_admin_page.dart`).
List<({String libelle, String chemin})>
ongletsSecurite() => <({String libelle, String chemin})>[
  (libelle: t.admin.journal.titre, chemin: Routes.adminSecuriteAuditJournal),
  (
    libelle: t.admin.observations.titre,
    chemin: Routes.adminSecuriteAuditObservations,
  ),
  // ECHELLE-CTRL-DIRECT-1 : le tirage des controles (regles et
  // historique), la direction seule.
  (libelle: t.admin.tirage.titre, chemin: Routes.adminSecuriteAuditTirages),
];

/// Les trois onglets pairs de l'Administration des communications, sous
/// Operations (QUESTIONS Q4) : Annonces, Moderation, Messages, dans cet
/// ordre. Consommee par `SousNavigationDomaine` dans l'en-tete de l'ecran ;
/// aucun neuvieme domaine, aucun second niveau de barre (COM-F).
List<({String libelle, String chemin})> ongletsCommunications() =>
    <({String libelle, String chemin})>[
      (
        libelle: t.com.socle.navigation.ongletAnnonces,
        chemin: Routes.adminCommunicationsAnnonces,
      ),
      (
        libelle: t.com.socle.navigation.ongletModeration,
        chemin: Routes.adminCommunicationsModeration,
      ),
      (
        libelle: t.com.socle.navigation.ongletMessages,
        chemin: Routes.adminCommunicationsMessages,
      ),
    ];

/// PORTS-DIRECTION (pilote, 11/11/2026) : les onglets montres, sans ceux dont
/// le serveur manque, et l'index de l'onglet actif dans cette liste.
///
/// [tous] suit l'ordre de son enumeration (Finance, Communications) ;
/// [indexActif] est l'index de l'onglet ouvert dans [tous] ; [fermes] les
/// index a retirer. L'onglet ouvert reste toujours montre, pour que la
/// sous-navigation ne perde jamais sa page (une adresse tapee a la main).
({List<({String libelle, String chemin})> onglets, int indexActif})
ongletsOuverts(
  List<({String libelle, String chemin})> tous, {
  required int indexActif,
  required Set<int> fermes,
}) {
  final List<({String libelle, String chemin})> onglets =
      <({String libelle, String chemin})>[
        for (final (int i, ({String libelle, String chemin}) o) in tous.indexed)
          if (i == indexActif || !fermes.contains(i)) o,
      ];
  return (onglets: onglets, indexActif: onglets.indexOf(tous[indexActif]));
}

/// Un sous-lien du panneau de la direction : une page d'un domaine.
typedef SousLien = ({String libelle, String chemin});

/// NAV-SOUS-LIENS (14/11/2026, regle 19 des consignes du directeur) : les
/// trois sections du panneau de la direction, dans l'ordre des domaines.
/// Des titres de groupe sobres (Apple HIG « Sidebars », Material 3
/// « Navigation drawer » : en-tetes de section), jamais un neuvieme domaine.
enum SectionAdmin {
  /// Accueil, Inscriptions, Eleves et familles, Classes, Equipe, Operations.
  quotidien,

  /// Pedagogie, Finance.
  academie,

  /// Configuration, Securite et audit, Direction.
  reglages,
}

/// Le titre et le contenu d'une section du panneau.
extension SectionAdminX on SectionAdmin {
  /// Le titre affiche au-dessus des domaines de la section.
  String get libelle => switch (this) {
    SectionAdmin.quotidien => t.nav.admin.sections.quotidien,
    SectionAdmin.academie => t.nav.admin.sections.academie,
    SectionAdmin.reglages => t.nav.admin.sections.reglages,
  };
}

/// La section d'un domaine. L'ordre des domaines ne change pas : les
/// sections le decoupent, elles ne le reordonnent pas.
SectionAdmin sectionDe(AdminDomaine domaine) => switch (domaine) {
  AdminDomaine.accueil ||
  AdminDomaine.inscriptions ||
  AdminDomaine.elevesFamilles ||
  AdminDomaine.classes ||
  AdminDomaine.equipe ||
  AdminDomaine.operations ||
  AdminDomaine.personnes => SectionAdmin.quotidien,
  AdminDomaine.pedagogie || AdminDomaine.finance => SectionAdmin.academie,
  AdminDomaine.configuration ||
  AdminDomaine.securite ||
  AdminDomaine.direction => SectionAdmin.reglages,
};

/// NAV-SOUS-LIENS : les pages de chaque domaine, montrees dans le panneau
/// sur tablette et ordinateur (le domaine ouvert deplie les siennes, le rail
/// replie les ouvre en menu). Memes routes et memes droits que la
/// sous-navigation des pages (`SousNavigationDomaine`) et que les raccourcis
/// de l'Accueil : rien n'est ajoute, tout est deja atteignable.
///
/// Les pages sans serveur ne sont pas montrees (PORTS-DIRECTION) : la
/// Finance suit les memes interrupteurs que sa page ([vueGlobaleFinance],
/// [reserveDelegation]) ; Configuration montre la politique KYC seulement a
/// qui peut la regler ([politiqueRevueKyc]).
Map<AdminDomaine, List<SousLien>> sousLiensAdmin({
  bool vueGlobaleFinance = true,
  bool reserveDelegation = true,
  bool politiqueRevueKyc = false,
}) {
  final List<SousLien> finance = ongletsFinance();
  return <AdminDomaine, List<SousLien>>{
    // Les raccourcis de l'Accueil (« Outils ») rejoignent leur domaine :
    // le travail des classes, puis ce qui parle aux familles.
    // GESTION-ELEVES (CONTRAT-V1 §4.5) : les classes, leur planning et les
    // classes a ouvrir ont leur domaine ; Operations garde le reste.
    AdminDomaine.inscriptions: <SousLien>[
      (
        libelle: t.ge.barre.aDecider,
        chemin: RoutesGestionEleves.inscriptionsVue('a_decider'),
      ),
      (
        libelle: t.ge.barre.aCompleter,
        chemin: RoutesGestionEleves.inscriptionsVue('a_completer'),
      ),
      (
        libelle: t.recrutement.invitations.onglet,
        chemin: Routes.adminPersonnesInvitations,
      ),
      (
        libelle: t.ge.barre.interrompues,
        chemin: RoutesGestionEleves.inscriptionsVue('interrompues'),
      ),
      (
        libelle: t.ge.barre.refuses,
        chemin: RoutesGestionEleves.inscriptionsVue('refusees'),
      ),
    ],
    // Sans lien mort : tant que les pages Eleves et Familles ne sont pas
    // enregistrees, les liens menent a la page Comptes actuelle.
    AdminDomaine.elevesFamilles: <SousLien>[
      (libelle: t.ge.barre.eleves, chemin: cibleEleves),
      (libelle: t.ge.barre.familles, chemin: cibleFamilles),
    ],
    AdminDomaine.classes: <SousLien>[
      (libelle: t.admin.groupes.titre, chemin: Routes.adminOperationsGroupes),
      (
        libelle: t.admin.tableau.outilsRegroupements,
        chemin: Routes.adminOperationsRegroupements,
      ),
      (
        libelle: t.admin.tableau.outilsPlanning,
        chemin: Routes.adminOperationsPlanning,
      ),
      (
        libelle: t.ge.barre.seancesReportees,
        chemin: '${Routes.adminOperationsPlanning}?section=reportees',
      ),
    ],
    AdminDomaine.equipe: <SousLien>[
      (libelle: t.ge.barre.equipeDirection, chemin: cibleEquipeDirection),
      (
        libelle: t.ge.antifuite.titre,
        chemin: RoutesGestionEleves.contactsMasques,
      ),
      (
        libelle: t.admin.candidatures.titre,
        chemin: Routes.adminPersonnesCandidatures,
      ),
      (
        libelle: t.admin.listeEnseignants.titre,
        chemin: Routes.adminPersonnesEnseignants,
      ),
    ],
    AdminDomaine.operations: <SousLien>[
      (
        libelle: t.admin.traitement.titre,
        chemin: Routes.adminOperationsTraitement,
      ),
      (
        libelle: t.admin.tableau.outilsOffres,
        chemin: Routes.adminOperationsOffres,
      ),
      (
        libelle: t.admin.tableau.outilsPilotage,
        chemin: Routes.adminOperationsPilotage,
      ),
      (
        libelle: t.admin.tableau.outilsPilotage,
        chemin: Routes.adminOperationsPilotage,
      ),
      (
        libelle: t.com.socle.navigation.communications,
        chemin: Routes.adminOperationsCommunications,
      ),
      (
        libelle: t.courriels.admin.outil,
        chemin: Routes.adminOperationsCourriels,
      ),
      (libelle: t.avis.admin.outil, chemin: Routes.adminOperationsAvis),
      // CHIFFRES-ACADEMIE : une entree discrete, la derniere du domaine.
      (libelle: t.admin.chiffres.lien, chemin: Routes.adminOperationsChiffres),
      // GUIDE-COMMENTAIRES (21/11/2026) : les commentaires du guide.
      (
        libelle: t.admin.guideCommentaires.lien,
        chemin: Routes.adminOperationsGuide,
      ),
    ],
    AdminDomaine.personnes: outilsPersonnes(),
    AdminDomaine.pedagogie: ongletsPedagogie(),
    AdminDomaine.finance: <SousLien>[
      for (final SousLien lien in finance)
        if ((vueGlobaleFinance || lien.chemin != Routes.adminFinance) &&
            (reserveDelegation ||
                lien.chemin != Routes.adminFinanceReserveDelegation))
          lien,
    ],
    AdminDomaine.configuration: ongletsConfiguration(
      politiqueRevueKyc: politiqueRevueKyc,
    ),
    AdminDomaine.securite: <SousLien>[
      ...ongletsSecurite(),
      (
        libelle: t.admin.tableau.outilsAccesAgents,
        chemin: Routes.adminSecuriteAuditAccesAgents,
      ),
    ],
  };
}

/// Le sous-lien de [liens] qui correspond a [chemin] : le plus long prefixe
/// (la vue globale de la Finance, `/admin/finance`, prefixe toutes les
/// autres pages de la Finance). Nul si aucun.
///
/// [chemin] peut porter sa requete (`/admin/eleves?vue=en_pause`) : un lien
/// qui porte une requete ne correspond que si la page est ouverte sur cette
/// vue, ou, sans requete, s'il est le premier lien de son adresse (la vue par
/// defaut). Un lien sans requete reste le repli de son adresse.
SousLien? sousLienCourant(List<SousLien> liens, String? chemin) {
  if (chemin == null) return null;
  final Uri courant = Uri.parse(chemin);
  SousLien? meilleur;
  int meilleurScore = -1;
  for (final SousLien lien in liens) {
    final Uri cible = Uri.parse(lien.chemin);
    final bool correspond =
        courant.path == cible.path || courant.path.startsWith('${cible.path}/');
    if (!correspond) continue;
    bool requeteOk = true;
    cible.queryParameters.forEach((String cle, String valeur) {
      final String? lue = courant.queryParameters[cle];
      if (lue != null) {
        if (lue != valeur) requeteOk = false;
      } else {
        // Sans requete : la vue par defaut est le premier lien de l'adresse.
        final SousLien premier = liens.firstWhere(
          (SousLien l) => Uri.parse(l.chemin).path == cible.path,
        );
        if (premier != lien) requeteOk = false;
      }
    });
    if (!requeteOk) continue;
    final int score = cible.path.length * 10 + cible.queryParameters.length;
    if (score > meilleurScore) {
      meilleur = lien;
      meilleurScore = score;
    }
  }
  return meilleur;
}

/// L'adresse d'un sous-lien -> la cle de son compteur dans
/// `CompteursGestion.pourSousLien` (CONTRAT-V1 §4.5). Un compteur nul ou a
/// zero ne s'affiche pas.
Map<String, String> compteurDuSousLien() => <String, String>{
  RoutesGestionEleves.inscriptionsVue('a_decider'): 'inscriptions.aDecider',
  RoutesGestionEleves.inscriptionsVue('a_completer'): 'inscriptions.aCompleter',
  RoutesGestionEleves.inscriptionsVue('interrompues'):
      'inscriptions.interrompues',
  Routes.adminOperationsRegroupements: 'classes.aOuvrir',
  '${Routes.adminOperationsPlanning}?section=reportees':
      'classes.seancesReportees',
};

/// La cle du compteur d'un domaine : le compteur « a faire » de son premier
/// sous-lien utile (Inscriptions : a decider ; Eleves et familles : sans
/// classe ; Classes : a ouvrir).
String? cleCompteurDuDomaine(AdminDomaine domaine) => switch (domaine) {
  AdminDomaine.inscriptions => 'inscriptions.aDecider',
  AdminDomaine.elevesFamilles => 'eleves.sansClasse',
  AdminDomaine.classes => 'classes.aOuvrir',
  _ => null,
};
