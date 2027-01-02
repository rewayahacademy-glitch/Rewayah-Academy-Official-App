// Les livres de classe dans la salle (directeur, 23/12/2026 : « pour que
// l'enseignant puisse les partager en classe comme le Moussaf actuel ») :
//
// 1. un livre est un support de plus : sa version dit la taille et les dessins,
// une partie fermee se saute, et l'on retrouve le meme endroit dans une autre
// taille ;
// 2. de bout en bout dans la vraie `SallePage` : l'enseignant ouvre, tourne, va
// a une lecon, change la taille ; l'eleve voit la meme page ;
// 3. la page de la Classe se retient avec sa version : un remplacant rouvre au
// meme endroit, dans la meme taille.
//
// Captures seulement avec CAPTURE_DIR.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data' show Uint8List;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderContainer, Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/service_groupes.dart'
    show TypePublicGroupe;
import 'package:rewayah_academy/core/capacites/port_enseignants_classe.dart'
    show GenreClasse;
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/enseignant/service_enseignant.dart'
    show groupesEnseignantProvider;
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres/chargeur_livres.dart'
    show ChargeurLivres, LectureWeb;
import 'package:rewayah_academy/core/livres/ressource_livre.dart';
import 'package:rewayah_academy/core/livres_classe/catalogue_classe.g.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/livre_lu.dart';
import 'package:rewayah_academy/core/livres_classe/livres_classe_providers.dart'
    show livreLuProvider;
import 'package:rewayah_academy/core/livres_classe/place_livre.dart';
import 'package:rewayah_academy/core/passage/reperes_livres.g.dart'
    show codesDesLecons;
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferencesMemoire;
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart'
    show horsLigneProvider;
import 'package:rewayah_academy/core/salle_attente/port_salle_attente.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/son_du_jeu/lecteur_du_jeu.dart';
import 'package:rewayah_academy/core/tc_observation/port_annonce_observation.dart';
import 'package:rewayah_academy/core/theme/app_delais.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/core/video/livekit_session_provider.dart';
import 'package:rewayah_academy/core/video/pre_vol.dart';
import 'package:rewayah_academy/core/video/service_video.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/features/livres_classe/acces_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/feuille_a_dire.dart';
import 'package:rewayah_academy/features/livres_classe/feuilles_livre_classe.dart';
import 'package:rewayah_academy/features/livres_classe/jeu_en_salle.dart';
import 'package:rewayah_academy/features/livres_classe/jeu_points_page.dart';
import 'package:rewayah_academy/features/livres_classe/livres_en_salle.dart';
import 'package:rewayah_academy/features/livres_classe/memoire_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/mode_du_livre.dart'
    show ChoixDeLAge;
import 'package:rewayah_academy/features/livres_classe/page_livre_classe.dart';
import 'package:rewayah_academy/features/salle/reprise_support.dart';
import 'package:rewayah_academy/features/salle/salle_page.dart';
import 'package:rewayah_academy/features/salle_seance/annonce_geste.dart';
import 'package:rewayah_academy/features/salle_seance/lecteur_support.dart';
import 'package:rewayah_academy/features/salle_seance/telephone_enseignant.dart';
import 'package:rewayah_academy/features/salle_seance/telephone_plein_ecran.dart';

import '../../capture/outil_capture.dart';
import '../../support/captures_livres.dart';
import '../../support/faux_lecteur_du_jeu.dart';
import '../../support/harnais.dart';
import '../../support/livre_partie_fermee.dart';
import '../../support/livres_du_site.dart';
import '../../support/mushaf_15l.dart'
    show chargerPoliceMadina15, surchargesMadina15;
import '../../teaching_core/e/faux/faux_classe.dart';

Future<LivreLu> _lire(String fichier) async => LivreLu.depuisJson(
  jsonDecode(
    utf8.decode(
      File(
        'web/${(fichiersLivresClasse[fichier]!.ressource!.source as SourceWeb).chemin}',
      ).readAsBytesSync(),
    ),
  ) as Map<String, Object?>,
);

/// Le paquet tel qu'il arrive chez l'eleve : encode puis decode.
ContenuPresente _parLeReseau(ContenuPresente contenu) =>
    ContenuPresente.depuisJson(
      jsonDecode(jsonEncode(contenu.versJson())) as Map<String, dynamic>,
    );

AccesSalle _acces(String role) => AccesSalle(
  urlServeur: 'wss://exemple.invalid',
  jeton: 'jeton.signe',
  nomSalle: 'r_0123456789abcdef0123456789abcdef',
  fournisseur: FournisseurVideo.cloud,
  role: role,
  capacites: CapacitesSalle(
    peutPublier: true,
    peutPublierVideo: role == 'teacher',
    peutPublierDonnees: role == 'teacher',
    peutRecevoir: true,
    invisible: false,
  ),
  expireLe: DateTime.now().add(const Duration(minutes: 10)),
);

ParticipantSalle _personne(String id, String role, bool local) =>
    ParticipantSalle(
      identite: id,
      nom: '',
      role: role,
      estLocal: local,
      micro: false,
      camera: role == 'teacher',
      parle: false,
      qualite: QualiteLien.bonne,
    );

PresenceParticipant _ligne(String id, String prenom, String role) =>
    PresenceParticipant(
      seanceId: 's1',
      profilId: id,
      role: role,
      prenom: prenom,
      identifiantImmuable: 'RA-26-$id',
      etat: EtatPresence.presente,
      consolide: false,
      entreLe: DateTime.now(),
    );

GroupeEnseignant _classe({
  TypePublicGroupe type = TypePublicGroupe.enfant,
  GenreClasse genre = GenreClasse.mixte,
}) => GroupeEnseignant(
  id: 'g1',
  libelle: 'Les étoiles',
  type: type,
  seuilMax: 5,
  creneau: const Creneau(jour: 3, heure: 17, fuseau: 'Europe/Paris'),
  nbMembres: 3,
  creeLe: DateTime(2026, 11),
  genre: genre,
);

/// La reprise au serveur, espionnee.
class _Reprise implements PortRepriseSupport {
  _Reprise([this.connues = const <String, PageRetenue>{}]);

  final Map<String, PageRetenue> connues;
  final List<({String support, String version, int page})> ecrites =
      <({String support, String version, int page})>[];

  @override
  Future<Map<String, PageRetenue>> pagesDeLaSeance(String sessionId) async =>
      connues;

  @override
  Future<bool> enregistrer({
    required String sessionId,
    required String support,
    required String version,
    required int page,
    required int pages,
  }) async {
    ecrites.add((support: support, version: version, page: page));
    return true;
  }
}

Future<FauxMoteurSalle> _monter(
  WidgetTester tester, {
  required String role,
  required Size taille,
  GroupeEnseignant? classe,
  _Reprise? reprise,
  StockagePreferencesMemoire? appareil,
  bool Function(LivreClasse livre)? ouvert,
  ThemeMode theme = ThemeMode.light,
  bool enseignantLa = true,
  PortSalleAttente? attente,
  Future<LivreLu> Function(String fichier)? lire,
}) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  fixerVueCapture(tester, taille, 1);
  final FauxMoteurSalle moteur = FauxMoteurSalle();
  final StockagePreferencesMemoire memoire =
      appareil ?? StockagePreferencesMemoire();
  await tester.pumpWidget(
    hoteCapture(
      SallePage(
        key: ValueKey<String>('salle-$role'),
        seanceId: 's1',
        groupeId: 'g1',
      ),
      surcharges: <Override>[
        sourceSessionProvider.overrideWithValue(
          FausseSourceSession(
            SessionState(
              resolue: true,
              role: role == 'teacher' ? AppRole.teacher : AppRole.student,
              profileId: role == 'teacher' ? 't1' : 'e1',
              accountStatus: AccountStatus.active,
              lectureProfil: LectureProfil.presente,
            ),
          ),
        ),
        servicePreVolProvider.overrideWithValue(FauxServicePreVol()),
        serviceVideoProvider.overrideWithValue(
          FauxServiceVideo(acces0: _acces(role)),
        ),
        moteurSalleProvider.overrideWithValue(moteur),
        horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
        lecteurDuJeuProvider.overrideWithValue(FauxLecteurDuJeu.new),
        servicePresenceProvider.overrideWithValue(
          FauxServicePresence(
            lignes: <PresenceParticipant>[
              _ligne('t1', 'Amina', 'teacher'),
              _ligne('e1', 'Yasmine', 'student'),
            ],
          ),
        ),
        portAnnonceObservationEnfantProvider.overrideWithValue(
          FauxAnnonceObservationEnfant(observe: false),
        ),
        portAnnonceObservationProvider.overrideWithValue(
          FauxAnnonceObservation(lignes: const <AnnonceObservation>[]),
        ),
        ...surchargesMadina15(page: 42),
        groupesEnseignantProvider.overrideWith(
          (Ref _) async => <GroupeEnseignant>[classe ?? _classe()],
        ),
        accesLivreClasseProvider.overrideWith(
          (Ref _, LivreClasse livre) async => ouvert?.call(livre) ?? true,
        ),
        memoireLivresClasseProvider.overrideWithValue(
          MemoireLivresClasse(memoire, 't1'),
        ),
        portRepriseSupportProvider.overrideWithValue(reprise ?? _Reprise()),
        if (attente != null)
          portSalleAttenteProvider.overrideWithValue(attente),
        if (lire != null)
          livreLuProvider.overrideWith((Ref _, String f) => lire(f)),
      ],
      themeMode: theme,
    ),
  );
  await tester.pumpAndSettle();
  moteur.publier(<ParticipantSalle>[
    if (enseignantLa) _personne('t1', 'teacher', role == 'teacher'),
    _personne('e1', 'student', role != 'teacher'),
  ]);
  moteur.publierQualite(QualiteLien.bonne);
  await tester.pumpAndSettle();
  return moteur;
}

/// Un serveur qui ne repond pas.
class _AttenteSansReponse implements PortSalleAttente {
  @override
  Future<EtatAttenteSalle> lire(String seanceId) =>
      Completer<EtatAttenteSalle>().future;
}

/// La page 12 d'« Apprendre a lire », telle que l'enseignant la partage.
ContenuPresente _unePageDeLivre() {
  final SupportLivreClasse livre = SupportLivreClasse(
    LivreClasse.apprendre,
    const ReglageLivre(),
  );
  return _parLeReseau(
    ContenuPresente.deSupport(
      support: livre.id,
      version: livre.version,
      page: 12,
      total: livre.pages,
      presentePar: 't1',
      emisLe: DateTime.now(),
    ),
  );
}

Future<void> _toucher(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Finder _couverture(LivreClasse livre) =>
    find.byKey(ValueKey<String>('bibliotheque-deplier-${livre.ressourceId}'));

Finder _reprendre(LivreClasse livre) =>
    find.byKey(ValueKey<String>('bibliotheque-ouvrir-${livre.ressourceId}'));

/// Le temps passe, image par image : un jeu ne s'arrete pas de bouger.
Future<void> _images(WidgetTester tester, int ms) async {
  for (int t = 0; t < ms; t += 50) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// La premiere page de la lecon [code], dans la taille des enfants.
Future<int> _pageDuJeu(String code) async {
  const ReglageLivre r = ReglageLivre();
  final VoletLivre volet = r.plan(LivreClasse.apprendre).volets.first;
  return (await _lire(volet.fichier))
          .chapitres(r.version(LivreClasse.apprendre))
          .firstWhere((ChapitreLivre c) => c.code == code)
          .page +
      volet.etat.premier -
      1;
}

/// La page du livre a l'ecran.
PageLivreClasse _page(WidgetTester tester) =>
    tester.widget<PageLivreClasse>(find.byType(PageLivreClasse));

const Size _ordinateur = Size(1440, 900);
const Size _telephone = Size(390, 844);

void main() {
  setUpAll(() async {
    servirLeTexteDuCoran();
    await chargerPolicesDuDepot();
    await chargerPoliceMadina15();
    await prechargerLesJeux();
    vraiesCouverturesPourCapturer();
  });

  group('un livre est un support de plus', () {
    test('chaque taille et chaque dessin a sa version, lue dans les deux '
        'sens', () {
      final List<SupportDeSalle> tous = tousLesLivresDeSalle();
      expect(tous, hasLength(2 * 3 + 3 * 3 * 4));
      expect(
        tous.map((SupportDeSalle s) => '${s.id} ${s.version}').toSet(),
        hasLength(tous.length),
      );
      for (final SupportLivreClasse s in tous.cast<SupportLivreClasse>()) {
        expect(s.version.length, lessThanOrEqualTo(120));
        expect(
          SupportLivreClasse.reglageDe(s.version, sinon: const ReglageLivre()),
          s.reglage,
        );
      }
      // Une version d'un livre de lecture ne dit rien des dessins.
      expect(
        SupportLivreClasse.reglageDe(
          'adultes-0a1b2c3d',
          sinon: const ReglageLivre(femme: true, lecture: true),
        ),
        const ReglageLivre(age: AgeLivre.adultes, femme: true, lecture: true),
      );
    });

    test('une page d une partie fermee ne se montre jamais', () {
      final SupportLivreClasse livre = SupportLivreClasse(
        LivreClasse.apprendre,
        const ReglageAvecPartieFermee(PartieLivre.voyelles),
      );
      final VoletLivre fermee = livre.plan.volets[1];
      expect(fermee.etat.ressource, isNull);
      final int premiere = livre.plan.volets[2].etat.premier;
      expect(livre.apres(fermee.etat.premier - 1), premiere);
      expect(livre.avant(premiere), fermee.etat.premier - 1);
      expect(livre.borner(fermee.etat.premier + 2), premiere);
      expect(livre.pages, livre.plan.dernier);
      expect(livre.aLaPage(fermee.etat.premier).page, premiere);
    });

    test('le meme endroit dans une autre taille : la meme lecon et la meme '
        'ligne, pour toutes les pages', () async {
      final Map<String, LivreLu> lus = <String, LivreLu>{};
      Future<LivreLu> lire(String f) async => lus[f] ??= await _lire(f);
      for (final LivreClasse livre in <LivreClasse>[
        LivreClasse.apprendre,
        LivreClasse.coran,
      ]) {
        for (final (AgeLivre a, AgeLivre b) in <(AgeLivre, AgeLivre)>[
          (AgeLivre.enfants, AgeLivre.adultes),
          (AgeLivre.adultes, AgeLivre.enfants),
          (AgeLivre.adolescents, AgeLivre.adultes),
        ]) {
          final ReglageLivre de = ReglageLivre(age: a);
          final ReglageLivre vers = ReglageLivre(age: b);
          for (final VoletLivre v in de.plan(livre).ouverts) {
            for (int p = v.etat.premier; p <= v.etat.dernier; p++) {
              final LieuLivre ici = (await lire(v.fichier))
                  .page('', p - v.etat.premier + 1)
                  .lieu;
              final int q = await pageAuMemeEndroit(
                livre,
                de: de,
                vers: vers,
                page: p,
                lire: lire,
              );
              final VoletLivre w = vers.plan(livre).voletDe(q);
              final LieuLivre la = (await lire(w.fichier))
                  .page('', q - w.etat.premier + 1)
                  .lieu;
              expect(w.partie, v.partie);
              expect(la.chapitre, ici.chapitre, reason: '$livre $a $b $p');
              expect(la.debut, lessThanOrEqualTo(ici.debut));
              expect(la.fin, greaterThanOrEqualTo(ici.debut));
            }
          }
        }
      }
      // Un livre dessine a les memes pages dans toutes les tailles.
      expect(
        await pageAuMemeEndroit(
          LivreClasse.priere,
          de: const ReglageLivre(),
          vers: const ReglageLivre(age: AgeLivre.adultes),
          page: 9,
          lire: lire,
        ),
        9,
      );
    });

    test('le reglage : ce qui est montre, puis le choix, puis la derniere '
        'fois, puis la Classe', () {
      const ReglageLivre depart = ReglageLivre();
      const ReglageLivre adultes = ReglageLivre(age: AgeLivre.adultes);
      const ReglageLivre ados = ReglageLivre(age: AgeLivre.adolescents);
      final SupportLivreClasse montre = SupportLivreClasse(
        LivreClasse.apprendre,
        ados,
      );
      ReglageLivre r(
        LivreClasse livre, {
        ReglageLivre? choisi,
        String? derniere,
      }) => reglageDuLivre(
        livre,
        depart: depart,
        montre: montre,
        choisi: choisi,
        derniere: derniere,
      );
      expect(r(LivreClasse.apprendre, choisi: adultes), ados);
      expect(r(LivreClasse.coran, choisi: adultes, derniere: 'x'), adultes);
      expect(r(LivreClasse.coran, derniere: 'adultes-1234').age, adultes.age);
      expect(r(LivreClasse.coran), depart);

      expect(reglageDeLaClasse(), const ReglageLivre());
      expect(
        reglageDeLaClasse(
          type: TypePublicGroupe.adulte,
          genre: GenreClasse.femmes,
        ),
        const ReglageLivre(age: AgeLivre.adultes, femme: true, lecture: true),
      );
      expect(
        reglageDeLaClasse(
          type: TypePublicGroupe.enfant,
          genre: GenreClasse.hommes,
        ),
        const ReglageLivre(),
      );
    });
  });

  group('dans la salle', () {
    testWidgets('l enseignant ouvre « Apprendre a lire », tourne, va a une '
        'lecon et change la taille ; l eleve voit la meme page', (
      WidgetTester tester,
    ) async {
      final _Reprise reprise = _Reprise();
      final StockagePreferencesMemoire appareil = StockagePreferencesMemoire();
      final FauxMoteurSalle moteur = await _monter(
        tester,
        role: 'teacher',
        taille: _ordinateur,
        reprise: reprise,
        appareil: appareil,
      );
      // Les cinq livres sont sur l'etagere, a cote du Coran.
      for (final LivreClasse l in LivreClasse.values) {
        expect(_couverture(l), findsOneWidget, reason: l.name);
      }
      await capturerLivre(tester, 'salle_1440_enseignant_etagere_light');

      await _toucher(tester, _couverture(LivreClasse.apprendre));
      ContenuPresente envoye() => moteur.contenusPresentesDemandes.last;
      expect(envoye().support, LivreClasse.apprendre.ressourceId);
      expect(envoye().version, startsWith('enfants-'));
      expect(envoye().page, 1);
      expect(_page(tester).numero, 1);
      expect(find.byKey(PageLivreClasse.contenuKey), findsOneWidget);
      await capturerLivre(tester, 'salle_1440_enseignant_livre_light');

      await tester.tap(find.bySemanticsLabel(t.salle.seance.pageSuivante).last);
      await tester.pumpAndSettle();
      expect(envoye().page, 2);

      // « Aller a » : la lecon 37, la premiere de la troisieme partie, juste
      // apres l'annonce de son chapitre.
      int lecon37(AgeLivre age) =>
          ReglageLivre(age: age)
              .plan(LivreClasse.apprendre)
              .volets[2]
              .etat
              .premier +
          1;
      final int page37 = lecon37(AgeLivre.enfants);
      await _toucher(tester, find.byKey(TiroirCommandesTelephone.cleAllerA));
      await capturerLivre(tester, 'salle_1440_enseignant_aller_a_light');
      await _toucher(tester, find.byKey(FeuilleAllerALivre.cleEntree(page37)));
      expect(envoye().page, page37);

      // La table se rouvre a cette lecon, marquee, comme celle du Coran.
      await _toucher(tester, find.byKey(TiroirCommandesTelephone.cleAllerA));
      final Finder ici = find.byKey(FeuilleAllerALivre.cleEntree(page37));
      expect(ici.hitTestable(), findsOneWidget);
      await capturerLivre(tester, 'salle_1440_enseignant_aller_a_ici_light');
      expect(
        find.descendant(
          of: ici,
          matching: find.text(t.tc.coran.sommaire.ici(page: '$page37')),
        ),
        findsOneWidget,
      );
      Navigator.of(tester.element(find.byType(FeuilleAllerALivre))).pop();
      await tester.pumpAndSettle();
      // Deux pages plus tot, la fin de la partie d'avant ; puis on revient.
      for (int pas = 1; pas <= 2; pas++) {
        await tester.tap(
          find.bySemanticsLabel(t.salle.seance.pagePrecedente).last,
        );
        await tester.pumpAndSettle();
        expect(envoye().page, page37 - pas);
      }
      expect(
        envoye().page,
        const ReglageLivre().plan(LivreClasse.apprendre).volets[1].etat.dernier,
      );
      for (int pas = 1; pas <= 2; pas++) {
        await tester.tap(
          find.bySemanticsLabel(t.salle.seance.pageSuivante).last,
        );
        await tester.pumpAndSettle();
      }
      expect(envoye().page, page37);

      // « A dire » : les remarques de cette lecon, pour l'enseignant seul ; rien
      // ne part a la classe.
      final int envois = moteur.contenusPresentesDemandes.length;
      await _toucher(tester, find.byKey(cleADireLivre));
      expect(find.byType(FeuilleADire), findsOneWidget);
      expect(find.text(t.livresClasse.aDireStatut), findsOneWidget);
      expect(
        find.textContaining('Leçon 37', findRichText: true),
        findsOneWidget,
      );
      expect(find.textContaining('Leçon 45', findRichText: true), findsNothing);
      await capturerLivre(tester, 'salle_1440_enseignant_a_dire_light');
      await _toucher(tester, find.byKey(FeuilleADire.toutKey));
      expect(
        find.textContaining('Leçon 45', findRichText: true),
        findsOneWidget,
      );
      expect(moteur.contenusPresentesDemandes, hasLength(envois));
      Navigator.of(tester.element(find.byType(FeuilleADire))).pop();
      await tester.pumpAndSettle();

      // « Taille des mots » : la classe suit, au meme endroit.
      await _toucher(tester, find.byKey(cleTailleLivre));
      expect(find.byType(FeuilleReglagesLivre), findsOneWidget);
      await tester.tap(find.text(t.livresClasse.tailles.adolescents));
      await tester.tap(find.text(t.livresClasse.tailles.adultes));
      await tester.pumpAndSettle();
      final ContenuPresente grands = envoye();
      expect(grands.version, startsWith('adultes-'));
      expect(grands.page, lecon37(AgeLivre.adultes));
      Navigator.of(tester.element(find.byType(FeuilleReglagesLivre))).pop();
      await tester.pumpAndSettle();
      expect(_page(tester).reglage.age, AgeLivre.adultes);
      expect(_page(tester).numero, grands.page);
      expect(tester.takeException(), isNull);
      await capturerLivre(tester, 'salle_1440_enseignant_adultes_light');

      // La page est retenue avec la taille qui la portait et la lecon qu'elle
      // montre, et le choix de l'enseignant pour cette Classe est garde sur
      // l'appareil.
      final ({int page, String support, String version}) retenue =
          reprise.ecrites.last;
      expect(retenue.support, LivreClasse.apprendre.ressourceId);
      expect(retenue.page, grands.page);
      expect(retenue.version, startsWith('${grands.version}@'));
      expect(
        SupportLivreClasse.endroitDe(retenue.version)?.partie,
        PartieLivre.lecture,
      );
      expect(
        await MemoireLivresClasse(appareil, 't1').reglageDeClasse('g1'),
        const ReglageLivre(age: AgeLivre.adultes),
      );

      // L'eleve, au telephone : la meme page, dans la meme taille.
      final FauxMoteurSalle eleve = await _monter(
        tester,
        role: 'student',
        taille: _telephone,
      );
      expect(find.byType(PageLivreClasse), findsNothing);
      eleve.publierContenu(_parLeReseau(grands));
      await tester.pumpAndSettle();
      expect(_page(tester).livre, LivreClasse.apprendre);
      expect(_page(tester).numero, grands.page);
      expect(_page(tester).reglage.age, AgeLivre.adultes);
      expect(find.byKey(PageLivreClasse.contenuKey), findsOneWidget);
      expect(find.byKey(SupportIllisibleIci.cle), findsNothing);
      // Ni « A dire », ni « Taille des mots » chez l'eleve.
      expect(find.byKey(cleADireLivre), findsNothing);
      expect(find.byKey(cleTailleLivre), findsNothing);
      // La video de l'enseignant se pose dans la place vide au-dessus de la
      // page : elle ne couvre aucune ligne.
      expect(find.byKey(VignetteAimantee.cle).hitTestable(), findsOneWidget);
      expect(
        tester
            .getRect(find.byKey(VignetteAimantee.cle))
            .overlaps(tester.getRect(find.byKey(PageLivreClasse.contenuKey))),
        isFalse,
      );
      await capturerLivre(tester, 'salle_390_eleve_livre_light');
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'l enseignant sort puis revient, un livre a l ecran : la page ne '
      'bouge pas, l annonce n en cache aucun mot, sa video reprend sa '
      'place',
      (WidgetTester tester) async {
        final FauxMoteurSalle moteur = await _monter(
          tester,
          role: 'student',
          taille: _telephone,
        );
        moteur.publierContenu(_unePageDeLivre());
        await tester.pumpAndSettle();
        final Finder page = find.byKey(PageLivreClasse.contenuKey);
        final Finder video = find.byKey(VignetteAimantee.cle);
        final Rect placePage = tester.getRect(page);
        final Rect placeVideo = tester.getRect(video);

        moteur.publier(<ParticipantSalle>[_personne('e1', 'student', true)]);
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(
          find.text(t.salle.situations.enseignantPartiTitre),
          findsOneWidget,
        );
        expect(_page(tester).numero, 12);
        expect(tester.getRect(page), placePage);
        expect(video, findsNothing);
        // Elle tient dans la place vide au-dessus de la page : au plus, elle
        // touche le bord du cadre, jamais le premier mot.
        expect(
          tester.getRect(find.byKey(CoucheAnnonceGeste.cle)).bottom,
          lessThan(placePage.top + placePage.width * 0.05),
        );
        await capturerLivre(tester, 'salle_390_eleve_enseignant_sorti_light');

        moteur.publier(<ParticipantSalle>[
          _personne('t1', 'teacher', false),
          _personne('e1', 'student', true),
        ]);
        await tester.pump(AppMouvement.annonceGesteMaintien);
        await tester.pumpAndSettle();
        expect(find.byKey(CoucheAnnonceGeste.cle), findsNothing);
        expect(tester.getRect(video), placeVideo);
        expect(tester.getRect(page), placePage);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets('l eleve attend encore la reponse du serveur quand le livre '
        's ouvre : la page prend l ecran, et la fin des 20 s n y change '
        'rien', (WidgetTester tester) async {
      final FauxMoteurSalle moteur = await _monter(
        tester,
        role: 'student',
        taille: _telephone,
        enseignantLa: false,
        attente: _AttenteSansReponse(),
      );
      expect(find.text(t.salle.arrivee.titre), findsOneWidget);
      expect(find.byType(PageLivreClasse), findsNothing);
      await tester.pump(AppDelais.requeteMax ~/ 2);

      moteur
        ..publier(<ParticipantSalle>[
          _personne('t1', 'teacher', false),
          _personne('e1', 'student', true),
        ])
        ..publierContenu(_unePageDeLivre());
      await tester.pumpAndSettle();
      final Rect page = tester.getRect(find.byKey(PageLivreClasse.contenuKey));
      expect(_page(tester).numero, 12);
      expect(find.text(t.salle.arrivee.titre), findsNothing);

      await tester.pump(AppDelais.requeteMax);
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byKey(PageLivreClasse.contenuKey)), page);
      expect(_page(tester).numero, 12);
      expect(find.text(t.salle.arrivee.titre), findsNothing);
      expect(find.byKey(CoucheAnnonceGeste.cle), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('une classe de femmes adultes : les ablutions s ouvrent avec '
        'les dessins d une femme, la lecture et le sens', (
      WidgetTester tester,
    ) async {
      final FauxMoteurSalle moteur = await _monter(
        tester,
        role: 'teacher',
        taille: _ordinateur,
        classe: _classe(
          type: TypePublicGroupe.adulte,
          genre: GenreClasse.femmes,
        ),
      );
      await _toucher(tester, _couverture(LivreClasse.ablutions));
      expect(
        moteur.contenusPresentesDemandes.last.version,
        startsWith('adultes-f-lecture-'),
      );
      expect(_page(tester).reglage.femme, isTrue);
      expect(find.text(t.livresClasse.tailleEtDessins), findsOneWidget);
      await capturerLivre(tester, 'salle_1440_enseignante_ablutions_light');
      expect(tester.takeException(), isNull);
    });

    testWidgets('un livre que la direction retient n est pas sur l etagere', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        role: 'teacher',
        taille: _ordinateur,
        ouvert: (LivreClasse l) => l == LivreClasse.coran,
      );
      expect(_couverture(LivreClasse.coran), findsOneWidget);
      expect(_couverture(LivreClasse.priere), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('bibliotheque-deplier-coran')),
        findsOneWidget,
      );
    });

    group('une taille que l enseignant choisit et qui n arrive pas', () {
      /// Ce que rend le reseau pour un fichier : `null`, il arrive.
      Future<Uint8List>? Function(String chemin) reseau = (_) => null;

      setUp(() {
        final LectureWeb site = ChargeurLivres.lectureWebDesTests!;
        reseau = (_) => null;
        ChargeurLivres.lectureWebDesTests = (String chemin) =>
            reseau(chemin) ?? site(chemin);
        addTearDown(() => ChargeurLivres.lectureWebDesTests = site);
      });

      Future<Uint8List>? coupe(String chemin) => chemin.contains('adultes')
          ? Future<Uint8List>.error(StateError('reseau coupe'))
          : null;

      /// L'enseignant montre la page 20 d'« Apprendre a lire », pour des
      /// enfants, et ouvre « Taille des mots ».
      Future<FauxMoteurSalle> ouvrir(
        WidgetTester tester,
        StockagePreferencesMemoire appareil,
        _Reprise reprise,
      ) async {
        final FauxMoteurSalle moteur = await _monter(
          tester,
          role: 'teacher',
          taille: _ordinateur,
          appareil: appareil,
          reprise: reprise,
        );
        await _toucher(tester, _reprendre(LivreClasse.apprendre));
        expect(moteur.contenusPresentesDemandes.last.page, 20);
        await _toucher(tester, find.byKey(cleTailleLivre));
        return moteur;
      }

      _Reprise reprise() {
        final SupportLivreClasse vu = SupportLivreClasse(
          LivreClasse.apprendre,
          const ReglageLivre(),
        );
        return _Reprise(<String, PageRetenue>{
          vu.id: (page: 20, version: vu.version),
        });
      }

      /// La taille cochee dans la feuille.
      AgeLivre cochee(WidgetTester tester) => tester
          .widget<ChoixDeLAge>(find.byKey(FeuilleReglagesLivre.taillesKey))
          .reglage
          .age;

      testWidgets('la page et la taille restent, chez lui et chez la classe ; '
          'il le lit en haut de l ecran', (WidgetTester tester) async {
        final StockagePreferencesMemoire appareil =
            StockagePreferencesMemoire();
        final _Reprise retenues = reprise();
        final FauxMoteurSalle moteur = await ouvrir(tester, appareil, retenues);
        final int envois = moteur.contenusPresentesDemandes.length;
        final int ecrites = retenues.ecrites.length;

        reseau = coupe;
        await tester.tap(find.text(t.livresClasse.tailles.adultes));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(moteur.contenusPresentesDemandes, hasLength(envois));
        expect(retenues.ecrites, hasLength(ecrites));
        expect(_page(tester).reglage.age, AgeLivre.enfants);
        expect(_page(tester).numero, 20);
        expect(cochee(tester), AgeLivre.enfants);
        expect(find.text(t.salle.gestes.tailleEchecTitre), findsOneWidget);
        expect(
          await MemoireLivresClasse(appareil, 't1').reglageDeClasse('g1'),
          isNull,
        );
        await capturerLivre(tester, 'salle_1440_taille_pas_arrivee_light');

        // Le reseau revient : la meme taille, la meme lecon.
        await tester.pumpAndSettle();
        reseau = (_) => null;
        await tester.tap(find.text(t.livresClasse.tailles.adultes));
        await tester.pumpAndSettle();
        final int attendue = await pageAuMemeEndroit(
          LivreClasse.apprendre,
          de: const ReglageLivre(),
          vers: const ReglageLivre(age: AgeLivre.adultes),
          page: 20,
          lire: _lire,
        );
        expect(attendue, isNot(20));
        expect(cochee(tester), AgeLivre.adultes);
        expect(moteur.contenusPresentesDemandes.last.page, attendue);
        expect(
          moteur.contenusPresentesDemandes.last.version,
          startsWith('adultes-'),
        );
        expect(
          await MemoireLivresClasse(appareil, 't1').reglageDeClasse('g1'),
          const ReglageLivre(age: AgeLivre.adultes),
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets('un autre choix aussitot apres : c est lui qui compte, et '
          'l avis s en va', (WidgetTester tester) async {
        final FauxMoteurSalle moteur = await ouvrir(
          tester,
          StockagePreferencesMemoire(),
          reprise(),
        );
        reseau = coupe;
        await tester.tap(find.text(t.livresClasse.tailles.adultes));
        await tester.tap(find.text(t.livresClasse.tailles.adolescents));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(cochee(tester), AgeLivre.adolescents);
        expect(_page(tester).reglage.age, AgeLivre.adolescents);
        expect(
          moteur.contenusPresentesDemandes.last.version,
          startsWith('adolescents-'),
        );
        expect(find.text(t.salle.gestes.tailleEchecTitre), findsNothing);
        await tester.pumpAndSettle();
      });

      testWidgets('un livre dessine aussi garde sa page, au telephone', (
        WidgetTester tester,
      ) async {
        final FauxMoteurSalle moteur = await _monter(
          tester,
          role: 'teacher',
          taille: _telephone,
        );
        await tester.tap(find.byKey(TelephonePleinEcran.cleCommandesToucher));
        await tester.pumpAndSettle();
        await _toucher(tester, _couverture(LivreClasse.priere));
        final int envois = moteur.contenusPresentesDemandes.length;
        final AgeLivre avant = _page(tester).reglage.age;
        final Finder plus = find.byKey(TelephonePleinEcran.cleCommandesToucher);
        if (plus.hitTestable().evaluate().isEmpty) {
          await tester.tapAt(const Offset(10, 120));
          await tester.pumpAndSettle();
        }
        await tester.tap(plus);
        await tester.pumpAndSettle();
        await _toucher(tester, find.byKey(cleTailleLivre));

        reseau = coupe;
        await tester.tap(find.text(t.livresClasse.tailles.adultes));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(moteur.contenusPresentesDemandes, hasLength(envois));
        expect(_page(tester).reglage.age, avant);
        expect(cochee(tester), avant);
        expect(find.byKey(PageLivreClasse.erreurKey), findsNothing);
        expect(find.text(t.salle.gestes.tailleEchecTitre), findsOneWidget);
        await capturerLivre(tester, 'salle_390_taille_pas_arrivee_light');
        await tester.pumpAndSettle();
      });

      testWidgets('elle arrive tard : la page qu il a tournee entre-temps '
          'reste la bonne', (WidgetTester tester) async {
        final FauxMoteurSalle moteur = await ouvrir(
          tester,
          StockagePreferencesMemoire(),
          reprise(),
        );
        final Completer<void> arrivee = Completer<void>();
        final LectureWeb site = lectureDuSite();
        reseau = (String chemin) => chemin.contains('adultes')
            ? arrivee.future.then((_) => site(chemin))
            : null;
        await tester.tap(find.text(t.livresClasse.tailles.adultes));
        await tester.pump();
        Navigator.of(tester.element(find.byType(FeuilleReglagesLivre))).pop();
        await tester.pumpAndSettle();
        for (int i = 0; i < 4; i++) {
          await tester.tap(
            find.bySemanticsLabel(t.salle.seance.pageSuivante).last,
          );
          await tester.pumpAndSettle();
        }
        expect(moteur.contenusPresentesDemandes.last.page, 24);

        arrivee.complete();
        await tester.pumpAndSettle();
        final int attendue = await pageAuMemeEndroit(
          LivreClasse.apprendre,
          de: const ReglageLivre(),
          vers: const ReglageLivre(age: AgeLivre.adultes),
          page: 24,
          lire: _lire,
        );
        expect(_page(tester).reglage.age, AgeLivre.adultes);
        expect(_page(tester).numero, attendue);
        expect(moteur.contenusPresentesDemandes.last.page, attendue);
        expect(tester.takeException(), isNull);
      });
    });

    testWidgets(
      'deux pages tournees sur un reseau lent, puis une autre taille : '
      'la classe la recoit aussi, a la bonne page',
      (WidgetTester tester) async {
        final SupportLivreClasse vu = SupportLivreClasse(
          LivreClasse.apprendre,
          const ReglageLivre(),
        );
        final FauxMoteurSalle moteur = await _monter(
          tester,
          role: 'teacher',
          taille: _ordinateur,
          reprise: _Reprise(<String, PageRetenue>{
            vu.id: (page: 20, version: vu.version),
          }),
        );
        moteur.voirAvantEnvoi = true;
        await _toucher(tester, _reprendre(LivreClasse.apprendre));
        final Completer<void> lent = moteur.presentationEnAttente =
            Completer<void>();
        for (int i = 0; i < 2; i++) {
          await tester.tap(
            find.bySemanticsLabel(t.salle.seance.pageSuivante).last,
          );
          await tester.pumpAndSettle();
        }
        // La page 21 part encore ; la 22 attend son tour.
        expect(moteur.contenusPresentesDemandes.last.page, 21);
        expect(_page(tester).numero, 22);
        moteur.presentationEnAttente = null;

        await _toucher(tester, find.byKey(cleTailleLivre));
        await tester.tap(find.text(t.livresClasse.tailles.adultes));
        await tester.pumpAndSettle();
        final int attendue = await pageAuMemeEndroit(
          LivreClasse.apprendre,
          de: const ReglageLivre(),
          vers: const ReglageLivre(age: AgeLivre.adultes),
          page: 22,
          lire: _lire,
        );
        lent.complete();
        await tester.pumpAndSettle();
        expect(_page(tester).numero, attendue);
        expect(moteur.contenusPresentesDemandes.last.page, attendue);
        expect(
          moteur.contenusPresentesDemandes.last.version,
          startsWith('adultes-'),
        );
        expect(find.text(t.salle.partage.amener), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('un remplacant rouvre le livre ou la Classe s etait arretee, '
        'dans la meme taille', (WidgetTester tester) async {
      final SupportLivreClasse vu = SupportLivreClasse(
        LivreClasse.apprendre,
        const ReglageLivre(age: AgeLivre.adultes),
      );
      final FauxMoteurSalle moteur = await _monter(
        tester,
        role: 'teacher',
        taille: _ordinateur,
        reprise: _Reprise(<String, PageRetenue>{
          vu.id: (page: 20, version: vu.version),
        }),
      );
      expect(find.text(t.salle.etagere.reprise(page: 20)), findsWidgets);
      await _toucher(tester, _reprendre(LivreClasse.apprendre));
      expect(moteur.contenusPresentesDemandes.last.version, vu.version);
      expect(moteur.contenusPresentesDemandes.last.page, 20);
    });

    testWidgets('l enseignant qui avait choisi une autre taille retrouve la '
        'meme lecon, pas le meme numero de page', (WidgetTester tester) async {
      final StockagePreferencesMemoire appareil = StockagePreferencesMemoire();
      await MemoireLivresClasse(
        appareil,
        't1',
      ).garderReglageDeClasse('g1', const ReglageLivre());
      final SupportLivreClasse vu = SupportLivreClasse(
        LivreClasse.apprendre,
        const ReglageLivre(age: AgeLivre.adultes),
      );
      final int attendue = await pageAuMemeEndroit(
        LivreClasse.apprendre,
        de: vu.reglage,
        vers: const ReglageLivre(),
        page: 20,
        lire: _lire,
      );
      expect(attendue, isNot(20));
      final FauxMoteurSalle moteur = await _monter(
        tester,
        role: 'teacher',
        taille: _ordinateur,
        appareil: appareil,
        reprise: _Reprise(<String, PageRetenue>{
          vu.id: (page: 20, version: vu.version),
        }),
      );
      expect(find.text(t.salle.etagere.reprise(page: attendue)), findsWidgets);
      await _toucher(tester, _reprendre(LivreClasse.apprendre));
      expect(
        moteur.contenusPresentesDemandes.last.version,
        startsWith('enfants-'),
      );
      expect(moteur.contenusPresentesDemandes.last.page, attendue);
    });

    testWidgets('un livre corrige depuis la derniere seance se rouvre au meme '
        'verset', (WidgetTester tester) async {
      final SupportLivreClasse livre = SupportLivreClasse(
        LivreClasse.coran,
        const ReglageLivre(),
      );
      // La page 137 d'un livre qui en avait d'autres montrait Al-Ikhlas.
      const String avant = 'enfants-0000@coran.112.1.4';
      final int attendue = await pageDuLieu(LivreClasse.coran, livre.reglage, (
        partie: PartieLivre.coran,
        lieu: const LieuLivre(112, 1, 4),
      ), _lire);
      expect(attendue, isNot(137));
      final _Reprise reprise = _Reprise(<String, PageRetenue>{
        livre.id: (page: 137, version: avant),
      });
      final FauxMoteurSalle moteur = await _monter(
        tester,
        role: 'teacher',
        taille: _ordinateur,
        reprise: reprise,
      );
      expect(find.text(t.salle.etagere.reprise(page: attendue)), findsWidgets);
      await _toucher(tester, _reprendre(LivreClasse.coran));
      expect(moteur.contenusPresentesDemandes.last.version, livre.version);
      expect(moteur.contenusPresentesDemandes.last.page, attendue);
      expect(reprise.ecrites.last.version, '${livre.version}@coran.112.1.4');
    });

    test('ce qui est retenu d une page : l endroit d un livre a lire, la page '
        'seule d un livre dessine ou pas encore lu', () async {
      final SupportLivreClasse coran = SupportLivreClasse(
        LivreClasse.coran,
        const ReglageLivre(),
      );
      final String garde = await coran.versionRetenue(2, _lire);
      expect(garde, '${coran.version}@coran.1.1.4');
      // La page qui ouvre le livre n'est dans aucune sourate : elle se retrouve
      // quand meme, a la premiere page.
      final String ouverture = await coran.versionRetenue(1, _lire);
      expect(ouverture, '${coran.version}@coran.0.0.0');
      expect(
        await pageDuLieu(
          LivreClasse.coran,
          coran.reglage,
          SupportLivreClasse.endroitDe(ouverture)!,
          _lire,
        ),
        1,
      );
      expect(coran.memesPages(garde), isTrue);
      expect(coran.memesPages(coran.version), isTrue);
      expect(coran.memesPages('enfants-0000@coran.1.1.4'), isFalse);
      expect(
        SupportLivreClasse.reglageDe(garde, sinon: const ReglageLivre()),
        const ReglageLivre(),
      );
      expect(SupportLivreClasse.endroitDe(coran.version), isNull);
      expect(SupportLivreClasse.endroitDe('enfants-0000@coran.1.x'), isNull);
      expect(
        await coran.versionRetenue(
          1,
          (String _) => Future<LivreLu>.error(StateError('sans reseau')),
        ),
        coran.version,
      );
      final SupportLivreClasse priere = SupportLivreClasse(
        LivreClasse.priere,
        const ReglageLivre(femme: true, lecture: true),
      );
      expect(await priere.versionRetenue(9, _lire), priere.version);
      expect(priere.memesPages(priere.version), isTrue);
    });

    // Les livres dessines dont le plan a change : la Classe rouvre la page ou
    // elle s'etait arretee, a son nouveau numero.
    for (final MapEntry<
          PartieLivre,
          List<({Set<String> empreintes, List<int> pages})>
        >
        e
        in pagesDAvant.entries) {
      for (final (int n, ({Set<String> empreintes, List<int> pages}) avant)
          in e.value.indexed) {
        testWidgets(
          '${e.key.name}, edition ${n + 1} : la Classe rouvre la meme page, a son nouveau '
          'numero',
          (WidgetTester tester) async {
            final LivreClasse livre = LivreClasse.values.singleWhere(
              (LivreClasse l) => l.parties.contains(e.key),
            );
            final int page = avant.pages.length ~/ 2;
            final int attendue = avant.pages[page - 1];
            final String version =
                'enfants-h-${avant.empreintes.first.substring(0, 4)}';
            final _Reprise reprise = _Reprise(<String, PageRetenue>{
              livre.ressourceId: (page: page, version: version),
            });
            final FauxMoteurSalle moteur = await _monter(
              tester,
              role: 'teacher',
              taille: _ordinateur,
              reprise: reprise,
            );
            expect(
              find.text(t.salle.etagere.reprise(page: attendue)),
              findsWidgets,
            );
            await _toucher(tester, _reprendre(livre));
            expect(moteur.contenusPresentesDemandes.last.page, attendue);
            expect(reprise.ecrites.last.page, attendue);
          },
        );
      }
    }

    test('une page retenue dans l ancien plan se rouvre a la lecon qui '
        'enseigne la meme chose ; une page d aujourd hui ne bouge pas', () async {
      const ReglageLivre enfants = ReglageLivre();
      final SupportLivreClasse livre = SupportLivreClasse(
        LivreClasse.apprendre,
        enfants,
      );
      // Trois parties ouvertes alors, chacune par le debut de son empreinte.
      for (final String avant in <String>['2dbb488901c5', '2dbbf3f3c763']) {
        final EndroitLivre la = SupportLivreClasse.endroitDe(
          'enfants-$avant@lecture.4.3.6',
        )!;
        expect(la.partie, PartieLivre.voyelles);
        final int page = await pageDuLieu(
          LivreClasse.apprendre,
          enfants,
          la,
          _lire,
        );
        final VoletLivre volet = livre.plan.voletDe(page);
        final LivreLu lu = await _lire(volet.fichier);
        final LieuLivre ici = lu.page('', page - volet.etat.premier + 1).lieu;
        expect(lu.chapitres('')[ici.chapitre - 1].code, 'L15');
        expect(ici.debut, 1);
      }
      // « Les sourates courtes », de l'un ou l'autre plan, rouvrent la derniere
      // page du livre, qui dit ou elles se lisent ; un livre d'aujourd'hui ne
      // bouge pas.
      final int fin = codesDesLecons[PartieLivre.lecture]!.length;
      expect(codesDesLecons[PartieLivre.lecture]!.last, 'F8');
      for (final (String garde, PartieLivre partie, List<int> ou)
          in <(String, PartieLivre, List<int>)>[
            (
              'enfants-2dbb488901c5@sourates.6.5.8',
              PartieLivre.lecture,
              <int>[fin, 1, 1],
            ),
            (
              'enfants-e0be@sourates.6.5.8',
              PartieLivre.lecture,
              <int>[fin, 1, 1],
            ),
            (
              'enfants-e0be@voyelles.4.3.6',
              PartieLivre.voyelles,
              <int>[4, 3, 6],
            ),
            (
              '${livre.version}@lecture.4.3.6',
              PartieLivre.lecture,
              <int>[4, 3, 6],
            ),
          ]) {
        final EndroitLivre la = SupportLivreClasse.endroitDe(garde)!;
        expect(la.partie, partie, reason: garde);
        expect(
          <int>[la.lieu.chapitre, la.lieu.debut, la.lieu.fin],
          ou,
          reason: garde,
        );
      }
      // Aucun fichier d'aujourd'hui ne commence comme un fichier d'avant.
      final Set<String> avant = <String>{
        for (final PlanDAvant p in plansDAvant)
          for (final String e in p.empreintes) e.substring(0, 4),
      };
      for (final FichierLivre f in fichiersLivresClasse.values) {
        expect(avant, isNot(contains(f.ressource?.empreinte.substring(0, 4))));
      }
    });

    // Pilote, 25/12/2026 : l'ancienne page 41 (les lettres) ouvrait la lecon 15.
    // Sans son endroit, un numero ne vaut que dans les pages d'ou il vient.
    group(
      'retenue sans son endroit, dans des pages que l application n a plus',
      () {
        const String avant = 'enfants-2dbb488901c5';

        Future<int?> ouvre(LivreClasse livre, String version, ReglageLivre r) {
          final ProviderContainer c = ProviderContainer(
            overrides: <Override>[
              livreLuProvider.overrideWith((Ref _, String f) => _lire(f)),
            ],
          );
          addTearDown(c.dispose);
          final RetenueLivre cle = (
            livre: livre,
            version: version,
            page: 41,
            reglage: r,
          );
          c.listen(pageRetenueLivreProvider(cle), (_, _) {});
          return c.read(pageRetenueLivreProvider(cle).future);
        }

        test('l endroit n est pas connu, dans chaque taille ; un numero qui '
            'vaut encore, et un livre dessine, ne bougent pas', () async {
          for (final AgeLivre age in AgeLivre.values) {
            final ReglageLivre r = ReglageLivre(age: age);
            expect(await ouvre(LivreClasse.apprendre, avant, r), isNull);
            expect(
              await ouvre(LivreClasse.apprendre, '$avant@lettres.4.x', r),
              isNull,
            );
            final SupportLivreClasse ici = SupportLivreClasse(
              LivreClasse.apprendre,
              r,
            );
            expect(await ouvre(LivreClasse.apprendre, ici.version, r), 41);
            expect(
              await ouvre(LivreClasse.apprendre, '$avant@lettres.4.1.3', r),
              isNot(anyOf(null, 1, 41)),
            );
          }
          expect(
            await ouvre(
              LivreClasse.priere,
              'enfants-h-0000',
              const ReglageLivre(femme: true),
            ),
            const ReglageLivre().plan(LivreClasse.priere).borner(41),
          );
        });

        for (final (String quand, Future<LivreLu> Function(String) lire)
            in <(String, Future<LivreLu> Function(String))>[
              (
                'n arrive pas encore',
                (String _) => Completer<LivreLu>().future,
              ),
              (
                'n arrive pas du tout',
                (String _) => Future<LivreLu>.error(StateError('sans reseau')),
              ),
            ]) {
          testWidgets('avec son endroit, mais son fichier $quand : le livre '
              's ouvre au debut et le dit, jamais a l ancien numero', (
            WidgetTester tester,
          ) async {
            await _monter(
              tester,
              role: 'teacher',
              taille: _ordinateur,
              lire: lire,
              reprise: _Reprise(<String, PageRetenue>{
                LivreClasse.apprendre.ressourceId: (
                  page: 41,
                  version: '$avant@lettres.4.1.3',
                ),
              }),
            );
            expect(find.text(t.salle.etagere.reprise(page: 41)), findsNothing);
            expect(find.text(t.salle.etagere.reprise(page: 1)), findsNothing);
            expect(find.text(t.salle.etagere.auDebut), findsWidgets);
          });
        }

        testWidgets('le livre s ouvre au debut, et le dit', (
          WidgetTester tester,
        ) async {
          final FauxMoteurSalle moteur = await _monter(
            tester,
            role: 'teacher',
            taille: _ordinateur,
            reprise: _Reprise(<String, PageRetenue>{
              LivreClasse.apprendre.ressourceId: (page: 41, version: avant),
            }),
          );
          expect(find.text(t.salle.etagere.reprise(page: 41)), findsNothing);
          expect(find.text(t.salle.etagere.reprise(page: 1)), findsNothing);
          expect(find.text(t.salle.etagere.auDebut), findsWidgets);
          await capturerLivre(
            tester,
            '22-salle-le-livre-s-ouvre-au-debut-1280',
          );
          await _toucher(tester, _reprendre(LivreClasse.apprendre));
          expect(moteur.contenusPresentesDemandes.last.page, 1);
          expect(find.text(t.salle.etagere.auDebut), findsNothing);
        });

        testWidgets('un livre dessine garde sa page, et la dit', (
          WidgetTester tester,
        ) async {
          await _monter(
            tester,
            role: 'teacher',
            taille: _ordinateur,
            reprise: _Reprise(<String, PageRetenue>{
              LivreClasse.priere.ressourceId: (page: 7, version: 'enfants-h-0'),
            }),
          );
          expect(find.text(t.salle.etagere.reprise(page: 7)), findsWidgets);
          expect(find.text(t.salle.etagere.auDebut), findsNothing);
        });
      },
    );

    testWidgets('au telephone, le tiroir porte les livres et « Taille des '
        'mots »', (WidgetTester tester) async {
      final FauxMoteurSalle moteur = await _monter(
        tester,
        role: 'teacher',
        taille: _telephone,
      );
      Future<void> tiroir() async {
        final Finder plus = find.byKey(TelephonePleinEcran.cleCommandesToucher);
        // Les commandes se masquent au delai : un toucher les ramene.
        if (plus.hitTestable().evaluate().isEmpty) {
          await tester.tapAt(const Offset(10, 120));
          await tester.pumpAndSettle();
        }
        await tester.tap(plus);
        await tester.pumpAndSettle();
        expect(find.byKey(TiroirCommandesTelephone.cle), findsOneWidget);
      }

      await tiroir();
      await capturerLivre(tester, 'salle_390_enseignant_tiroir_light');
      await _toucher(tester, _couverture(LivreClasse.priere));
      expect(
        moteur.contenusPresentesDemandes.last.support,
        LivreClasse.priere.ressourceId,
      );
      await capturerLivre(tester, 'salle_390_enseignant_priere_light');
      // La capsule passe par-dessus la page : un toucher sur la page la range,
      // avec toute la barre, et la page ne bouge pas.
      final Finder capsule = find.byKey(CapsuleVideoTelephone.cle);
      final Rect page = tester.getRect(find.byKey(PageLivreClasse.contenuKey));
      expect(capsule.hitTestable(), findsOneWidget);
      await tester.tapAt(page.center);
      await tester.pumpAndSettle();
      expect(capsule.hitTestable(), findsNothing);
      expect(tester.getRect(find.byKey(PageLivreClasse.contenuKey)), page);
      await capturerLivre(tester, 'salle_390_enseignant_priere_seule_light');
      await tiroir();
      await _toucher(tester, find.byKey(cleTailleLivre));
      expect(find.byType(FeuilleReglagesLivre), findsOneWidget);
      await tester.tap(find.byKey(FeuilleReglagesLivre.lectureKey));
      await tester.pumpAndSettle();
      expect(
        moteur.contenusPresentesDemandes.last.version,
        contains('-lecture-'),
      );
      expect(tester.takeException(), isNull);
    });

    // Directeur, 02/01/2027 : « L'enseignant aussi doit avoir acces aux jeux
    // pour montrer aux eleves comment faire ».
    for (final (String nom, Size taille) in const <(String, Size)>[
      ('1440', _ordinateur),
      ('820', Size(820, 1180)),
      ('390', _telephone),
    ]) {
      testWidgets(
        '« Montrer le jeu », $nom : l enseignant joue a la place de la '
        'page, la classe le voit ; une autre page le ferme',
        (WidgetTester tester) async {
          // Sans la colonne de l'ordinateur, les gestes sont dans le tiroir.
          final bool telephone = taille != _ordinateur;
          final FauxMoteurSalle moteur = await _monter(
            tester,
            role: 'teacher',
            taille: taille,
          );
          Future<void> tiroir() async {
            if (!telephone) return;
            final Finder plus = find.byKey(
              TelephonePleinEcran.cleCommandesToucher,
            );
            if (plus.hitTestable().evaluate().isEmpty) {
              await tester.tapAt(const Offset(10, 120));
              await tester.pumpAndSettle();
            }
            await tester.tap(plus);
            await tester.pumpAndSettle();
          }

          await tiroir();
          await _toucher(tester, _couverture(LivreClasse.apprendre));
          // La page qui ouvre le livre : une lecon jouee, qui ne se suit pas.
          await tiroir();
          expect(find.byKey(cleJouerLivre), findsNothing);
          final int page = await _pageDuJeu('L3');
          await _toucher(
            tester,
            find.byKey(
              telephone
                  ? const ValueKey<String>('bibliotheque-aller-a')
                  : TiroirCommandesTelephone.cleAllerA,
            ),
          );
          await _toucher(
            tester,
            find.byKey(FeuilleAllerALivre.cleEntree(page)),
          );
          ContenuPresente envoye() => moteur.contenusPresentesDemandes.last;
          expect(envoye().page, page);
          if (find.byKey(cleJouerLivre).evaluate().isEmpty) await tiroir();
          await capturerLivre(
            tester,
            'salle_${nom}_enseignant_jeu_geste_light',
          );
          moteur.donneesPubliees.clear();
          final Finder jouer = find.byKey(cleJouerLivre);
          await tester.ensureVisible(jouer);
          await tester.pumpAndSettle();
          await tester.tap(jouer);
          // La police du Coran se lit sur le disque.
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 200)),
          );
          await _images(tester, 1500);
          expect(find.byKey(cleJeuEnSalle), findsOneWidget);
          expect(find.byType(PageLivreClasse), findsNothing);
          // Le tiroir s'est range : on voit le jeu, et son bouton se touche.
          final Finder vu = find.byKey(JeuPointsPage.vuKey);
          expect(vu.hitTestable(), findsOneWidget);
          await capturerLivre(tester, 'salle_${nom}_enseignant_jeu_light');
          await tester.tap(vu);
          await _images(tester, 6000);
          await capturerLivre(
            tester,
            'salle_${nom}_enseignant_jeu_suite_light',
          );
          expect(tester.takeException(), isNull);
          final List<PaquetDonnees> paquets = <PaquetDonnees>[
            ...moteur.donneesPubliees,
          ];
          expect(paquets.length, greaterThanOrEqualTo(2));
          final ContenuPresente montree = envoye();

          // Une autre page : le jeu se ferme, et la classe l'apprend.
          moteur.donneesPubliees.clear();
          if (!telephone) {
            await tester.tap(
              find.bySemanticsLabel(t.salle.seance.pageSuivante).last,
            );
            await _images(tester, 1500);
            expect(find.byKey(cleJeuEnSalle), findsNothing);
            expect(_page(tester).numero, page + 1);
            expect(moteur.donneesPubliees, isNotEmpty);
          } else {
            // Glisser un point ne tourne pas la page du livre.
            await tester.dragFrom(
              const Offset(300, 420),
              const Offset(-250, 0),
            );
            await _images(tester, 800);
            expect(envoye().page, page);
            expect(find.byKey(cleJeuEnSalle), findsOneWidget);
          }

          // L'eleve : la page, puis le jeu a sa place.
          final FauxMoteurSalle eleve = await _monter(
            tester,
            role: 'student',
            taille: taille,
          );
          eleve.publierContenu(_parLeReseau(montree));
          await tester.pumpAndSettle();
          final Rect place = tester.getRect(
            find.byKey(PageLivreClasse.contenuKey),
          );
          for (final PaquetDonnees p in paquets) {
            eleve.recevoirDonnees(
              PaquetDonnees(
                sujet: p.sujet,
                charge: p.charge,
                fiable: p.fiable,
                emetteurIdentite: 't1',
              ),
            );
          }
          // La police du Coran se lit sur le disque.
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 200)),
          );
          await _images(tester, 3500);
          expect(find.byKey(cleJeuEnSalle), findsOneWidget);
          expect(find.byKey(JeuPointsPage.vuKey), findsNothing);
          expect(find.byKey(JeuPointsPage.retourKey), findsNothing);
          final Finder video = find.byKey(VignetteAimantee.cle);
          // Elle s'efface avec les commandes ; visible, elle est hors du jeu.
          if (video.hitTestable().evaluate().isNotEmpty) {
            expect(tester.getRect(video).overlaps(place.deflate(4)), isFalse);
          }
          await capturerLivre(tester, 'salle_${nom}_eleve_jeu_light');
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
        },
      );
    }
  });
}
