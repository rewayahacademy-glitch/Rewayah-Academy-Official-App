// Ce que ces tests prouvent : la tete (phase, signaux, famille, freres et
// soeurs, ce qui manque), le placement (trois bandes dans l'ordre du serveur,
// rien de cache, pas de bouton sur une classe qui ne convient pas, photo
// obligatoire pour un enfant, reserve confirmee, refus traduit), le retrait,
// les corrections K1 a K5 (apercu d'abord, puis motif, puis confirmation ;
// blocage ; refus traduit), les signalements, le journal, l'e-mail nomme «
// e-mail », et le renouvellement de session a la notification. Ce qu'ils ne
// prouvent pas : le serveur (les ports sont des faux), ni un essai reel du
// renouvellement du jeton.

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/admin/fiche_eleve_direction.dart';
import 'package:rewayah_academy/core/admin/service_programme.dart'
    show NiveauProgramme;
import 'package:rewayah_academy/core/admin/whatsapp_direction.dart';
import 'package:rewayah_academy/core/appairage/service_avatar.dart';
import 'package:rewayah_academy/core/capacites/port_notifications.dart';
import 'package:rewayah_academy/core/capacites/port_retraits_comptes.dart';
import 'package:rewayah_academy/core/fraicheur/avis_ephemere.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/corrections_dossier.dart';
import 'package:rewayah_academy/core/gestion_eleves/ecrire_famille.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_eleves_familles.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_personnes.dart';
import 'package:rewayah_academy/core/gestion_eleves/notes_eleve.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_conseils.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_corrections_comptes.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_eleves.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_noms.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_placement.dart';
import 'package:rewayah_academy/core/gestion_eleves/rafraichir_session.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';
import 'package:rewayah_academy/core/gestion_eleves/signalements_eleve.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/identite/lien_titulaire.dart';
import 'package:rewayah_academy/core/identite/nom_a_verifier.dart';
import 'package:rewayah_academy/core/offres/format_cours.dart' show ChoixCours;
import 'package:rewayah_academy/core/offres/offre_horaire.dart'
    show LangueCours;
import 'package:rewayah_academy/core/offres/service_offres.dart'
    show languesCoursProvider;
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/router/routes_gestion_eleves.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/session/source_session.dart';
import 'package:rewayah_academy/core/tc_parcours/student_concern.dart';
import 'package:rewayah_academy/core/widgets/lien_fleche.dart';
import 'package:rewayah_academy/core/widgets/pays_enseignant.dart';
import 'package:rewayah_academy/core/widgets/texte_tout_lire.dart';
import 'package:rewayah_academy/features/admin_admissions/ligne_whatsapp_direction.dart';
import 'package:rewayah_academy/features/admin_eleves/bloc_nom_a_verifier.dart';
import 'package:rewayah_academy/features/admin_eleves/libelles_eleves.dart'
    show dateInsecable;
import 'package:rewayah_academy/features/admin_familles/famille_page.dart';
import 'package:rewayah_academy/features/admin_personnes/dossier/corrections_eleve_dossier.dart';
import 'package:rewayah_academy/features/admin_personnes/dossier/depart_dossier.dart';
import 'package:rewayah_academy/features/admin_personnes/dossier/ecrire_email_dossier.dart';
import 'package:rewayah_academy/features/admin_personnes/dossier/feuille_confirmation.dart';
import 'package:rewayah_academy/features/admin_personnes/dossier/menu_corrections_dossier.dart';
import 'package:rewayah_academy/features/admin_personnes/dossier/section_journal_dossier.dart';
import 'package:rewayah_academy/features/admin_personnes/dossier/section_notes_dossier.dart';
import 'package:rewayah_academy/features/admin_personnes/dossier/section_placement_dossier.dart';
import 'package:rewayah_academy/features/admin_personnes/dossier/section_signalements_dossier.dart';
import 'package:rewayah_academy/features/admin_personnes/dossier/suppression_compte_dossier.dart';
import 'package:rewayah_academy/features/admin_personnes/dossier/tete_dossier.dart';
import 'package:rewayah_academy/features/admin_personnes/fiche_eleve_direction_page.dart';

import '../../capture/outil_capture.dart'
    show capturerVue, chargerPolicesDuDepot, masquerRubanDebug, sautSansCapture;
import '../../support/faux_relance_famille.dart';
import '../../support/faux_whatsapp_direction.dart';
import '../../support/gestion_eleves/faux_capacites.dart';
import '../../support/gestion_eleves/faux_conseils.dart';
import '../../support/gestion_eleves/faux_eleves_familles.dart';
import '../../support/gestion_eleves/faux_noms.dart';
import '../../support/gestion_eleves/faux_placement.dart';
import '../../support/harnais.dart';

Map<String, dynamic> _json({bool enfant = true, bool dansUneClasse = false}) =>
    <String, dynamic>{
      'identite': <String, dynamic>{
        'id': 'e1',
        'matricule': 'RA-26-4817',
        'prenom': 'Yasmine',
        'nom': 'Benali',
        'genre': 'female',
        'tranche': enfant ? 'enfant' : 'adulte',
        'langue_cours': 'francais',
        'langue_communication': 'fr',
        'etat_compte': 'active',
        'inscrit_le': '2026-11-10T09:00:00Z',
        'foyer_id': 'f1',
        'est_titulaire': false,
      },
      'tuteur': <String, dynamic>{
        'id': 't1',
        'matricule': 'RA-26-4001',
        'prenom': 'Amina',
        'nom': 'Benali',
      },
      'admission': <String, dynamic>{'age': 9, 'niveau': 'lecture_lente'},
      'classes': dansUneClasse
          ? <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'c1',
                'libelle': 'Classe des lettres',
                'fuseau': 'Asia/Riyadh',
                'enseignant': <String, dynamic>{
                  'id': 'p1',
                  'prenom': 'Salma',
                  'nom': 'Idrissi',
                },
                'creneaux': <Map<String, dynamic>>[
                  <String, dynamic>{'jour': 3, 'heure': 20, 'duree': 45},
                ],
              },
            ]
          : <Map<String, dynamic>>[],
      'presences': <String, dynamic>{'total': 0, 'dernieres': <Object>[]},
      'progression': null,
    };

class _PortFiche implements PortFicheEleveDirection {
  _PortFiche(this.fiche);

  final FicheEleveDirection? fiche;

  @override
  Future<FicheEleveDirection?> lire(String eleveId) async => fiche;

  @override
  Future<ResultatDemandePaiement> demanderPaiement(String eleveId) async =>
      ResultatDemandePaiement.demandee;

  @override
  Future<bool> clorePaiementAVerifier({
    required String commandeId,
    required String motif,
  }) => throw UnimplementedError();
}

class _FauxConseils extends FauxConseils {
  _FauxConseils(super.classes, {this.erreur});

  final Object? erreur;

  @override
  Future<PageCurseur<Conseil>> classesConseillees({
    String? eleve,
    String? apprenant,
    String? curseur,
    int taille = 20,
    bool transfert = false,
  }) async {
    if (erreur != null) Error.throwWithStackTrace(erreur!, StackTrace.current);
    return super.classesConseillees(
      eleve: eleve,
      apprenant: apprenant,
      curseur: curseur,
      taille: taille,
    );
  }
}

/// Le faux de BARRE, avec le motif et le refus voulu pour `placer` et
/// `retirerDeClasse`.
class _FauxPlacement extends FauxPlacement {
  _FauxPlacement({this.refus});

  final String? refus;
  final List<Map<String, Object?>> envois = <Map<String, Object?>>[];

  Future<ReponseGeste> _g(String nom, Map<String, Object?> p) async {
    envois.add(<String, Object?>{'geste': nom, ...p});
    if (refus != null) throw GesteRefuse(refus!);
    return const ReponseGeste(ok: true, code: 'fait');
  }

  @override
  Future<ReponseGeste> placer(
    String eleve,
    String classe, {
    required String motif,
    required String cle,
  }) => _g('placer', <String, Object?>{
    'eleve': eleve,
    'classe': classe,
    'motif': motif,
    'cle': cle,
  });

  @override
  Future<ReponseGeste> retirerDeClasse(
    String eleve,
    String classe, {
    required String motif,
    required String cle,
  }) => _g('retirer', <String, Object?>{
    'eleve': eleve,
    'classe': classe,
    'motif': motif,
  });

  @override
  Future<ReponseGeste> enregistrerDepart(
    String eleve,
    DateTime dateEffet,
    NatureDepart nature, {
    required String motif,
    required String cle,
  }) => _g('depart', <String, Object?>{
    'eleve': eleve,
    'nature': nature,
    'motif': motif,
  });

  @override
  Future<ReponseGeste> annulerDepart(
    String eleve, {
    required String motif,
    required String cle,
  }) => _g('annuler', <String, Object?>{'eleve': eleve, 'motif': motif});
}

class _FauxSignalements implements PortSignalementsEleve {
  _FauxSignalements(this.lignes);

  final List<SignalementEleve> lignes;

  @override
  Future<List<SignalementEleve>> ouverts(String matricule) async {
    return lignes;
  }
}

class _FauxNotes implements PortNotesEleve {
  _FauxNotes(this.pages, {this.refusRetrait});

  /// Les pages servies, dans l'ordre ; le curseur de la page i est `p<i+1>`.
  final List<List<NoteEleve>> pages;
  final String? refusRetrait;
  final List<Map<String, String>> gestes = <Map<String, String>>[];

  @override
  Future<PageNotes> lister(String eleveId, {String? curseur}) async {
    final int i = curseur == null ? 0 : int.parse(curseur.substring(1));
    return PageNotes(
      notes: pages[i],
      curseur: i + 1 < pages.length ? 'p${i + 1}' : null,
    );
  }

  @override
  Future<ReponseGeste> ajouter(
    String eleveId,
    String texte, {
    required String cle,
  }) async {
    gestes.add(<String, String>{
      'geste': 'ajouter',
      'texte': texte,
      'cle': cle,
    });
    return const ReponseGeste(ok: true, code: 'fait');
  }

  @override
  Future<ReponseGeste> noterContact(
    String eleveId, {
    required String canal,
    required String texte,
    required DateTime le,
    required String cle,
  }) async {
    gestes.add(<String, String>{
      'geste': 'contact',
      'canal': canal,
      'texte': texte,
      'le': le.toIso8601String(),
      'cle': cle,
    });
    return const ReponseGeste(ok: true, code: 'fait');
  }

  @override
  Future<ReponseGeste> retirer(
    String noteId, {
    required String motif,
    required String cle,
  }) async {
    gestes.add(<String, String>{
      'geste': 'retirer',
      'note': noteId,
      'motif': motif,
    });
    if (refusRetrait != null) throw GesteRefuse(refusRetrait!);
    return const ReponseGeste(ok: true, code: 'fait');
  }
}

class _FauxRetraits implements PortRetraitsComptes {
  final List<List<String>> envois = <List<String>>[];

  @override
  Future<List<ResultatRetrait>> retirer(
    List<String> ids, {
    String? motif,
    bool anonymiserMaintenant = false,
  }) async {
    envois.add(ids);
    return <ResultatRetrait>[
      for (final String id in ids)
        ResultatRetrait(
          id: id,
          retire: true,
          anonymiserLe: DateTime(2026, 12, 3),
        ),
    ];
  }

  @override
  Future<PageCurseur<RetraitCompte>> lister({
    EtatRetraits etat = EtatRetraits.enCours,
    String? curseur,
  }) => throw UnimplementedError();

  @override
  Future<List<ResultatRestauration>> restaurer(List<String> ids) =>
      throw UnimplementedError();

  @override
  Future<ResultatSuppressionEnfant> supprimerProfilEnfant(String eleveId) =>
      throw UnimplementedError();
}

class _FauxEmail implements PortEcrireFamille {
  final List<Map<String, String>> envois = <Map<String, String>>[];

  @override
  Future<ReponseGeste> envoyer(
    String foyerId, {
    required String sujet,
    required String message,
    required String cle,
  }) async {
    envois.add(<String, String>{
      'foyer': foyerId,
      'sujet': sujet,
      'message': message,
    });
    return const ReponseGeste(ok: true, code: 'fait');
  }
}

Conseil _conseil(
  String id,
  String libelle,
  BandeConseil bande, {
  List<RaisonConseil> raisons = const <RaisonConseil>[],
  int rang = 1,
}) => Conseil(
  rang: rang,
  score: 80,
  conforme: bande != BandeConseil.neConvientPas,
  bande: bande,
  raisons: raisons,
  cible: CibleClasse(
    id: id,
    libelle: libelle,
    places: 2,
    enseignant: 'Salma Idrissi',
  ),
);

const List<RaisonConseil> _raisonsBonnes = <RaisonConseil>[
  RaisonConseil(code: 'HORAIRE_IDENTIQUE', sens: 'plus'),
  RaisonConseil(code: 'NIVEAU_IDENTIQUE', sens: 'plus'),
];

DossierEleve _dossier({
  PhaseEleve phase = PhaseEleve.accepteSansClasse,
  List<SignalEleve> signaux = const <SignalEleve>[],
  List<LigneJournal> journal = const <LigneJournal>[],
  LienEnfant? lien,
}) => DossierEleve(
  lien: lien,
  phase: phase,
  signaux: signaux,
  journal: journal,
  famille: const MarqueFamille(id: 'f1', nom: 'Benali', membres: 3, couleur: 4),
);

final Famille _famille = Famille.depuisJson(<String, dynamic>{
  'id': 'f1',
  'nom': 'Benali',
  'etat': 'active',
  'couleur': 4,
  'titulaire': <String, dynamic>{
    'id': 't1',
    'prenom': 'Amina',
    'nom': 'Benali',
  },
  'enfants': <Map<String, dynamic>>[
    <String, dynamic>{
      'id': 'e1',
      'matricule': 'RA-26-4817',
      'prenom': 'Yasmine',
      'nom': 'Benali',
      'phase': 'accepte_sans_classe',
    },
    <String, dynamic>{
      'id': 'e2',
      'matricule': 'RA-26-4818',
      'prenom': 'Idriss',
      'nom': 'Benali',
      'phase': 'en_classe',
    },
  ],
  'demande': <String, dynamic>{'id': 'd1', 'reference': 'CAND-00001'},
})!;

/// La meme famille quand l'eleve du dossier est un adulte de role eleve (il
/// apprend sans etre titulaire) : ce que `lire_famille` rend de lui.
final Famille _familleAdulte = Famille.depuisJson(<String, dynamic>{
  'id': 'f1',
  'nom': 'Benali',
  'etat': 'active',
  'couleur': 4,
  'titulaire': <String, dynamic>{
    'id': 't1',
    'prenom': 'Amina',
    'nom': 'Benali',
    'role': 'guardian',
  },
  'enfants': <Map<String, dynamic>>[
    <String, dynamic>{
      'id': 'e2',
      'matricule': 'RA-26-4818',
      'prenom': 'Idriss',
      'nom': 'Benali',
      'phase': 'en_classe',
    },
  ],
  'autresAdultes': <Map<String, dynamic>>[
    <String, dynamic>{
      'id': 'e1',
      'matricule': 'RA-26-4817',
      'prenom': 'Yasmine',
      'nom': 'Benali',
      'role': 'student',
      'apprend': true,
      'eleve': <String, dynamic>{'id': 'e1', 'phase': 'accepte_sans_classe'},
    },
  ],
  'demande': <String, dynamic>{'id': 'd1', 'reference': 'CAND-00001'},
})!;

/// La meme famille apres K2 sur Yasmine : son profil d'eleve est retire, ce que
/// `lire_famille` rend ensuite.
final Famille _familleAdulteApresK2 = Famille.depuisJson(<String, dynamic>{
  'id': 'f1',
  'nom': 'Benali',
  'etat': 'active',
  'couleur': 4,
  'titulaire': <String, dynamic>{
    'id': 't1',
    'prenom': 'Amina',
    'nom': 'Benali',
    'role': 'guardian',
  },
  'enfants': <Map<String, dynamic>>[
    <String, dynamic>{
      'id': 'e2',
      'matricule': 'RA-26-4818',
      'prenom': 'Idriss',
      'nom': 'Benali',
      'phase': 'en_classe',
    },
  ],
  'autresAdultes': <Map<String, dynamic>>[
    <String, dynamic>{
      'id': 'e1',
      'matricule': 'RA-26-4817',
      'prenom': 'Yasmine',
      'nom': 'Benali',
      'role': 'student',
      'apprend': false,
      'profilRetire': true,
    },
  ],
  'demande': <String, dynamic>{'id': 'd1', 'reference': 'CAND-00001'},
})!;

/// Les familles, et combien de fois elles ont ete lues.
class _FamillesComptees extends FauxFamilles {
  _FamillesComptees(Famille f) : super(arbres: <String, Famille>{'f1': f});

  int lectures = 0;

  @override
  Future<Famille?> lire(String foyerId) {
    lectures++;
    return super.lire(foyerId);
  }
}

class _Monte {
  _Monte({
    required this.placement,
    required this.corrections,
    required this.email,
    required this.notes,
    required this.retraits,
    required this.familles,
  });

  final _FamillesComptees familles;
  final _FauxNotes notes;
  final _FauxRetraits retraits;

  final _FauxPlacement placement;
  final FauxCorrectionsComptes corrections;
  final _FauxEmail email;
}

Future<_Monte> _monter(
  WidgetTester tester, {
  DossierEleve? dossier,
  Object? erreurDossier,
  List<Conseil> conseils = const <Conseil>[],
  Object? erreurConseils,
  FauxCapacites? capacites,
  bool enfant = true,
  bool dansUneClasse = false,
  String? refusPlacement,
  ApercuCorrection? apercu,
  String? refusCorrection,
  List<SignalementEleve> signalements = const <SignalementEleve>[],
  List<List<NoteEleve>> notes = const <List<NoteEleve>>[<NoteEleve>[]],
  String? refusRetraitNote,
  Size taille = const Size(1440, 900),
  TextDirection? direction,
  ThemeMode themeMode = ThemeMode.light,
  FauxNomsAVerifier? noms,
  Famille? famille,
  bool horsLigne = false,
  List<Override> autres = const <Override>[],
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = taille;
  addTearDown(tester.view.reset);
  final _FauxPlacement placement = _FauxPlacement(refus: refusPlacement);
  final FauxCorrectionsComptes corrections = FauxCorrectionsComptes(
    apercuRendu:
        apercu ??
        const ApercuCorrection(effets: <String, Object?>{'classesQuittees': 1}),
    codeRefus: refusCorrection,
  );
  final _FauxEmail email = _FauxEmail();
  final _FauxRetraits retraits = _FauxRetraits();
  final _FauxNotes faussesNotes = _FauxNotes(
    notes,
    refusRetrait: refusRetraitNote,
  );
  final _FamillesComptees familles = _FamillesComptees(
    famille ?? (enfant ? _famille : _familleAdulte),
  );
  await tester.pumpWidget(
    hoteRoutant(
      depart: Routes.adminPersonnesElevePour('e1'),
      direction: direction,
      themeMode: themeMode,
      routes: <RouteBase>[
        GoRoute(
          path: Routes.adminPersonnesEleve,
          builder: (BuildContext _, GoRouterState e) => FicheEleveDirectionPage(
            eleveId: e.pathParameters['eleveId'] ?? '',
          ),
        ),
        GoRoute(
          path: RoutesGestionEleves.eleves,
          builder: (BuildContext _, GoRouterState _) =>
              const Scaffold(body: Text('liste-eleves')),
        ),
        GoRoute(
          path: Routes.adminPersonnes,
          builder: (BuildContext _, GoRouterState _) =>
              const Scaffold(body: Text('liste-personnes')),
        ),
        // H19-G (direction S2-12) : la classe et le frere ou la soeur
        // s'ouvrent par-dessus le dossier.
        GoRoute(
          path: RoutesGestionEleves.eleve,
          builder: (BuildContext _, GoRouterState e) =>
              Scaffold(body: Text('dossier-${e.pathParameters['eleveId']}')),
        ),
        GoRoute(
          path: '${Routes.adminOperationsGroupes}/:groupeId',
          builder: (BuildContext _, GoRouterState e) =>
              Scaffold(body: Text('classe-${e.pathParameters['groupeId']}')),
        ),
        GoRoute(
          path: RoutesGestionEleves.famille,
          builder: (BuildContext _, GoRouterState e) =>
              FamillePage(foyerId: e.pathParameters['foyerId'] ?? ''),
        ),
      ],
      surcharges: <Override>[
        portFicheEleveDirectionProvider.overrideWithValue(
          _PortFiche(
            FicheEleveDirection.depuisJson(
              _json(enfant: enfant, dansUneClasse: dansUneClasse),
            ),
          ),
        ),
        portElevesProvider.overrideWithValue(
          erreurDossier != null
              ? FauxEleves(erreurLecture: erreurDossier)
              : FauxEleves(
                  dossiers: <String, DossierEleve>{'e1': dossier ?? _dossier()},
                ),
        ),
        portFamillesProvider.overrideWithValue(familles),
        portConseilsProvider.overrideWithValue(
          _FauxConseils(conseils, erreur: erreurConseils),
        ),
        portNomsAVerifierProvider.overrideWithValue(
          noms ?? FauxNomsAVerifier(),
        ),
        portPlacementProvider.overrideWithValue(placement),
        portCorrectionsComptesProvider.overrideWithValue(corrections),
        portCapacitesDirectionProvider.overrideWithValue(
          capacites ?? FauxCapacites.toutes(),
        ),
        portSignalementsEleveProvider.overrideWithValue(
          _FauxSignalements(signalements),
        ),
        portEcrireFamilleProvider.overrideWithValue(email),
        portRetraitsComptesProvider.overrideWithValue(retraits),
        portNotesEleveProvider.overrideWithValue(faussesNotes),
        serviceReseauProvider.overrideWithValue(
          FauxServiceReseau(horsLigneRendu: horsLigne),
        ),
        sourceSessionProvider.overrideWithValue(_SourceCompteuse()),
        ...autres,
      ],
    ),
  );
  await tester.pumpAndSettle();
  return _Monte(
    placement: placement,
    corrections: corrections,
    email: email,
    notes: faussesNotes,
    retraits: retraits,
    familles: familles,
  );
}

/// Les champs de la feuille ouverte (la page porte aussi son champ de note).
Finder _champsFeuille() => find.descendant(
  of: find.byWidgetPredicate(
    (Widget w) =>
        w is FeuilleConfirmation || w is FeuilleCorrection || w is FeuilleEmail,
  ),
  matching: find.byType(TextField),
);

Future<void> _toucher(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(chargerPolicesDuDepot);
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('tete du dossier', () {
    testWidgets('phase, signaux, famille, freres et soeurs, ce qui manque', (
      tester,
    ) async {
      await _monter(
        tester,
        dossier: _dossier(
          signaux: const <SignalEleve>[
            SignalEleve.photoManquante,
            SignalEleve.paiementRetard,
          ],
        ),
      );
      expect(find.byKey(TeteDossier.cle), findsOneWidget);
      // Point 8 du verificateur de #951 : un seul mot par etat, la
      // situation (comme la liste), plus la phase ; la phrase « Sans classe »
      // ne s'ajoute que si elle porte une date.
      expect(find.byKey(TeteDossier.cleSituation), findsOneWidget);
      expect(find.text('Sans classe'), findsNothing);
      expect(find.text('Photo manquante'), findsOneWidget);
      expect(find.text('Paiement en retard'), findsOneWidget);
      expect(find.textContaining('Fait partie de la famille'), findsOneWidget);
      expect(find.text('3 membres'), findsOneWidget);
      // Le frere est cliquable ; la personne elle-meme n'est pas dans la liste.
      expect(find.text('Idriss'), findsOneWidget);
      expect(find.text('Ce qui manque'), findsOneWidget);
      expect(find.text('La photo de l\'enfant manque.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'un dossier illisible : un bandeau, et la fiche reste lisible',
      (tester) async {
        await _monter(tester, erreurDossier: StateError('serveur'));
        expect(find.byKey(TeteDossier.cleIndisponible), findsOneWidget);
        expect(find.text('Phase et placement non disponibles'), findsOneWidget);
        expect(find.text('Yasmine Benali'), findsWidgets);
        expect(find.byKey(SectionPlacementDossier.cle), findsNothing);
      },
    );
  });

  group('placement conseille', () {
    final List<Conseil> trois = <Conseil>[
      _conseil(
        'c1',
        'Classe des lettres',
        BandeConseil.conseille,
        raisons: _raisonsBonnes,
      ),
      _conseil(
        'c2',
        'Classe du soir',
        BandeConseil.possible,
        raisons: const <RaisonConseil>[
          RaisonConseil(code: 'LANGUE_DIFFERENTE', sens: 'moins'),
        ],
        rang: 2,
      ),
      _conseil(
        'c3',
        'Classe pleine',
        BandeConseil.neConvientPas,
        raisons: const <RaisonConseil>[
          RaisonConseil(code: 'CLASSE_PLEINE', sens: 'bloque'),
        ],
        rang: 3,
      ),
    ];

    testWidgets('trois bandes, ordre du serveur, rien de cache', (
      tester,
    ) async {
      await _monter(tester, conseils: trois);
      expect(find.text('Conseillées (1)'), findsOneWidget);
      expect(find.text('Aussi possibles (1)'), findsOneWidget);
      expect(find.text('Ne conviennent pas (1)'), findsOneWidget);
      // La marque « Conseillée » est un mot, pas une couleur seule.
      expect(find.text('Conseillée'), findsOneWidget);
      expect(find.text('+ Même horaire'), findsOneWidget);
      // Une reserve est toujours montree.
      expect(find.text('- Langue de cours différente'), findsOneWidget);
      // La bande qui ne convient pas est repliee, mais son titre est la.
      expect(find.byKey(SectionPlacementDossier.cleClasse('c3')), findsNothing);
      await _toucher(
        tester,
        find.byKey(SectionPlacementDossier.cleBandeNeConvientPas),
      );
      expect(
        find.byKey(SectionPlacementDossier.cleClasse('c3')),
        findsOneWidget,
      );
      expect(find.text('× Classe pleine'), findsOneWidget);
      // Aucun bouton de choix sur une classe qui ne convient pas.
      expect(find.byKey(SectionPlacementDossier.clePlacer('c3')), findsNothing);
      expect(
        find.byKey(SectionPlacementDossier.clePlacer('c1')),
        findsOneWidget,
      );
    });

    testWidgets('« Placer ici » d\'une classe sans reserve : un geste, sans '
        'feuille', (tester) async {
      final _Monte m = await _monter(tester, conseils: trois);
      await _toucher(
        tester,
        find.byKey(SectionPlacementDossier.clePlacer('c1')),
      );
      expect(m.placement.envois, hasLength(1));
      expect(m.placement.envois.single['classe'], 'c1');
      expect(m.placement.envois.single['motif'], isNotEmpty);
      expect(m.placement.envois.single['cle'], isNotEmpty);
      expect(
        find.text('Yasmine est placé dans Classe des lettres.'),
        findsOneWidget,
      );
    });

    testWidgets('une classe a reserve demande une confirmation qui la cite', (
      tester,
    ) async {
      final _Monte m = await _monter(tester, conseils: trois);
      await _toucher(
        tester,
        find.byKey(SectionPlacementDossier.clePlacer('c2')),
      );
      expect(m.placement.envois, isEmpty);
      expect(find.textContaining('Langue de cours différente'), findsWidgets);
      expect(find.byKey(FeuilleConfirmation.cleConfirmer), findsOneWidget);
      await _toucher(tester, find.byKey(FeuilleConfirmation.cleConfirmer));
      expect(m.placement.envois.single['classe'], 'c2');
      expect(find.byKey(FeuilleConfirmation.cleFait), findsOneWidget);
    });

    testWidgets(
      'un enfant sans photo : la phrase previent, le serveur tranche',
      (tester) async {
        await _monter(
          tester,
          conseils: trois,
          refusPlacement: 'photo_manquante',
          dossier: _dossier(
            signaux: const <SignalEleve>[SignalEleve.photoManquante],
          ),
        );
        // La regle se regle dans Configuration : l'ecran previent sans cacher.
        expect(find.text('La photo de l\'enfant manque'), findsOneWidget);
        expect(
          find.byKey(SectionPlacementDossier.cleClasse('c1')),
          findsOneWidget,
        );
        await _toucher(
          tester,
          find.byKey(SectionPlacementDossier.clePlacer('c1')),
        );
        // Le refus du serveur dit quoi faire.
        expect(
          find.text(
            phraseDuCode(t, 'photo_manquante', const <String, Object?>{}),
          ),
          findsNWidgets(2),
        );
        expect(
          phraseDuCode(t, 'photo_manquante', const <String, Object?>{}),
          contains('Configuration'),
        );
      },
    );

    testWidgets('sans la capacite de placer : aucun bouton', (tester) async {
      await _monter(tester, conseils: trois, capacites: FauxCapacites.aucune());
      expect(find.byKey(SectionPlacementDossier.clePlacer('c1')), findsNothing);
      expect(
        find.byKey(SectionPlacementDossier.cleClasse('c1')),
        findsOneWidget,
      );
    });

    testWidgets('un refus du serveur est dit en une phrase', (tester) async {
      await _monter(tester, conseils: trois, refusPlacement: 'classe_pleine');
      await _toucher(
        tester,
        find.byKey(SectionPlacementDossier.clePlacer('c1')),
      );
      expect(
        find.text(phraseDuCode(t, 'classe_pleine', const <String, Object?>{})),
        findsOneWidget,
      );
    });

    testWidgets('aucun conseil : le serveur le dit, la page aussi', (
      tester,
    ) async {
      await _monter(tester);
      expect(
        find.text('Aucune classe à proposer pour le moment.'),
        findsOneWidget,
      );
    });

    testWidgets('conseils illisibles : une phrase et rien de place', (
      tester,
    ) async {
      final _Monte m = await _monter(tester, erreurConseils: StateError('x'));
      expect(
        find.textContaining('classes conseillées n\'ont pas pu être lues'),
        findsOneWidget,
      );
      expect(m.placement.envois, isEmpty);
    });
  });

  group('H19-G (direction S2-12) : la classe et le frere s empilent', () {
    testWidgets('« Ouvrir la classe » s empile sur le dossier ; le retour '
        'rend l eleve', (tester) async {
      await _monter(
        tester,
        dansUneClasse: true,
        dossier: _dossier(phase: PhaseEleve.enClasse),
      );
      await _toucher(tester, find.text('Ouvrir la classe'));
      expect(find.text('classe-c1'), findsOneWidget);
      final GoRouter r = GoRouter.of(tester.element(find.text('classe-c1')));
      // Avant H19-G : la fiche de la classe remplacait le dossier.
      expect(r.canPop(), isTrue);
      r.pop();
      await tester.pumpAndSettle();
      expect(find.byType(FicheEleveDirectionPage), findsOneWidget);
    });

    testWidgets('un frere s empile sur le dossier ; le retour rend ce '
        'dossier', (tester) async {
      await _monter(tester);
      await _toucher(tester, find.text('Idriss'));
      expect(find.text('dossier-e2'), findsOneWidget);
      final GoRouter r = GoRouter.of(tester.element(find.text('dossier-e2')));
      expect(r.canPop(), isTrue);
      r.pop();
      await tester.pumpAndSettle();
      expect(find.byType(FicheEleveDirectionPage), findsOneWidget);
    });
  });

  group('depart (LG-13)', () {
    testWidgets('enregistrer : la nature choisie et le motif partent', (
      tester,
    ) async {
      final _Monte m = await _monter(
        tester,
        dossier: _dossier(phase: PhaseEleve.enClasse),
      );
      expect(find.text('Enregistrer un départ'), findsOneWidget);
      await _toucher(tester, find.byKey(LienDepart.cle));
      expect(find.byKey(LienDepart.cleDate), findsOneWidget);
      await _toucher(tester, find.text('Parcours fini'));
      await tester.enterText(_champsFeuille().last, 'Fin du parcours');
      await _toucher(tester, find.byKey(FeuilleConfirmation.cleConfirmer));
      expect(m.placement.envois.single, <String, Object?>{
        'geste': 'depart',
        'eleve': m.placement.envois.single['eleve'],
        'nature': NatureDepart.finParcours,
        'motif': 'Fin du parcours',
      });
    });

    testWidgets('un depart ecrit s\'annule', (tester) async {
      final _Monte m = await _monter(
        tester,
        dossier: const DossierEleve(
          phase: PhaseEleve.parti,
          signaux: <SignalEleve>[],
          journal: <LigneJournal>[],
          depart: DepartEleve(le: '2026-11-20', nature: 'depart_famille'),
        ),
      );
      expect(find.text('Annuler le départ'), findsOneWidget);
      await _toucher(tester, find.byKey(LienDepart.cle));
      await tester.enterText(_champsFeuille().last, 'La famille revient');
      await _toucher(tester, find.byKey(FeuilleConfirmation.cleConfirmer));
      expect(m.placement.envois.single['geste'], 'annuler');
    });

    testWidgets('sans la capacite : aucun lien', (tester) async {
      await _monter(
        tester,
        capacites: FauxCapacites.liste(<CapaciteDirection>[
          CapaciteDirection.elevesVoir,
        ]),
        dossier: _dossier(phase: PhaseEleve.enClasse),
      );
      expect(find.byKey(LienDepart.cle), findsNothing);
    });
  });

  group('classe actuelle', () {
    testWidgets('retirer : le motif est obligatoire, puis le geste part', (
      tester,
    ) async {
      final _Monte m = await _monter(
        tester,
        dansUneClasse: true,
        dossier: _dossier(phase: PhaseEleve.enClasse),
      );
      expect(find.text('Classe des lettres'), findsWidgets);
      await _toucher(tester, find.byKey(SectionPlacementDossier.cleRetirer));
      await tester.enterText(_champsFeuille(), '');
      await _toucher(tester, find.byKey(FeuilleConfirmation.cleConfirmer));
      expect(m.placement.envois, isEmpty);
      expect(find.byKey(FeuilleConfirmation.cleErreur), findsOneWidget);
      await tester.enterText(_champsFeuille(), 'Demande de la famille');
      await _toucher(tester, find.byKey(FeuilleConfirmation.cleConfirmer));
      expect(m.placement.envois.single['geste'], 'retirer');
      expect(m.placement.envois.single['classe'], 'c1');
      expect(find.byKey(FeuilleConfirmation.cleFait), findsOneWidget);
    });

    testWidgets('un parti n\'a plus de classe a proposer', (tester) async {
      await _monter(
        tester,
        dossier: const DossierEleve(
          phase: PhaseEleve.parti,
          signaux: <SignalEleve>[],
          journal: <LigneJournal>[],
          depart: DepartEleve(le: '2026-11-20', nature: 'depart_famille'),
        ),
        conseils: <Conseil>[
          _conseil('c1', 'Classe des lettres', BandeConseil.conseille),
        ],
      );
      expect(find.textContaining('est parti'), findsWidgets);
      expect(find.byKey(SectionPlacementDossier.clePlacer('c1')), findsNothing);
    });
  });

  group('corrections de comptes', () {
    testWidgets('sans la capacite : pas de menu', (tester) async {
      await _monter(tester, capacites: FauxCapacites.aucune());
      expect(find.byKey(MenuCorrectionsDossier.cle), findsNothing);
    });

    testWidgets('V1-FAMILLE-GESTES : un tuteur qui apprend n\'a pas K1, son K2 '
        'dit « tuteur seulement » ; un enfant n\'a pas K2', (tester) async {
      // Le second adulte de la famille, tuteur, qui apprend : le dossier
      // applique la meme regle que la page Famille.
      final Famille tuteurQuiApprend = Famille.depuisJson(<String, dynamic>{
        'id': 'f1',
        'nom': 'Benali',
        'etat': 'active',
        'couleur': 4,
        'titulaire': <String, dynamic>{
          'id': 't1',
          'prenom': 'Amina',
          'nom': 'Benali',
          'role': 'guardian',
        },
        'secondAdulte': <String, dynamic>{
          'id': 'e1',
          'prenom': 'Yasmine',
          'nom': 'Benali',
          'role': 'guardian',
          'apprend': true,
          'eleve': <String, dynamic>{'id': 'e1', 'phase': 'en_classe'},
        },
      })!;
      await _monter(tester, enfant: false, famille: tuteurQuiApprend);
      await _toucher(tester, find.byKey(MenuCorrectionsDossier.cle));
      expect(find.text(t.ge.comptes.gestes.k1.titre), findsNothing);
      expect(find.text(t.ge.comptes.gestes.k2Tuteur.titre), findsOneWidget);
      expect(find.text(t.ge.comptes.gestes.k2.titre), findsNothing);
      // Retablir n'a pas de sens dans le dossier d'un eleve.
      expect(find.text(t.ge.comptes.gestes.retablir.titre), findsNothing);
      await tester.tapAt(Offset.zero);
      await tester.pumpAndSettle();

      await _monter(tester);
      await _toucher(tester, find.byKey(MenuCorrectionsDossier.cle));
      expect(find.text(t.ge.comptes.gestes.k2.titre), findsNothing);
      expect(find.text(t.ge.comptes.gestes.k5.titre), findsOneWidget);
    });

    testWidgets('V1-FAMILLE-GESTES : la titulaire qui apprend est nommee '
        'parmi les autres eleves, jamais un lien sans nom', (tester) async {
      final Famille avecTitulaireQuiApprend = Famille.depuisJson(
        <String, dynamic>{
          'id': 'f1',
          'nom': 'Benali',
          'etat': 'active',
          'couleur': 4,
          'titulaire': <String, dynamic>{
            'id': 't1',
            'prenom': 'Amina',
            'nom': 'Benali',
            'role': 'guardian',
            'apprend': true,
            // Le profil d'eleve d'un adulte ne porte pas de nom : c'est celui
            // de son noeud.
            'eleve': <String, dynamic>{'id': 't1', 'phase': 'en_classe'},
          },
          'enfants': <Map<String, dynamic>>[
            <String, dynamic>{'id': 'e1', 'prenom': 'Yasmine', 'nom': 'Benali'},
            <String, dynamic>{'id': 'e2', 'prenom': 'Idriss', 'nom': 'Benali'},
          ],
        },
      )!;
      await _monter(tester, famille: avecTitulaireQuiApprend);
      expect(find.widgetWithText(LienFleche, 'Amina'), findsOneWidget);
      expect(find.widgetWithText(LienFleche, 'Idriss'), findsOneWidget);
      expect(find.widgetWithText(LienFleche, ''), findsNothing);
    });

    testWidgets('V1-FAMILLE-GESTES : hors ligne, aucune commande', (
      tester,
    ) async {
      await _monter(tester, horsLigne: true);
      expect(find.byKey(MenuCorrectionsDossier.cle), findsNothing);
    });

    testWidgets('K3 : champs, puis apercu, puis motif, puis confirmation', (
      tester,
    ) async {
      final _Monte m = await _monter(tester);
      await _toucher(tester, find.byKey(MenuCorrectionsDossier.cle));
      await _toucher(tester, find.text('Corriger l\'identité').last);
      await tester.enterText(_champsFeuille().at(0), 'Yasmina');
      await _toucher(tester, find.byKey(FeuilleCorrection.cleContinuer));
      // L'apercu d'abord : rien n'est encore ecrit.
      expect(m.corrections.gestes, isEmpty);
      expect(find.byKey(FeuilleCorrection.cleApercu), findsOneWidget);
      expect(find.text('Classes quittées\u00a0: 1'), findsOneWidget);
      expect(find.text('De son côté'), findsOneWidget);
      // Sans motif : refuse, rien ne part.
      await _toucher(tester, find.byKey(FeuilleCorrection.cleConfirmer));
      expect(m.corrections.gestes, isEmpty);
      expect(find.byKey(FeuilleCorrection.cleErreur), findsOneWidget);
      await tester.enterText(
        _champsFeuille(),
        'Faute de frappe a l\'inscription',
      );
      await _toucher(tester, find.byKey(FeuilleCorrection.cleConfirmer));
      expect(m.corrections.gestes.single.nom, 'corriger_identite');
      expect(m.corrections.gestes.single.params['prenom'], 'Yasmina');
      expect(m.corrections.gestes.single.params['cle'], isNotEmpty);
      expect(find.byKey(FeuilleCorrection.cleFait), findsOneWidget);
    });

    testWidgets(
      'un geste bloque : la raison, et pas de bouton de confirmation',
      (tester) async {
        final _Monte m = await _monter(
          tester,
          enfant: false,
          apercu: const ApercuCorrection(
            effets: <String, Object?>{},
            blocage: BlocageCorrection(code: 'autre_titulaire'),
          ),
        );
        await _toucher(tester, find.byKey(MenuCorrectionsDossier.cle));
        await _toucher(tester, find.text('Changer cet élève en tuteur').last);
        await _toucher(tester, find.byKey(FeuilleCorrection.cleContinuer));
        expect(
          find.text('Ce geste est impossible pour le moment'),
          findsOneWidget,
        );
        expect(
          find.text(
            phraseDuCode(t, 'autre_titulaire', const <String, Object?>{}),
          ),
          findsOneWidget,
        );
        expect(find.byKey(FeuilleCorrection.cleConfirmer), findsNothing);
        expect(m.corrections.gestes, isEmpty);
      },
    );

    testWidgets('un refus du serveur est traduit', (tester) async {
      // K2 n'est propose qu'a un adulte (V1-FAMILLE-GESTES : le serveur le
      // refuse a un mineur) : le refus se lit sur le dossier d'un adulte.
      await _monter(
        tester,
        enfant: false,
        refusCorrection: 'classe_incompatible',
      );
      await _toucher(tester, find.byKey(MenuCorrectionsDossier.cle));
      await _toucher(tester, find.text('Retirer le profil d\'élève').last);
      await _toucher(tester, find.byKey(FeuilleCorrection.cleContinuer));
      await tester.enterText(_champsFeuille(), 'Inscrit par erreur');
      await _toucher(tester, find.byKey(FeuilleCorrection.cleConfirmer));
      expect(
        find.text(
          phraseDuCode(t, 'classe_incompatible', const <String, Object?>{}),
        ),
        findsOneWidget,
      );
      expect(find.byKey(FeuilleCorrection.cleFait), findsNothing);
    });

    testWidgets('V1-GESTES-SUITE : K2 reussi depuis le dossier mene a la '
        'famille, qui dit la phrase de confirmation et se relit', (
      tester,
    ) async {
      final _Monte m = await _monter(tester, enfant: false);
      final int lues = m.familles.lectures;
      await _toucher(tester, find.byKey(MenuCorrectionsDossier.cle));
      await _toucher(tester, find.text('Retirer le profil d\'élève').last);
      await _toucher(tester, find.byKey(FeuilleCorrection.cleContinuer));
      await tester.enterText(_champsFeuille(), 'Inscrite par erreur');
      // Ce que le serveur rendra ensuite : le profil d'eleve est retire.
      m.familles.arbres['f1'] = _familleAdulteApresK2;
      await _toucher(tester, find.byKey(FeuilleCorrection.cleConfirmer));
      expect(m.corrections.gestes.single.nom, 'retirer_profil_eleve');
      // Jamais un dossier mort : la feuille est fermee, l'ecran est sur la
      // famille, qui dit la phrase de confirmation et a ete relue.
      expect(find.byType(FeuilleCorrection), findsNothing);
      expect(find.byType(FicheEleveDirectionPage), findsNothing);
      expect(find.text(t.admin.ficheEleve.introuvable.titre), findsNothing);
      expect(find.byKey(FamillePage.clePage), findsOneWidget);
      expect(
        find.text(
          '${t.ge.comptes.etapes.faitTitre}. '
          '${phraseDuCode(t, 'fait', const <String, Object?>{})}',
        ),
        findsOneWidget,
      );
      expect(m.familles.lectures, greaterThan(lues));
      // La famille relue : la carte de Yasmine dit que son profil est retire.
      expect(find.text(t.ge.familles.page.profilRetire), findsOneWidget);
    });

    testWidgets('V1-GESTES-SUITE : K1 reussi depuis le dossier mene aussi a '
        'la famille', (tester) async {
      final _Monte m = await _monter(tester, enfant: false);
      await _toucher(tester, find.byKey(MenuCorrectionsDossier.cle));
      await _toucher(tester, find.text('Changer cet élève en tuteur').last);
      await _toucher(tester, find.byKey(FeuilleCorrection.cleContinuer));
      await tester.enterText(_champsFeuille(), 'Tuteur seulement');
      await _toucher(tester, find.byKey(FeuilleCorrection.cleConfirmer));
      expect(m.corrections.gestes.single.nom, 'changer_eleve_en_tuteur');
      expect(find.byType(FicheEleveDirectionPage), findsNothing);
      expect(find.byKey(FamillePage.clePage), findsOneWidget);
    });

    testWidgets('V1-GESTES-SUITE : un geste qui garde le dossier y reste', (
      tester,
    ) async {
      await _monter(tester);
      await _toucher(tester, find.byKey(MenuCorrectionsDossier.cle));
      await _toucher(tester, find.text('Corriger l\'identité').last);
      await tester.enterText(_champsFeuille().at(0), 'Yasmina');
      await _toucher(tester, find.byKey(FeuilleCorrection.cleContinuer));
      await tester.enterText(_champsFeuille(), 'Faute de frappe');
      await _toucher(tester, find.byKey(FeuilleCorrection.cleConfirmer));
      expect(find.byKey(FeuilleCorrection.cleFait), findsOneWidget);
      expect(find.byKey(FamillePage.clePage), findsNothing);
    });

    testWidgets('K5 sans preuve : refuse avant l\'apercu', (tester) async {
      final _Monte m = await _monter(tester);
      await _toucher(tester, find.byKey(MenuCorrectionsDossier.cle));
      await _toucher(
        tester,
        find.text('Changer le type\u00a0: enfant ou adulte').last,
      );
      await _toucher(tester, find.byKey(FeuilleCorrection.cleContinuer));
      expect(find.byKey(FeuilleCorrection.cleApercu), findsNothing);
      expect(find.byKey(FeuilleCorrection.cleErreur), findsOneWidget);
      expect(m.corrections.gestes, isEmpty);
    });

    testWidgets('K4 a : un age hors de 6 a 17 ans est refuse avant l\'apercu', (
      tester,
    ) async {
      await _monter(tester);
      await _toucher(tester, find.byKey(MenuCorrectionsDossier.cle));
      await _toucher(
        tester,
        find.text('Ajouter un enfant à cette famille').last,
      );
      await tester.enterText(_champsFeuille().at(0), 'Nour');
      await tester.enterText(_champsFeuille().at(1), 'Benali');
      await tester.tap(find.text('Féminin'));
      await tester.pumpAndSettle();
      await tester.enterText(
        _champsFeuille().at(2),
        '${DateTime.now().year - 3}',
      );
      await _toucher(tester, find.byKey(FeuilleCorrection.cleContinuer));
      expect(find.byKey(FeuilleCorrection.cleApercu), findsNothing);
      expect(
        find.text(
          phraseDuCode(t, 'age_hors_bornes', const <String, Object?>{}),
        ),
        findsOneWidget,
      );
    });
  });

  group('signalements, journal, e-mail', () {
    testWidgets('un signalement ouvert, avec la note de l\'enseignant', (
      tester,
    ) async {
      await _monter(
        tester,
        signalements: <SignalementEleve>[
          SignalementEleve(
            id: 's1',
            prioritaire: false,
            categorie: CategorieSignalement.presence,
            statut: StatutSignalement.ouvert,
            creeLe: DateTime(2026, 11, 20),
            note: 'Trois retards de suite',
          ),
        ],
      );
      expect(find.byKey(SectionSignalementsDossier.cle), findsOneWidget);
      expect(find.textContaining('Trois retards de suite'), findsOneWidget);
      expect(find.text('Note de l\'enseignant'), findsOneWidget);
      // La section dit d'ou viennent les signalements.
      expect(
        find.textContaining('déposés par les enseignants'),
        findsOneWidget,
      );
    });

    testWidgets('sans signalement : une phrase', (tester) async {
      await _monter(tester);
      expect(
        find.text('Aucun signalement ouvert pour cet élève.'),
        findsOneWidget,
      );
    });

    testWidgets(
      'sans la capacite des signalements : la section n\'existe pas',
      (tester) async {
        await _monter(tester, capacites: FauxCapacites.aucune());
        expect(find.byKey(SectionSignalementsDossier.cle), findsNothing);
      },
    );

    testWidgets(
      'le journal : le geste, la personne, l\'issue ; jamais le motif',
      (tester) async {
        await _monter(
          tester,
          dossier: _dossier(
            journal: <LigneJournal>[
              LigneJournal(
                le: DateTime(2026, 11, 25, 10),
                geste: 'placer_eleve',
                par: 'Sofia B.',
                parAgent: false,
                code: 'fait',
              ),
              LigneJournal(
                le: DateTime(2026, 11, 24, 10),
                geste: 'placer_eleve',
                par: '',
                parAgent: true,
                code: 'classe_pleine',
                issue: 'refuse',
              ),
              // Un code de detail sur un geste fait n'est jamais montre comme
              // un refus.
              LigneJournal(
                le: DateTime(2026, 11, 23, 10),
                geste: 'choisir_carte_vitrine',
                par: 'Sofia B.',
                parAgent: false,
                code: 'demande_envoyee',
              ),
              LigneJournal(
                le: DateTime(2026, 11, 22, 10),
                geste: 'pause_decider',
                par: 'Sofia B.',
                parAgent: false,
                code: 'pause_refusee',
              ),
            ],
          ),
        );
        expect(find.byKey(SectionJournalDossier.cle), findsOneWidget);
        expect(find.text('Placement dans une classe'), findsNWidgets(2));
        expect(find.text('Horaire choisi par la famille'), findsOneWidget);
        expect(find.text('Demande de pause traitée'), findsOneWidget);
        expect(find.textContaining('refusé'), findsOneWidget);
        expect(find.textContaining('Sofia B.'), findsNWidgets(3));
        expect(find.textContaining('par l\'assistant IA'), findsOneWidget);
        expect(
          find.textContaining(
            'refusé\u00a0: ${phraseDuCode(t, 'classe_pleine', const <String, Object?>{})}',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('l\'e-mail se dit « e-mail », et part', (tester) async {
      final _Monte m = await _monter(tester);
      final Finder lien = find.byKey(LienEcrireEmail.cle);
      expect(lien, findsOneWidget);
      expect(find.text('Écrire un e-mail'), findsOneWidget);
      await _toucher(tester, lien);
      await tester.enterText(_champsFeuille().at(0), 'Rentree');
      await tester.enterText(_champsFeuille().at(1), 'Bonjour');
      await _toucher(tester, find.byKey(FeuilleEmail.cleEnvoyer));
      expect(m.email.envois.single, <String, String>{
        'foyer': 'f1',
        'sujet': 'Rentree',
        'message': 'Bonjour',
      });
      expect(find.byKey(FeuilleEmail.cleFait), findsOneWidget);
    });

    testWidgets(
      'l\'e-mail n\'existe pas sans la capacite d\'ecrire aux familles',
      (tester) async {
        await _monter(tester, capacites: FauxCapacites.aucune());
        expect(find.byKey(LienEcrireEmail.cle), findsNothing);
      },
    );
  });

  group('rendu : 1280, 390, arabe, sombre', () {
    final List<Conseil> deux = <Conseil>[
      _conseil(
        'c1',
        'Classe des lettres',
        BandeConseil.conseille,
        raisons: _raisonsBonnes,
      ),
      _conseil('c2', 'Classe du soir', BandeConseil.possible, rang: 2),
    ];
    for (final Size taille in const <Size>[
      Size(1280, 800),
      Size(1440, 900),
      Size(390, 844),
    ]) {
      testWidgets('${taille.width.toInt()} : sans debordement', (tester) async {
        await _monter(tester, conseils: deux, taille: taille);
        expect(tester.takeException(), isNull);
        // La colonne reste bornee : jamais etiree sur toute la largeur.
        final double largeur = tester
            .getSize(find.byKey(TeteDossier.cle))
            .width;
        expect(largeur, lessThanOrEqualTo(FicheEleveDirectionPage.largeurMax));
      });
    }

    testWidgets('sombre, 1440 : sans debordement', (tester) async {
      await _monter(tester, conseils: deux, themeMode: ThemeMode.dark);
      expect(tester.takeException(), isNull);
    });
  });

  group('arabe', () {
    setUp(() => LocaleSettings.setLocale(AppLocale.ar));
    tearDown(() => LocaleSettings.setLocale(AppLocale.fr));

    final List<Conseil> deux = <Conseil>[
      _conseil(
        'c1',
        'Classe des lettres',
        BandeConseil.conseille,
        raisons: _raisonsBonnes,
      ),
    ];
    testWidgets('arabe de droite a gauche, 390 : sans debordement', (
      tester,
    ) async {
      await _monter(
        tester,
        conseils: deux,
        taille: const Size(390, 844),
        direction: TextDirection.rtl,
      );
      expect(tester.takeException(), isNull);
      expect(find.byKey(SectionPlacementDossier.cle), findsOneWidget);
    });
  });

  group('captures R3', skip: sautSansCapture, () {
    setUp(masquerRubanDebug);

    final List<Conseil> conseils = <Conseil>[
      _conseil(
        'c1',
        'Classe des lettres',
        BandeConseil.conseille,
        raisons: _raisonsBonnes,
      ),
      _conseil(
        'c2',
        'Classe du soir',
        BandeConseil.possible,
        raisons: const <RaisonConseil>[
          RaisonConseil(code: 'HORAIRE_PROCHE', sens: 'plus'),
          RaisonConseil(code: 'LANGUE_DIFFERENTE', sens: 'moins'),
        ],
        rang: 2,
      ),
      _conseil(
        'c3',
        'Classe pleine',
        BandeConseil.neConvientPas,
        raisons: const <RaisonConseil>[
          RaisonConseil(code: 'CLASSE_PLEINE', sens: 'bloque'),
        ],
        rang: 3,
      ),
    ];
    final DossierEleve dossier = _dossier(
      signaux: const <SignalEleve>[SignalEleve.paiementRetard],
      journal: <LigneJournal>[
        LigneJournal(
          le: DateTime(2026, 11, 25, 10),
          geste: 'corriger_identite',
          par: 'Sofia B.',
          parAgent: false,
          code: 'fait',
        ),
      ],
    );
    final List<SignalementEleve> signalements = <SignalementEleve>[
      SignalementEleve(
        id: 's1',
        prioritaire: false,
        categorie: CategorieSignalement.presence,
        statut: StatutSignalement.ouvert,
        creeLe: DateTime(2026, 11, 20),
        note: 'Trois retards de suite',
      ),
    ];

    Future<void> dossierComplet(
      WidgetTester tester,
      String nom,
      Size taille, {
      ThemeMode themeMode = ThemeMode.light,
      TextDirection? direction,
    }) async {
      await _monter(
        tester,
        conseils: conseils,
        dossier: dossier,
        signalements: signalements,
        taille: taille,
        themeMode: themeMode,
        direction: direction,
      );
      await _toucher(
        tester,
        find.byKey(SectionPlacementDossier.cleBandeNeConvientPas),
      );
      debugPrint('PNG ${await capturerVue(tester, nom)}');
    }

    testWidgets('fr 1440', (tester) async {
      await dossierComplet(tester, 'dossier_fr_1440', const Size(1440, 2000));
    });
    testWidgets('fr 1280', (tester) async {
      await dossierComplet(tester, 'dossier_fr_1280', const Size(1280, 2000));
    });
    testWidgets('fr 390', (tester) async {
      await dossierComplet(tester, 'dossier_fr_390', const Size(390, 3600));
    });
    testWidgets('sombre 1440', (tester) async {
      await dossierComplet(
        tester,
        'dossier_sombre_1440',
        const Size(1440, 2000),
        themeMode: ThemeMode.dark,
      );
    });
    testWidgets("feuille d'apercu d'une correction (K3), 1440", (tester) async {
      await _monter(tester, conseils: conseils, dossier: dossier);
      await _toucher(tester, find.byKey(MenuCorrectionsDossier.cle));
      await _toucher(tester, find.text("Corriger l'identité").last);
      await tester.enterText(_champsFeuille().at(0), 'Yasmina');
      await _toucher(tester, find.byKey(FeuilleCorrection.cleContinuer));
      await tester.enterText(_champsFeuille(), 'Faute de frappe');
      await tester.pumpAndSettle();
      debugPrint(
        'PNG ${await capturerVue(tester, 'dossier_apercu_correction_fr_1440')}',
      );
    });

    group('arabe', () {
      setUp(() => LocaleSettings.setLocale(AppLocale.ar));
      tearDown(() => LocaleSettings.setLocale(AppLocale.fr));
      testWidgets('ar 390', (tester) async {
        await dossierComplet(
          tester,
          'dossier_ar_390',
          const Size(390, 3600),
          direction: TextDirection.rtl,
        );
      });
    });
  });

  group("lecture de l'apercu des comptes (migration COMPTES)", () {
    test('possible, blocage {code, params} et effets', () {
      final ApercuCorrection a = ApercuCorrection.depuisJson(<String, dynamic>{
        'geste': 'changer_eleve_en_tuteur',
        'profil': 'e1',
        'possible': false,
        'blocage': <String, dynamic>{
          'code': 'autre_titulaire',
          'params': <String, dynamic>{},
        },
        'effets': <String, dynamic>{
          'classesQuittees': 1,
          'facturesAnnulees': 2,
          'factureMoisCourant': <String, dynamic>{
            'id': 'f',
            'statut': 'a_financer',
          },
        },
      });
      expect(a.permis, isFalse);
      expect(a.blocage!.code, 'autre_titulaire');
      expect(a.effets['classesQuittees'], 1);
      final ApercuCorrection b = ApercuCorrection.depuisJson(<String, dynamic>{
        'possible': true,
        'blocage': null,
        'effets': <String, dynamic>{},
      });
      expect(b.permis, isTrue);
    });
  });

  group('K4 a : le foyer remplace le profil dans l\'apercu', () {
    testWidgets('apercu avec le foyer, nom facultatif', (tester) async {
      final _Monte m = await _monter(tester);
      await _toucher(tester, find.byKey(MenuCorrectionsDossier.cle));
      await _toucher(
        tester,
        find.text('Ajouter un enfant à cette famille').last,
      );
      await tester.enterText(_champsFeuille().at(0), 'Nour');
      await tester.tap(find.text('Féminin'));
      await tester.pumpAndSettle();
      await tester.enterText(
        _champsFeuille().at(2),
        '${DateTime.now().year - 9}',
      );
      await _toucher(tester, find.byKey(FeuilleCorrection.cleContinuer));
      expect(m.corrections.apercus.single.geste, 'ajouter_enfant_famille');
      expect(m.corrections.apercus.single.profil, 'f1');
      expect(m.corrections.apercus.single.params.containsKey('nom'), isFalse);
      expect(
        m.corrections.apercus.single.params['annee_naissance'],
        DateTime.now().year - 9,
      );
    });
  });

  group('lecture de la reponse des moteurs (MOTEURS.md §7)', () {
    test('bande, classe, enseignant, places, blocages et reserves', () {
      final Conseil c = Conseil.depuisJson(<String, Object?>{
        'rang': 3,
        'classe_id': 'c9',
        'libelle': 'Classe du soir',
        'numero': 2,
        'bande': 'ne_convient_pas',
        'score': 0.42,
        'classe': <String, Object?>{
          'places': 0,
          'enseignant': <String, Object?>{
            'id': 'p1',
            'prenom': 'Salma',
            'nom': 'Idrissi',
          },
        },
        'raisons': <Map<String, Object?>>[
          <String, Object?>{'code': 'HORAIRE_IDENTIQUE', 'sens': 'plus'},
        ],
        'blocages': <Map<String, Object?>>[
          <String, Object?>{
            'code': 'CLASSE_PLEINE',
            'valeurs': <String, Object?>{},
          },
        ],
        'reserves': <Map<String, Object?>>[
          <String, Object?>{'code': 'LANGUE_DIFFERENTE'},
        ],
      });
      expect(c.bande, BandeConseil.neConvientPas);
      expect(c.conforme, isFalse);
      final CibleClasse cible = c.cible as CibleClasse;
      expect(cible.id, 'c9');
      expect(cible.numero, 2);
      expect(cible.places, 0);
      expect(cible.enseignant, 'Salma Idrissi');
      expect(
        c.raisons.map((RaisonConseil r) => '${r.code}:${r.sens}'),
        <String>[
          'classe_pleine:bloque',
          'langue_differente:moins',
          'horaire_identique:plus',
        ],
      );
    });
  });

  // « Ce qui manque » du dossier, chaque ligne avec son geste reel ; «
  // demandez-la au tuteur » a son bouton. Sur l'ancien code, ces lignes
  // n'avaient aucun geste : ces tests echouent.
  group('MANQUES-GESTES : chaque manque du dossier a son geste', () {
    List<Override> plus(
      FauxRelanceFamille relance, {
      FicheWhatsapp? whatsapp,
    }) => <Override>[
      portRelanceFamilleProvider.overrideWithValue(relance),
      portCorrectionsDossierProvider.overrideWithValue(_FaussesCorrections()),
      serviceAvatarProvider.overrideWithValue(FauxServiceAvatar()),
      selecteurPhotoProvider.overrideWithValue(
        FauxSelecteurPhoto(
          PhotoEnfant(octets: Uint8List(16), nomFichier: 'photo.jpg'),
        ),
      ),
      if (whatsapp != null)
        portWhatsappDirectionProvider.overrideWithValue(
          FauxWhatsappDirection(whatsapp),
        ),
    ];
    final DossierEleve incomplet = _dossier(
      signaux: const <SignalEleve>[
        SignalEleve.photoManquante,
        SignalEleve.dossierIncomplet,
      ],
    );

    testWidgets('photo : « Ajouter la photo » ouvre la feuille de la photo', (
      tester,
    ) async {
      await _monter(
        tester,
        dossier: incomplet,
        autres: plus(FauxRelanceFamille()),
      );
      final Finder geste = find.byKey(TeteDossier.cleGeste('photo'));
      expect(
        find.descendant(
          of: geste,
          matching: find.text(t.ge.eleves.dossier.corrections.photo.ajouter),
        ),
        findsOneWidget,
      );
      await _toucher(tester, geste);
      expect(find.byType(FeuilleConfirmation), findsOneWidget);
      expect(
        find.text(t.ge.eleves.dossier.corrections.photo.ajouterTitre),
        findsOneWidget,
      );
    });

    testWidgets('classe : « Placer dans une classe » ouvre le placement', (
      tester,
    ) async {
      await _monter(
        tester,
        dossier: incomplet,
        autres: plus(FauxRelanceFamille()),
      );
      expect(find.byKey(TeteDossier.cleManque('classe')), findsOneWidget);
      await _toucher(tester, find.byKey(TeteDossier.cleGeste('classe')));
      expect(find.byKey(PanneauPlacement.cle), findsOneWidget);
    });

    testWidgets('fiche d’inscription : « Relancer la famille » previent la '
        'famille', (tester) async {
      final FauxRelanceFamille relance = FauxRelanceFamille();
      await _monter(tester, dossier: incomplet, autres: plus(relance));
      final Finder bouton = find.descendant(
        of: find.byKey(TeteDossier.cleManque('dossier')),
        matching: find.byKey(RelancerFamille.cle),
      );
      expect(bouton, findsOneWidget);
      await _toucher(tester, bouton);
      expect(relance.relances, <String>['e1']);
      // La meme phrase que le volet, ecrite sur l'objet.
      expect(
        find.descendant(
          of: find.byKey(TeteDossier.cleManque('dossier')),
          matching: find.byKey(RelancerFamille.clePhrase),
        ),
        findsOneWidget,
      );
    });

    // H11-TER (regle 9) : « Relancer » attend le serveur : l'anneau se voit,
    // un second appui ne relance pas deux fois la famille.
    testWidgets('« Relancer la famille » attend le serveur : anneau, un seul '
        'envoi', (tester) async {
      final FauxRelanceFamille relance = FauxRelanceFamille()
        ..accord = Completer<void>();
      await _monter(tester, dossier: incomplet, autres: plus(relance));
      final Finder bouton = find.descendant(
        of: find.byKey(TeteDossier.cleManque('dossier')),
        matching: find.byKey(RelancerFamille.cle),
      );
      await tester.ensureVisible(bouton);
      await tester.pumpAndSettle();
      expect(find.byKey(LienFleche.cleAttente), findsNothing);
      await tester.tap(bouton);
      await tester.pump();
      expect(find.byKey(LienFleche.cleAttente), findsOneWidget);
      await tester.tap(bouton);
      await tester.pump();
      expect(relance.relances, <String>['e1']);
      relance.accord!.complete();
      await tester.pumpAndSettle();
      expect(find.byKey(LienFleche.cleAttente), findsNothing);
      expect(relance.relances, <String>['e1']);
    });

    testWidgets('numero WhatsApp : le composant WhatsApp unique, ses deux '
        'gestes', (tester) async {
      await _monter(
        tester,
        dossier: incomplet,
        autres: plus(
          FauxRelanceFamille(),
          whatsapp: const FicheWhatsapp(
            candidatureId: 'd1',
            peutDemander: true,
            peutAjouter: true,
          ),
        ),
      );
      final Finder ligne = find.byKey(TeteDossier.cleManque('whatsapp'));
      expect(ligne, findsOneWidget);
      expect(
        find.descendant(
          of: ligne,
          matching: find.byKey(LigneWhatsappDirection.cleDemander),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: ligne,
          matching: find.byKey(LigneWhatsappDirection.cleAjouter),
        ),
        findsOneWidget,
      );
    });

    testWidgets('numero connu : aucune ligne WhatsApp dans ce qui manque', (
      tester,
    ) async {
      await _monter(
        tester,
        dossier: incomplet,
        autres: plus(
          FauxRelanceFamille(),
          whatsapp: const FicheWhatsapp(
            candidatureId: 'd1',
            numero: '+33600000000',
          ),
        ),
      );
      expect(find.byKey(TeteDossier.cleManque('whatsapp')), findsNothing);
    });

    testWidgets('sans les droits : aucune ligne n’a de bouton factice, '
        'elle le dit', (tester) async {
      await _monter(
        tester,
        dossier: incomplet,
        capacites: FauxCapacites.aucune(),
        autres: plus(
          FauxRelanceFamille(
            fiche: const FicheRelance(
              manques: <ManqueFamille>[ManqueFamille.dossier],
            ),
          ),
        ),
      );
      expect(find.byKey(TeteDossier.cleGeste('photo')), findsNothing);
      expect(find.byKey(TeteDossier.cleGeste('classe')), findsNothing);
      expect(find.byKey(RelancerFamille.cle), findsNothing);
      expect(find.byKey(TeteDossier.cleSansGeste), findsNWidgets(2));
      expect(find.byKey(RelancerFamille.cleRaison), findsWidgets);
    });

    // FINITIONS2 : hors connexion, la ligne dit la connexion pour un compte qui
    // a le droit du geste, et le refus de droit sinon (le retour du reseau n'y
    // changerait rien).
    String sansGeste(WidgetTester tester, String code) =>
        tester
            .widget<Text>(
              find.descendant(
                of: find.byKey(TeteDossier.cleManque(code)),
                matching: find.byKey(TeteDossier.cleSansGeste),
              ),
            )
            .data ??
        '';
    final r = t.ge.eleves.relanceFamille;

    testWidgets('hors connexion, avec les droits : la photo et la classe '
        'disent la connexion', (tester) async {
      await _monter(
        tester,
        dossier: incomplet,
        horsLigne: true,
        autres: plus(FauxRelanceFamille()),
      );
      expect(find.byKey(TeteDossier.cleGeste('photo')), findsNothing);
      expect(find.byKey(TeteDossier.cleGeste('classe')), findsNothing);
      expect(sansGeste(tester, 'photo'), r.sansReseau);
      expect(sansGeste(tester, 'classe'), r.sansReseau);
    });

    testWidgets('hors connexion, sans les droits : la photo et la classe '
        'disent le refus de droit, jamais la connexion', (tester) async {
      await _monter(
        tester,
        dossier: incomplet,
        horsLigne: true,
        capacites: FauxCapacites.aucune(),
        autres: plus(FauxRelanceFamille()),
      );
      expect(sansGeste(tester, 'photo'), r.sansGeste);
      expect(sansGeste(tester, 'classe'), r.sansGeste);
      expect(find.text(r.sansReseau), findsNothing);
    });

    testWidgets('section Classe : « Demander au tuteur » relance la famille', (
      tester,
    ) async {
      final FauxRelanceFamille relance = FauxRelanceFamille();
      await _monter(
        tester,
        dossier: _dossier(
          signaux: const <SignalEleve>[SignalEleve.photoManquante],
        ),
        autres: plus(relance),
      );
      final Finder bouton = find.descendant(
        of: find.byKey(SectionPlacementDossier.cleDemanderTuteur),
        matching: find.byKey(RelancerFamille.cle),
      );
      expect(
        find.descendant(
          of: bouton,
          matching: find.text(t.ge.eleves.relanceFamille.demanderTuteur),
        ),
        findsOneWidget,
      );
      await _toucher(tester, bouton);
      expect(relance.relances, <String>['e1']);
    });
  });

  // Lignes 19, 47 et 48 : les corrections du dossier (photo, langue de cours,
  // etape du programme publie) et le contact note.
  group('LOT 5A : corrections du dossier', () {
    List<Override> lot5(
      _FaussesCorrections c, {
      FauxServiceAvatar? avatar,
    }) => <Override>[
      portCorrectionsDossierProvider.overrideWithValue(c),
      languesCoursProvider.overrideWith(
        (Ref _) async => const <LangueCours>[
          LangueCours(code: 'fr', nom: 'Français'),
          LangueCours(code: 'en', nom: 'English'),
        ],
      ),
      serviceAvatarProvider.overrideWithValue(avatar ?? FauxServiceAvatar()),
      selecteurPhotoProvider.overrideWithValue(
        FauxSelecteurPhoto(
          PhotoEnfant(octets: Uint8List(16), nomFichier: 'photo.jpg'),
        ),
      ),
    ];

    Future<void> motif(WidgetTester tester) async {
      await tester.enterText(_champsFeuille().last, 'Erreur de saisie');
      await _toucher(tester, find.byKey(FeuilleConfirmation.cleConfirmer));
    }

    // Revue du 14/12 (B2) : sans classe, l'etape posee a la main se lit
    // dans la Progression ; jamais « aucune etape » sous « Etape definie ».
    testWidgets('etape sans classe : lue, nommee, jamais « aucune etape »', (
      tester,
    ) async {
      final _FaussesCorrections c = _FaussesCorrections()
        ..faitsRendus = FaitsCorrections(
          etape: (par: 'Bilal S.', le: DateTime.utc(2026, 12, 13, 8)),
          nomEtape: 'Les lettres',
          etapeEnCours: 'Les lettres',
        );
      await _monter(tester, autres: lot5(c));
      await _toucher(tester, find.text(t.ge.eleves.dossier.details.afficher));
      final Finder section = find.byKey(
        FicheEleveDirectionPage.cleSection('progression'),
      );
      expect(
        find.descendant(
          of: section,
          matching: find.text(t.admin.ficheEleve.progression.aucune),
        ),
        findsNothing,
      );
      expect(
        find.descendant(of: section, matching: find.text('Les lettres')),
        findsOneWidget,
      );
      final Iterable<String> phrases = tester
          .widgetList<Text>(
            find.descendant(of: section, matching: find.byType(Text)),
          )
          .map((Text x) => x.data ?? '');
      expect(
        phrases.any(
          (String x) => x.contains('Les lettres') && x.contains('Bilal S.'),
        ),
        isTrue,
      );
    });

    testWidgets('la photo : choisie, deposee dans le dossier, posee', (
      tester,
    ) async {
      final _FaussesCorrections c = _FaussesCorrections();
      final FauxServiceAvatar avatar = FauxServiceAvatar();
      await _monter(tester, autres: lot5(c, avatar: avatar));
      await _toucher(tester, find.byKey(ChangerPhotoDossier.cle));
      // Sans photo choisie, rien ne part.
      await motif(tester);
      expect(c.gestes, isEmpty);
      expect(find.byKey(FeuilleConfirmation.cleErreur), findsOneWidget);
      await _toucher(
        tester,
        find.byKey(const ValueKey<String>('dossier-photo-choisir')),
      );
      await _toucher(tester, find.byKey(FeuilleConfirmation.cleConfirmer));
      // Le depot est ouvert avant l'envoi, le fichier va dans le dossier de
      // l'eleve, la cle est posee avec le motif.
      expect(c.gestes.first, 'preparer:e1');
      expect(avatar.depots.single.eleveId, 'e1');
      expect(c.gestes.last, 'photo:e1:e1/1.jpg:Erreur de saisie');
    });

    testWidgets('la phrase ecrite sur l objet : qui, quand', (tester) async {
      final _FaussesCorrections c = _FaussesCorrections()
        ..faitsRendus = FaitsCorrections(
          photo: (par: 'Amina K.', le: DateTime.utc(2026, 12, 14, 9, 30)),
          etape: (par: 'Bilal S.', le: DateTime.utc(2026, 12, 13, 8)),
        );
      await _monter(tester, autres: lot5(c));
      final String photo = tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(ChangerPhotoDossier.clePhrase),
              matching: find.byType(Text),
            ),
          )
          .data!;
      expect(photo, startsWith('Photo changée par'));
      expect(photo, contains('Amina K.'));
      expect(photo, contains('2026'));
      final String etape = tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(DefinirEtapeDossier.clePhrase),
              matching: find.byType(Text),
            ),
          )
          .data!;
      expect(etape, startsWith('Étape définie par'));
      expect(etape, contains('Bilal S.'));
    });

    testWidgets('sans la capacite, ni photo ni langue a corriger', (
      tester,
    ) async {
      await _monter(
        tester,
        capacites: FauxCapacites.liste(const <CapaciteDirection>[
          CapaciteDirection.elevesVoir,
        ]),
        autres: lot5(_FaussesCorrections()),
      );
      expect(find.byKey(ChangerPhotoDossier.cle), findsNothing);
      expect(find.byKey(CorrigerLangueDossier.cle), findsNothing);
      expect(find.byKey(DefinirEtapeDossier.cle), findsNothing);
    });

    testWidgets('la langue de cours : choisie dans le catalogue, avec motif', (
      tester,
    ) async {
      final _FaussesCorrections c = _FaussesCorrections();
      await _monter(tester, autres: lot5(c));
      await _toucher(tester, find.text(t.ge.eleves.dossier.details.afficher));
      await _toucher(tester, find.byKey(CorrigerLangueDossier.cle));
      await _toucher(
        tester,
        find.byKey(const ValueKey<String>('dossier-langue-en')),
      );
      await motif(tester);
      expect(c.gestes.single, 'langue:e1:en:Erreur de saisie');
    });

    testWidgets('l etape : seulement le programme publie', (tester) async {
      final _FaussesCorrections c = _FaussesCorrections();
      await _monter(tester, autres: lot5(c));
      await _toucher(tester, find.byKey(DefinirEtapeDossier.cle));
      await _toucher(tester, find.text('Les lettres'));
      await motif(tester);
      expect(c.gestes.single, 'etape:e1:n1:Erreur de saisie');
    });

    testWidgets('sans programme publie : pas de bouton, la phrase vraie', (
      tester,
    ) async {
      final _FaussesCorrections c = _FaussesCorrections()
        ..etapes = const <NiveauProgramme>[];
      await _monter(tester, autres: lot5(c));
      expect(find.byKey(DefinirEtapeDossier.cle), findsNothing);
      expect(find.byKey(DefinirEtapeDossier.cleSansProgramme), findsOneWidget);
    });

    testWidgets('noter un contact : canal, jour, texte, et la note le porte', (
      tester,
    ) async {
      final _Monte m = await _monter(
        tester,
        notes: <List<NoteEleve>>[
          <NoteEleve>[
            NoteEleve(
              id: 'n1',
              texte: 'Le pere confirme le mardi',
              retirable: false,
              auteur: 'Amina K.',
              creeLe: DateTime(2026, 12, 14, 10),
              contactCanal: 'appel',
              contactLe: DateTime(2026, 12, 14, 9),
            ),
          ],
        ],
        autres: lot5(_FaussesCorrections()),
      );
      expect(find.textContaining('Appel, le'), findsOneWidget);
      await _toucher(tester, find.text(t.ge.eleves.dossier.notes.contact));
      await tester.enterText(
        find
            .descendant(
              of: find.byKey(SectionNotesDossier.cle),
              matching: find.byType(TextField),
            )
            .last,
        'Rappel fait',
      );
      // Sans canal, rien ne part : la phrase le dit sous le champ.
      await _toucher(tester, find.byKey(SectionNotesDossier.cleAjouter));
      expect(m.notes.gestes, isEmpty);
      expect(find.text(t.ge.eleves.dossier.notes.canalManque), findsOneWidget);
      await _toucher(
        tester,
        find.byKey(SectionNotesDossier.cleCanal('whatsapp')),
      );
      await _toucher(tester, find.byKey(SectionNotesDossier.cleAjouter));
      expect(m.notes.gestes.single['geste'], 'contact');
      expect(m.notes.gestes.single['canal'], 'whatsapp');
      expect(m.notes.gestes.single['texte'], 'Rappel fait');
      expect(
        ProviderScope.containerOf(
          tester.element(find.byKey(SectionNotesDossier.cle)),
        ).read(avisEphemereProvider),
        t.ge.eleves.dossier.notes.contactNote,
      );
    });

    group('captures LOT 5A', skip: sautSansCapture, () {
      setUp(masquerRubanDebug);
      setUpAll(() async {
        await LocaleSettings.setLocale(AppLocale.en);
        await LocaleSettings.setLocale(AppLocale.ar);
        await LocaleSettings.setLocale(AppLocale.fr);
      });

      Future<void> dossier5a(
        WidgetTester tester,
        String nom,
        Size taille, {
        TextDirection? direction,
        bool feuilleEtape = false,
        Key? feuille,
      }) async {
        // Des donnees coherentes : chaque phrase ecrite sur l'objet a sa
        // ligne au journal, et l'etape definie est l'etape en cours.
        final _FaussesCorrections c = _FaussesCorrections()
          ..faitsRendus = FaitsCorrections(
            photo: (par: 'Amina K.', le: DateTime.utc(2026, 12, 14, 9, 30)),
            langue: (par: 'Amina K.', le: DateTime.utc(2026, 12, 14, 9, 35)),
            etape: (par: 'Bilal S.', le: DateTime.utc(2026, 12, 13, 8)),
            nomEtape: 'Les lettres',
            etapeEnCours: 'Les lettres',
          );
        LigneJournal ligne(String geste, String par, DateTime le) =>
            LigneJournal(
              le: le,
              geste: geste,
              par: par,
              parAgent: false,
              code: 'fait',
            );
        await _monter(
          tester,
          taille: taille,
          direction: direction,
          dossier: _dossier(
            journal: <LigneJournal>[
              ligne(
                'noter_contact_eleve',
                'Amina K.',
                DateTime(2026, 12, 14, 10),
              ),
              ligne(
                'corriger_langue_cours',
                'Amina K.',
                DateTime(2026, 12, 14, 9, 35),
              ),
              ligne(
                'poser_photo_eleve_direction',
                'Amina K.',
                DateTime(2026, 12, 14, 9, 30),
              ),
              ligne(
                'definir_etape_eleve',
                'Bilal S.',
                DateTime(2026, 12, 13, 8),
              ),
            ],
          ),
          notes: <List<NoteEleve>>[
            <NoteEleve>[
              NoteEleve(
                id: 'n1',
                texte: 'Le pere confirme le mardi soir.',
                retirable: true,
                auteur: 'Amina K.',
                creeLe: DateTime(2026, 12, 14, 10),
                contactCanal: 'appel',
                contactLe: DateTime(2026, 12, 14, 9),
              ),
            ],
          ],
          autres: <Override>[
            ...lot5(c),
            portWhatsappDirectionProvider.overrideWithValue(_WhatsappCapture()),
          ],
        );
        await _toucher(tester, find.text(t.ge.eleves.dossier.details.afficher));
        await _toucher(tester, find.text(t.ge.eleves.dossier.notes.contact));
        if (feuilleEtape) {
          await _toucher(tester, find.byKey(DefinirEtapeDossier.cle));
          // Le choix dans la feuille (l'etape en cours est aussi ecrite dans
          // la Progression, derriere).
          await _toucher(tester, find.text('Les lettres').last);
        }
        if (feuille != null) {
          await tester.ensureVisible(find.byKey(feuille));
          await _toucher(tester, find.byKey(feuille));
        }
        debugPrint('PNG ${await capturerVue(tester, nom)}');
      }

      for (final (String l, AppLocale langue) in <(String, AppLocale)>[
        ('fr', AppLocale.fr),
        ('en', AppLocale.en),
        ('ar', AppLocale.ar),
      ]) {
        for (final Size taille in <Size>[
          const Size(390, 4200),
          const Size(1280, 2600),
          const Size(1440, 2600),
        ]) {
          testWidgets('lot5a dossier $l ${taille.width.toInt()}', (
            tester,
          ) async {
            LocaleSettings.setLocaleSync(langue);
            addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
            await dossier5a(
              tester,
              'lot5a_dossier_${l}_${taille.width.toInt()}',
              taille,
              direction: l == 'ar' ? TextDirection.rtl : null,
            );
          });
        }
      }
      testWidgets('lot5a feuille etape fr 1440', (tester) async {
        await dossier5a(
          tester,
          'lot5a_feuille_etape_fr_1440',
          const Size(1440, 1000),
          feuilleEtape: true,
        );
      });
      for (final (String quoi, Key cle) in <(String, Key)>[
        ('photo', ChangerPhotoDossier.cle),
        ('langue', CorrigerLangueDossier.cle),
      ]) {
        for (final Size taille in <Size>[
          const Size(390, 1400),
          const Size(1280, 1000),
        ]) {
          testWidgets('lot5a feuille $quoi fr ${taille.width.toInt()}', (
            tester,
          ) async {
            await dossier5a(
              tester,
              'lot5a_feuille_${quoi}_fr_${taille.width.toInt()}',
              taille,
              feuille: cle,
            );
          });
        }
      }
    });
  });

  group('notes internes (C3)', () {
    const NoteEleve moi = NoteEleve(
      id: 'n1',
      texte: 'Parle peu au debut',
      retirable: true,
      auteur: 'Sofia B.',
    );
    const NoteEleve autre = NoteEleve(
      id: 'n2',
      texte: 'A besoin de calme',
      retirable: false,
      auteur: 'Omar K.',
    );

    testWidgets(
      'la liste, la consigne fixe, et « Retirer » seulement sur les notes de la personne',
      (tester) async {
        await _monter(
          tester,
          notes: const <List<NoteEleve>>[
            <NoteEleve>[moi, autre],
          ],
        );
        expect(find.byKey(SectionNotesDossier.cle), findsOneWidget);
        expect(find.textContaining('Parle peu au debut'), findsOneWidget);
        expect(find.textContaining('A besoin de calme'), findsOneWidget);
        expect(find.text('Jamais d\'information médicale.'), findsOneWidget);
        expect(
          find.byKey(SectionNotesDossier.cleRetirer('n1')),
          findsOneWidget,
        );
        expect(find.byKey(SectionNotesDossier.cleRetirer('n2')), findsNothing);
      },
    );

    testWidgets('sans les deux capacites : la section n\'existe pas', (
      tester,
    ) async {
      await _monter(
        tester,
        capacites: FauxCapacites.liste(<CapaciteDirection>[
          CapaciteDirection.elevesVoir,
        ]),
        notes: const <List<NoteEleve>>[
          <NoteEleve>[moi],
        ],
      );
      expect(find.byKey(SectionNotesDossier.cle), findsNothing);
      await _monter(
        tester,
        capacites: FauxCapacites.liste(<CapaciteDirection>[
          CapaciteDirection.elevesNoter,
        ]),
      );
      expect(find.byKey(SectionNotesDossier.cle), findsNothing);
    });

    testWidgets('une note vide est refusee, une note ecrite part avec sa cle', (
      tester,
    ) async {
      final _Monte m = await _monter(tester);
      expect(find.text('Aucune note pour cet élève.'), findsOneWidget);
      await _toucher(tester, find.byKey(SectionNotesDossier.cleAjouter));
      expect(m.notes.gestes, isEmpty);
      expect(find.text('Écrivez une note de 1 à 2000 signes.'), findsOneWidget);
      await tester.enterText(
        find.descendant(
          of: find.byKey(SectionNotesDossier.cle),
          matching: find.byType(TextField),
        ),
        'Tres attentive',
      );
      await _toucher(tester, find.byKey(SectionNotesDossier.cleAjouter));
      expect(m.notes.gestes.single['geste'], 'ajouter');
      expect(m.notes.gestes.single['texte'], 'Tres attentive');
      expect(m.notes.gestes.single['cle'], isNotEmpty);
      // Le retour passe par l'avis en haut (un seul canal).
      expect(
        ProviderScope.containerOf(
          tester.element(find.byKey(SectionNotesDossier.cle)),
        ).read(avisEphemereProvider),
        'La note est ajoutée.',
      );
    });

    testWidgets('retirer : le motif est obligatoire, puis le geste part', (
      tester,
    ) async {
      final _Monte m = await _monter(
        tester,
        notes: const <List<NoteEleve>>[
          <NoteEleve>[moi],
        ],
      );
      await _toucher(tester, find.byKey(SectionNotesDossier.cleRetirer('n1')));
      await _toucher(tester, find.byKey(FeuilleConfirmation.cleConfirmer));
      expect(m.notes.gestes, isEmpty);
      expect(find.byKey(FeuilleConfirmation.cleErreur), findsOneWidget);
      await tester.enterText(_champsFeuille().last, 'Ecrite par erreur');
      await _toucher(tester, find.byKey(FeuilleConfirmation.cleConfirmer));
      expect(m.notes.gestes.single['geste'], 'retirer');
      expect(m.notes.gestes.single['note'], 'n1');
      expect(m.notes.gestes.single['motif'], 'Ecrite par erreur');
    });

    testWidgets('« non_auteur » est traduit', (tester) async {
      await _monter(
        tester,
        refusRetraitNote: 'non_auteur',
        notes: const <List<NoteEleve>>[
          <NoteEleve>[moi],
        ],
      );
      await _toucher(tester, find.byKey(SectionNotesDossier.cleRetirer('n1')));
      await tester.enterText(_champsFeuille().last, 'Ecrite par erreur');
      await _toucher(tester, find.byKey(FeuilleConfirmation.cleConfirmer));
      expect(
        find.text('Seul l\'auteur d\'une note peut la retirer.'),
        findsOneWidget,
      );
    });

    testWidgets('la page suivante se lit par le curseur du serveur', (
      tester,
    ) async {
      await _monter(
        tester,
        notes: const <List<NoteEleve>>[
          <NoteEleve>[moi],
          <NoteEleve>[autre],
        ],
      );
      expect(find.textContaining('A besoin de calme'), findsNothing);
      final Finder plus = find.descendant(
        of: find.byKey(SectionNotesDossier.cle),
        matching: find.text('Voir plus'),
      );
      await _toucher(tester, plus);
      expect(find.textContaining('A besoin de calme'), findsOneWidget);
    });
  });

  group('suppression du compte (G3 bis)', () {
    testWidgets('le menu « ... » propose la suppression, avec sa confirmation', (
      tester,
    ) async {
      final _Monte m = await _monter(tester);
      await _toucher(tester, find.byKey(MenuSuppressionDossier.cle));
      await _toucher(tester, find.text('Supprimer ce compte'));
      // La meme confirmation que dans « Comptes » : elle dit ce qui disparait.
      expect(find.textContaining('Supprimer le compte de'), findsWidgets);
      expect(m.retraits.envois, isEmpty);
      await _toucher(tester, find.text('Supprimer le compte').last);
      expect(m.retraits.envois.single, <String>['e1']);
      // Le compte n'existe plus : retour a la liste des eleves.
      expect(find.text('liste-eleves'), findsOneWidget);
    });

    testWidgets('sans la capacite comptes.supprimer : rien', (tester) async {
      await _monter(
        tester,
        capacites: FauxCapacites.liste(<CapaciteDirection>[
          CapaciteDirection.elevesVoir,
        ]),
      );
      expect(find.byKey(MenuSuppressionDossier.cle), findsNothing);
    });
  });

  test(
    'chaque refus de placement du serveur a sa phrase, qui dit quoi faire',
    () {
      const List<String> codes = <String>[
        'eleve_non_officiel',
        'classe_fermee',
        'classe_pleine',
        'deja_en_classe',
        'type_incompatible',
        'genre_incompatible',
        'genre_classe_a_regler',
        'genre_eleve_inconnu',
        'mixite_enfants_fermee',
        'fratrie_meme_classe',
        'photo_manquante',
        'horaire_impossible',
      ];
      final String autre = phraseDuCode(
        t,
        'inconnu_zzz',
        const <String, Object?>{},
      );
      for (final String c in codes) {
        final String phrase = phraseDuCode(t, c, const <String, Object?>{});
        expect(phrase, isNot(autre), reason: c);
        // K-59 : la phrase dit quoi faire (deux-points puis une consigne).
        expect(phrase, contains('\u00a0:'), reason: c);
      }
    },
  );

  group('V1-BRANCHER-NOMS : nom a verifier et lien de l\'enfant', () {
    const LigneNomAVerifier doublon = LigneNomAVerifier(
      id: 'e1',
      role: 'student',
      prenom: 'Yasmine Benali',
      nom: 'Benali',
      motifs: <MotifNom>[MotifNom.nomDansPrenom],
    );

    TextField champ(WidgetTester tester, Key k) =>
        tester.widget<TextField>(find.byKey(k));

    testWidgets('sans nom a verifier : ni ligne ni lien suppose', (
      tester,
    ) async {
      await _monter(tester, dossier: _dossier());
      expect(find.byKey(BlocNomAVerifier.cle), findsNothing);
      expect(find.byKey(TeteDossier.cleLien), findsNothing);
      expect(find.textContaining('Lien avec le titulaire'), findsNothing);
    });

    testWidgets('le lien de l\'enfant : ce que la famille a ecrit', (
      tester,
    ) async {
      await _monter(
        tester,
        dossier: _dossier(
          lien: const LienEnfant(lien: LienTitulaire.autre, precision: 'nièce'),
        ),
      );
      expect(find.text('Lien avec le titulaire : nièce'), findsOneWidget);
    });

    testWidgets('le lien de l\'enfant : le mot du lien choisi', (tester) async {
      await _monter(
        tester,
        dossier: _dossier(
          lien: const LienEnfant(lien: LienTitulaire.oncleTante),
        ),
      );
      expect(
        find.text('Lien avec le titulaire : oncle ou tante'),
        findsOneWidget,
      );
    });

    testWidgets(
      'la ligne dit le motif en mots et propose « Corriger le nom »',
      (tester) async {
        await _monter(
          tester,
          noms: FauxNomsAVerifier(<LigneNomAVerifier>[doublon]),
        );
        expect(find.byKey(BlocNomAVerifier.cle), findsOneWidget);
        expect(find.text('Nom à vérifier'), findsOneWidget);
        expect(
          find.text('Le nom de famille est déjà écrit dans le prénom.'),
          findsOneWidget,
        );
        expect(find.byKey(BlocNomAVerifier.cleCorriger), findsOneWidget);
      },
    );

    testWidgets('sans la capacite de corriger : le motif, pas le geste', (
      tester,
    ) async {
      await _monter(
        tester,
        capacites: FauxCapacites.aucune(),
        noms: FauxNomsAVerifier(<LigneNomAVerifier>[doublon]),
      );
      expect(find.byKey(BlocNomAVerifier.cle), findsOneWidget);
      expect(find.byKey(BlocNomAVerifier.cleCorriger), findsNothing);
    });

    testWidgets(
      'les champs partent de la proposition, le motif est obligatoire',
      (tester) async {
        final FauxNomsAVerifier faux = FauxNomsAVerifier(<LigneNomAVerifier>[
          doublon,
        ]);
        await _monter(tester, noms: faux);
        await _toucher(tester, find.byKey(BlocNomAVerifier.cleCorriger));
        expect(
          champ(tester, FeuilleCorrigerNom.clePrenom).controller!.text,
          'Yasmine',
        );
        expect(
          champ(tester, FeuilleCorrigerNom.cleNom).controller!.text,
          'Benali',
        );
        // Sans motif : refuse, rien ne part.
        await _toucher(tester, find.byKey(FeuilleConfirmation.cleConfirmer));
        expect(faux.corrections, isEmpty);
        expect(find.byKey(FeuilleConfirmation.cleErreur), findsOneWidget);
        await tester.enterText(
          _champsFeuille().last,
          'Saisie en double confirmee avec la famille',
        );
        await _toucher(tester, find.byKey(FeuilleConfirmation.cleConfirmer));
        expect(faux.corrections.single['profil'], 'e1');
        expect(faux.corrections.single['prenom'], 'Yasmine');
        expect(faux.corrections.single['nom'], 'Benali');
        expect(faux.corrections.single['motif'], isNotEmpty);
        expect(faux.corrections.single['cle'], isNotEmpty);
        expect(find.text('Nom corrigé : Yasmine Benali.'), findsOneWidget);
      },
    );

    testWidgets('les memes valeurs : « Confirmer le nom », rien ne change', (
      tester,
    ) async {
      const LigneNomAVerifier mot = LigneNomAVerifier(
        id: 'e1',
        role: 'student',
        prenom: 'Mohamed',
        nom: 'Mohamed Mohamed',
        motifs: <MotifNom>[MotifNom.motRepeteDansNom],
      );
      final FauxNomsAVerifier faux = FauxNomsAVerifier(<LigneNomAVerifier>[
        mot,
      ]);
      await _monter(tester, noms: faux);
      await _toucher(tester, find.byKey(BlocNomAVerifier.cleCorriger));
      // La proposition retire le mot en double.
      expect(
        champ(tester, FeuilleCorrigerNom.cleNom).controller!.text,
        'Mohamed',
      );
      expect(find.text('Corriger le nom'), findsWidgets);
      // Le nom est voulu : la direction le remet tel quel.
      await tester.enterText(
        find.byKey(FeuilleCorrigerNom.cleNom),
        'Mohamed Mohamed',
      );
      await tester.pumpAndSettle();
      expect(find.text('Confirmer le nom'), findsOneWidget);
      await tester.enterText(
        _champsFeuille().last,
        'Le nom est bien celui de la famille',
      );
      await _toucher(tester, find.byKey(FeuilleConfirmation.cleConfirmer));
      expect(faux.corrections.single['nom'], 'Mohamed Mohamed');
      expect(
        find.text('Nom confirmé : Mohamed Mohamed Mohamed.'),
        findsOneWidget,
      );
    });

    for (final (String code, String phrase) in <(String, String)>[
      (
        'parametre_invalide',
        'Le prénom et le nom de famille sont obligatoires : remplissez les deux champs, puis réessayez.',
      ),
      (
        'introuvable',
        'Cette personne n\'existe plus ou n\'est plus active : rouvrez la liste des noms à vérifier.',
      ),
      (
        'etat_incompatible',
        'Seul le nom d\'un élève ou d\'un titulaire se corrige ici : ouvrez son dossier pour voir son état.',
      ),
      (
        'rien_a_changer',
        'Le nom est déjà celui-là : choisissez « Confirmer le nom ».',
      ),
      ('motif_requis', 'Écrivez un motif de 3 à 500 signes, puis réessayez.'),
      (
        'cle_deja_utilisee',
        'Cette correction a déjà servi pour autre chose : fermez la feuille, rouvrez le dossier, puis recommencez.',
      ),
      (
        'doublon_probable',
        'Une personne portant ce nom existe déjà. Vérifiez qu\'il ne s\'agit pas d\'un doublon, puis réessayez avec un autre nom.',
      ),
    ]) {
      testWidgets('refus $code : sa phrase, qui dit quoi faire', (
        tester,
      ) async {
        final FauxNomsAVerifier faux = FauxNomsAVerifier(<LigneNomAVerifier>[
          doublon,
        ])..refus = GesteRefuse(code);
        await _monter(tester, noms: faux);
        await _toucher(tester, find.byKey(BlocNomAVerifier.cleCorriger));
        await tester.enterText(
          _champsFeuille().last,
          'Verifie avec la famille',
        );
        await _toucher(tester, find.byKey(FeuilleConfirmation.cleConfirmer));
        expect(find.text(phrase), findsOneWidget);
        expect(find.textContaining('connexion'), findsNothing);
      });
    }

    testWidgets('un refus de droit : la phrase du droit, pas « connexion »', (
      tester,
    ) async {
      final FauxNomsAVerifier faux = FauxNomsAVerifier(<LigneNomAVerifier>[
        doublon,
      ])..refus = const CapaciteManquante();
      await _monter(tester, noms: faux);
      await _toucher(tester, find.byKey(BlocNomAVerifier.cleCorriger));
      await tester.enterText(_champsFeuille().last, 'Verifie avec la famille');
      await _toucher(tester, find.byKey(FeuilleConfirmation.cleConfirmer));
      expect(find.textContaining('connexion'), findsNothing);
      expect(find.byKey(FeuilleConfirmation.cleErreur), findsOneWidget);
    });
  });

  group('captures R3 V1-BRANCHER-NOMS', skip: sautSansCapture, () {
    const LigneNomAVerifier doublon = LigneNomAVerifier(
      id: 'e1',
      role: 'student',
      prenom: 'Yasmine Benali',
      nom: 'Benali',
      motifs: <MotifNom>[MotifNom.nomDansPrenom],
    );

    Future<void> prendre(WidgetTester tester, String nom) async =>
        debugPrint('PNG ${await capturerVue(tester, nom)}');

    for (final (String nom, Size taille) in <(String, Size)>[
      ('fr_1440', const Size(1440, 1300)),
      ('fr_1280', const Size(1280, 1300)),
      ('fr_390', const Size(390, 2400)),
    ]) {
      testWidgets('dossier $nom', (tester) async {
        await _monter(
          tester,
          taille: taille,
          dossier: _dossier(
            lien: const LienEnfant(
              lien: LienTitulaire.autre,
              precision: 'nièce',
            ),
          ),
          noms: FauxNomsAVerifier(<LigneNomAVerifier>[doublon]),
        );
        await prendre(tester, 'dossier_nom_a_verifier_$nom');
      });
      testWidgets('feuille $nom', (tester) async {
        await _monter(
          tester,
          taille: taille,
          noms: FauxNomsAVerifier(<LigneNomAVerifier>[doublon]),
        );
        await _toucher(tester, find.byKey(BlocNomAVerifier.cleCorriger));
        await prendre(tester, 'feuille_corriger_nom_$nom');
      });
    }

    testWidgets('feuille, refus, 1440', (tester) async {
      final FauxNomsAVerifier faux = FauxNomsAVerifier(<LigneNomAVerifier>[
        doublon,
      ])..refus = const GesteRefuse('doublon_probable');
      await _monter(tester, taille: const Size(1440, 1300), noms: faux);
      await _toucher(tester, find.byKey(BlocNomAVerifier.cleCorriger));
      await tester.enterText(_champsFeuille().last, 'Verifie avec la famille');
      await _toucher(tester, find.byKey(FeuilleConfirmation.cleConfirmer));
      await prendre(tester, 'feuille_corriger_nom_refus_fr_1440');
    });

    group('arabe', () {
      setUp(() => LocaleSettings.setLocale(AppLocale.ar));
      tearDown(() => LocaleSettings.setLocale(AppLocale.fr));
      testWidgets('feuille, arabe, 1440', (tester) async {
        await _monter(
          tester,
          taille: const Size(1440, 1300),
          direction: TextDirection.rtl,
          noms: FauxNomsAVerifier(<LigneNomAVerifier>[doublon]),
        );
        await _toucher(tester, find.byKey(BlocNomAVerifier.cleCorriger));
        await prendre(tester, 'feuille_corriger_nom_ar_1440');
      });
    });
  });

  group('rafraichissement de session (CONTRAT-V1 §4.6)', () {
    NotificationTuteur notif(String id, String evenement, {bool lue = false}) =>
        NotificationTuteur(
          id: id,
          titre: 't',
          date: DateTime(2026, 11, 29),
          evenement: evenement,
          lue: lue,
        );

    test('seuls les trois evenements, non lus, une seule fois', () {
      final Set<String> traitees = <String>{};
      final List<NotificationTuteur> liste = <NotificationTuteur>[
        notif('1', 'compte_corrige'),
        notif('2', 'enfant_ajoute'),
        notif('3', 'capacites_changees'),
        notif('4', 'paiement_recu'),
        notif('5', 'compte_corrige', lue: true),
      ];
      expect(aTraiterPourLaSession(liste, traitees).map((n) => n.id), <String>[
        '1',
        '2',
        '3',
      ]);
      traitees.add('1');
      expect(aTraiterPourLaSession(liste, traitees).map((n) => n.id), <String>[
        '2',
        '3',
      ]);
    });

    test(
      'la notification renouvelle la session et relit les capacites',
      () async {
        final _SourceCompteuse source = _SourceCompteuse();
        final FauxCapacites caps = FauxCapacites.toutes();
        final ProviderContainer c = ProviderContainer(
          overrides: <Override>[
            sourceSessionProvider.overrideWithValue(source),
            portCapacitesDirectionProvider.overrideWithValue(caps),
          ],
        );
        addTearDown(c.dispose);
        await c.read(capacitesDirectionProvider.future);
        expect(caps.lectures, 1);
        final Provider<int> sonde = Provider<int>((Ref ref) {
          surNotificationsDeSession(ref, <NotificationTuteur>[
            notif('a', 'capacites_changees'),
          ]);
          return 0;
        });
        c.read(sonde);
        await Future<void>.delayed(Duration.zero);
        expect(source.rafraichissements, 1);
        // Relue a la prochaine demande : le provider a ete invalide.
        await c.read(capacitesDirectionProvider.future);
        expect(caps.lectures, 2);
        // La meme notification ne renouvelle pas deux fois.
        final Provider<int> sonde2 = Provider<int>((Ref ref) {
          surNotificationsDeSession(ref, <NotificationTuteur>[
            notif('a', 'capacites_changees'),
          ]);
          return 0;
        });
        c.read(sonde2);
        await Future<void>.delayed(Duration.zero);
        expect(source.rafraichissements, 1);
      },
    );
  });

  group('captures R3 V1-GESTES-SUITE', skip: sautSansCapture, () {
    setUp(masquerRubanDebug);

    Future<void> prendre(WidgetTester tester, String nom) async =>
        debugPrint('PNG ${await capturerVue(tester, 'v1_gestes_suite_$nom')}');

    for (final (String nom, Size taille) in <(String, Size)>[
      ('390', const Size(390, 1800)),
      ('1280', const Size(1280, 1100)),
    ]) {
      testWidgets('la famille apres K2 depuis le dossier $nom', (tester) async {
        final _Monte m = await _monter(tester, enfant: false, taille: taille);
        await _toucher(tester, find.byKey(MenuCorrectionsDossier.cle));
        await _toucher(tester, find.text('Retirer le profil d\'élève').last);
        await _toucher(tester, find.byKey(FeuilleCorrection.cleContinuer));
        await tester.enterText(_champsFeuille(), 'Inscrite par erreur');
        m.familles.arbres['f1'] = _familleAdulteApresK2;
        await _toucher(tester, find.byKey(FeuilleCorrection.cleConfirmer));
        expect(find.byKey(FamillePage.clePage), findsOneWidget);
        await prendre(tester, 'famille_apres_k2_dossier_$nom');
      });
    }
  });

  // Le journal du dossier ne dit « refuse » que si l'issue du serveur est
  // `refuse`. Noms fictifs.
  group('captures LOT1B-MOTEUR journal', skip: sautSansCapture, () {
    // Sans le ruban rouge DEBUG du mode test.
    setUp(masquerRubanDebug);
    for (final (String nom, Size taille) in <(String, Size)>[
      ('390', const Size(390, 844)),
      ('1280', const Size(1280, 800)),
      ('1440', const Size(1440, 900)),
    ]) {
      testWidgets('journal $nom', (tester) async {
        await _monter(
          tester,
          taille: taille,
          dossier: _dossier(
            journal: <LigneJournal>[
              LigneJournal(
                le: DateTime(2026, 12, 13, 10),
                geste: 'placer_eleve',
                par: 'Sofia B.',
                parAgent: false,
                code: 'classe_pleine',
                issue: 'refuse',
              ),
              LigneJournal(
                le: DateTime(2026, 12, 12, 10),
                geste: 'choisir_carte_vitrine',
                par: 'Sofia B.',
                parAgent: false,
                code: 'demande_envoyee',
              ),
              LigneJournal(
                le: DateTime(2026, 12, 11, 10),
                geste: 'pause_decider',
                par: 'Sofia B.',
                parAgent: false,
                code: 'pause_refusee',
              ),
              LigneJournal(
                le: DateTime(2026, 12, 10, 10),
                geste: 'ajouter_eleve_groupe',
                par: 'Sofia B.',
                parAgent: false,
                code: 'fait',
              ),
            ],
          ),
        );
        await tester.ensureVisible(find.byKey(SectionJournalDossier.cle));
        await tester.pumpAndSettle();
        await tester.drag(find.byType(Scrollable).first, const Offset(0, 120));
        await tester.pumpAndSettle();
        expect(find.textContaining('refusé'), findsOneWidget);
        debugPrint('PNG ${await capturerVue(tester, 'journal_refus_$nom')}');
      });
    }
  });

  // Lignes 12, 13, 14 et 65/72 dans le dossier.
  group('LOT 3B : dossier', () {
    const DossierEleve confirme = DossierEleve(
      phase: PhaseEleve.accepteSansClasse,
      signaux: <SignalEleve>[],
      journal: <LigneJournal>[],
      fuseau: 'Africa/Casablanca',
    );

    testWidgets('ligne 12 : le pays et son drapeau, fuseau confirme', (
      tester,
    ) async {
      await _monter(tester, dossier: confirme);
      expect(find.byKey(TeteDossier.clePays), findsOneWidget);
      expect(find.byKey(PaysEnseignant.drapeauKey), findsOneWidget);
      expect(find.textContaining('Maroc'), findsWidgets);
    });

    testWidgets('ligne 12 : un fuseau a confirmer ne montre ni pays ni '
        'drapeau', (tester) async {
      await _monter(
        tester,
        dossier: const DossierEleve(
          phase: PhaseEleve.accepteSansClasse,
          signaux: <SignalEleve>[],
          journal: <LigneJournal>[],
          fuseau: 'Europe/Paris',
          fuseauAConfirmer: true,
        ),
      );
      expect(find.byKey(TeteDossier.clePays), findsNothing);
      expect(find.byKey(PaysEnseignant.drapeauKey), findsNothing);
    });

    testWidgets('le choix du cours, en une phrase ; tu une fois en classe', (
      tester,
    ) async {
      DossierEleve d(PhaseEleve phase, ChoixCours choix) => DossierEleve(
        phase: phase,
        signaux: const <SignalEleve>[],
        journal: const <LigneJournal>[],
        choixCours: choix,
      );
      final k = t.choixCours.direction;
      for (final (ChoixCours choix, String phrase) in <(ChoixCours, String)>[
        (ChoixCours.aucun, k.aucun),
        (ChoixCours.classe, k.classe),
        (ChoixCours.individuel, k.individuel),
      ]) {
        await _monter(tester, dossier: d(PhaseEleve.accepteSansClasse, choix));
        expect(find.text(phrase), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      }
      await _monter(tester, dossier: d(PhaseEleve.enClasse, ChoixCours.classe));
      expect(find.byKey(TeteDossier.cleChoix), findsNothing);
    });

    testWidgets('lignes 65/72 : « Horaires envoyes le ... » sur l\'objet', (
      tester,
    ) async {
      await _monter(
        tester,
        dossier: DossierEleve(
          phase: PhaseEleve.accepteSansClasse,
          signaux: const <SignalEleve>[],
          journal: const <LigneJournal>[],
          relanceLe: DateTime(2026, 12, 13, 10),
        ),
      );
      expect(find.byKey(TeteDossier.cleRelance), findsOneWidget);
      expect(
        find.text(
          t.ge.eleves.relance.envoyesLe(
            date: dateInsecable(DateTime(2026, 12, 13, 10)),
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets('ligne 13 : « Details » ferme par defaut, le bouton porte '
        'son verbe', (tester) async {
      await _monter(tester, dossier: confirme);
      final k = t.ge.eleves.dossier.details;
      expect(
        find.byKey(FicheEleveDirectionPage.cleSection('details')),
        findsOneWidget,
      );
      expect(
        find.byKey(
          FicheEleveDirectionPage.cleSection('identite'),
          skipOffstage: false,
        ),
        findsNothing,
      );
      await _toucher(tester, find.text(k.afficher));
      expect(
        find.byKey(FicheEleveDirectionPage.cleSection('identite')),
        findsOneWidget,
      );
      expect(
        find.byKey(
          FicheEleveDirectionPage.cleSection('admission'),
          skipOffstage: false,
        ),
        findsOneWidget,
      );
      await _toucher(tester, find.text(k.masquer));
      expect(
        find.byKey(
          FicheEleveDirectionPage.cleSection('identite'),
          skipOffstage: false,
        ),
        findsNothing,
      );
    });

    testWidgets('ligne 14 : une note longue se replie, « Tout lire » la '
        'deplie, « Reduire » la replie ; une note courte n\'a pas de lien', (
      tester,
    ) async {
      final String long = List<String>.filled(
        60,
        'La seance a montre de vrais progres.',
      ).join(' ');
      await _monter(
        tester,
        notes: <List<NoteEleve>>[
          <NoteEleve>[
            NoteEleve(id: 'n1', texte: long, retirable: false),
            const NoteEleve(id: 'n2', texte: 'Courte', retirable: false),
          ],
        ],
      );
      expect(find.byKey(TexteToutLire.cleLien), findsOneWidget);
      final Finder texte = find.textContaining('La seance a montre');
      final double replie = tester.getSize(texte).height;
      await _toucher(tester, find.byKey(TexteToutLire.cleLien));
      expect(tester.getSize(texte).height, greaterThan(replie));
      expect(find.text(t.commun.texteLong.reduire), findsOneWidget);
      await _toucher(tester, find.byKey(TexteToutLire.cleLien));
      expect(tester.getSize(texte).height, replie);
      expect(tester.takeException(), isNull);
    });
  });

  // Le dossier, pays et drapeau du fuseau confirme, « Horaires envoyes le ...
  // », « Details » ferme puis ouvert, « Tout lire ». Noms fictifs.
  group('captures LOT3B-ELEVES dossier', skip: sautSansCapture, () {
    setUp(masquerRubanDebug);
    for (final (String nom, Size taille) in <(String, Size)>[
      ('320', const Size(320, 700)),
      ('390', const Size(390, 844)),
      ('1280', const Size(1280, 800)),
      ('1440', const Size(1440, 900)),
    ]) {
      testWidgets('dossier $nom', (tester) async {
        final String long = List<String>.filled(
          20,
          'La seance a montre de vrais progres en lecture.',
        ).join(' ');
        await _monter(
          tester,
          taille: taille,
          dossier: DossierEleve(
            phase: PhaseEleve.accepteSansClasse,
            signaux: const <SignalEleve>[],
            journal: const <LigneJournal>[],
            fuseau: 'Africa/Casablanca',
            relanceLe: DateTime(2026, 12, 12, 9),
          ),
          notes: <List<NoteEleve>>[
            <NoteEleve>[NoteEleve(id: 'n1', texte: long, retirable: false)],
          ],
        );
        await tester.pumpAndSettle();
        debugPrint(
          'PNG ${await capturerVue(tester, 'lot3b_dossier_tete_$nom')}',
        );
        final Finder details = find.text(t.ge.eleves.dossier.details.afficher);
        await tester.ensureVisible(details);
        await tester.pumpAndSettle();
        await tester.tap(details);
        await tester.pumpAndSettle();
        debugPrint(
          'PNG ${await capturerVue(tester, 'lot3b_dossier_details_$nom')}',
        );
        final Finder lire = find.byKey(TexteToutLire.cleLien);
        await tester.ensureVisible(lire);
        await tester.pumpAndSettle();
        debugPrint(
          'PNG ${await capturerVue(tester, 'lot3b_dossier_tout_lire_$nom')}',
        );
      });
    }
  });
}

class _SourceCompteuse implements SourceSession {
  int rafraichissements = 0;

  @override
  Stream<SessionState> etats() => const Stream<SessionState>.empty();

  @override
  Future<void> rafraichir() async => rafraichissements++;
}

/// Les corrections du dossier, en memoire.
class _FaussesCorrections implements PortCorrectionsDossier {
  FaitsCorrections faitsRendus = const FaitsCorrections();
  List<NiveauProgramme> etapes = const <NiveauProgramme>[
    NiveauProgramme(
      id: 'n1',
      codeTechnique: 'L1',
      nomHumain: 'Les lettres',
      cycle: 'Lecture',
      ordre: 1,
      description: null,
    ),
  ];
  final List<String> gestes = <String>[];

  @override
  Future<FaitsCorrections> faits(String eleveId) async => faitsRendus;

  @override
  Future<List<NiveauProgramme>> etapesPubliees() async => etapes;

  @override
  Future<void> preparerPhoto(String eleveId) async =>
      gestes.add('preparer:$eleveId');

  @override
  Future<ReponseGeste> poserPhoto(
    String eleveId,
    String clePhoto, {
    required String motif,
    required String cle,
  }) async {
    gestes.add('photo:$eleveId:$clePhoto:$motif');
    return const ReponseGeste(ok: true, code: 'fait');
  }

  @override
  Future<ReponseGeste> corrigerLangue(
    String eleveId,
    String langue, {
    required String motif,
    required String cle,
  }) async {
    gestes.add('langue:$eleveId:$langue:$motif');
    return const ReponseGeste(ok: true, code: 'fait');
  }

  @override
  Future<ReponseGeste> definirEtape(
    String eleveId,
    String niveauId, {
    required String motif,
    required String cle,
  }) async {
    gestes.add('etape:$eleveId:$niveauId:$motif');
    return const ReponseGeste(ok: true, code: 'fait');
  }
}

/// La ligne WhatsApp de la famille dans les captures du dossier (numéro jamais
/// donné, une demande faite la veille).
class _WhatsappCapture implements PortWhatsappDirection {
  @override
  Future<FicheWhatsapp> lire(CibleWhatsapp cible) async => FicheWhatsapp(
    candidatureId: 'c1',
    demande: (par: 'Amina K.', le: DateTime.utc(2026, 12, 13, 17)),
    peutDemander: true,
    peutAjouter: true,
  );

  @override
  Future<ReponseGeste> demander(
    String candidatureId, {
    required String cle,
  }) async => const ReponseGeste(ok: true, code: 'fait');

  @override
  Future<ReponseGeste> ajouter(
    String candidatureId,
    String numero, {
    required String motif,
    required String cle,
  }) async => const ReponseGeste(ok: true, code: 'fait');
}
