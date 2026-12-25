// Ou l'on en est dans un livre : des milliers de suites de gestes tirees au
// hasard (tourner, « Aller a », choisir une taille, des fichiers lents, coupes,
// redemandes), et a chaque pas une verite tenue a cote. Relu trois fois en deux
// jours (24 et 25/12/2026), le lecteur perdait encore la place par un chemin
// que personne n'avait ecrit : ici, c'est le hasard qui les ecrit.

import 'dart:convert' show jsonDecode, utf8;
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart'
    show SourceWeb;
import 'package:rewayah_academy/core/livres_classe/catalogue_classe.g.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/livre_lu.dart';
import 'package:rewayah_academy/core/livres_classe/place_livre.dart';
import 'package:rewayah_academy/features/livres_classe/endroit_du_lecteur.dart';

import '../../support/livres_du_site.dart';

const List<ReglageLivre> _tailles = <ReglageLivre>[
  ReglageLivre(),
  ReglageLivre(age: AgeLivre.adolescents),
  ReglageLivre(age: AgeLivre.adultes),
];

final Map<String, LivreLu> _lus = <String, LivreLu>{};

/// Un fichier du site, lu.
LivreLu _site(String nom) => _lus[nom] ??= LivreLu.depuisJson(
  jsonDecode(
    utf8.decode(
      fichiersDuSite[(fichiersLivresClasse[nom]!.ressource!.source as SourceWeb)
          .chemin]!,
    ),
  ) as Map<String, Object?>,
);

/// Le reseau : chaque fichier est en route, lu, ou n'est pas arrive.
class _Reseau {
  final Map<String, AsyncValue<LivreLu>> etats =
      <String, AsyncValue<LivreLu>>{};

  AsyncValue<LivreLu> lire(String nom) =>
      etats[nom] ??= const AsyncLoading<LivreLu>();

  /// Seulement un fichier qui n'est pas arrive : ni un deja lu, ni un en route.
  void demander(String nom) {
    expect(etats[nom], isA<AsyncError<LivreLu>>(), reason: nom);
    etats[nom] = const AsyncLoading<LivreLu>();
  }

  void arriver(String nom) => etats[nom] = AsyncData<LivreLu>(_site(nom));

  void manquer(String nom) =>
      etats[nom] = const AsyncError<LivreLu>('coupe', StackTrace.empty);

  List<String> get enRoute => <String>[
    for (final MapEntry<String, AsyncValue<LivreLu>> e in etats.entries)
      if (e.value.value == null && e.value.isLoading) e.key,
  ];
}

VoletLivre _volet(LivreClasse livre, ReglageLivre r, PartieLivre partie) =>
    r.plan(livre).volets.firstWhere((VoletLivre v) => v.partie == partie);

/// La verite, tenue a cote : la derniere page ou la personne est allee, et la
/// taille ou elle l'a vue. Elle lit tous les fichiers, arrives ou non.
class _Verite {
  _Verite(this.livre, this.numero, this.dans);

  final LivreClasse livre;
  final int numero;
  final ReglageLivre dans;

  PartieLivre get partie => dans.plan(livre).voletDe(numero).partie;

  LieuLivre get ligne {
    final VoletLivre v = _volet(livre, dans, partie);
    return _site(v.fichier)
        .page(dans.version(livre), numero - v.etat.premier + 1)
        .lieu;
  }

  /// Le numero de la page qui montre la meme ligne, dans [r].
  int dansTaille(ReglageLivre r) {
    if (livre.dessine || r.age == dans.age) return numero;
    final VoletLivre v = _volet(livre, r, partie);
    if (numero == _volet(livre, dans, partie).etat.premier) {
      return v.etat.premier;
    }
    return v.etat.premier +
        _site(v.fichier).pageDe(ligne, r.version(livre)) -
        1;
  }
}

void main() {
  setUpAll(servirLeTexteDuCoran);

  test(
    'une place dont la partie n est pas ouverte : le livre s ouvre au debut, '
    'et ne l efface pas',
    () {
      final ReglageLivre enfants = _tailles.first;
      final _Reseau reseau = _Reseau()..arriver('coran-enfants');
      final EndroitDuLecteur ici = EndroitDuLecteur(
        livre: LivreClasse.coran,
        reglage: enfants,
        fichier: reseau.lire,
        redemander: reseau.demander,
        place: const PlaceLivre(
          partie: PartieLivre.lettres,
          pages: 'lettres-enfants',
          page: 12,
          lieu: LieuLivre(3, 1, 4),
        ),
      )..choisir(enfants);
      expect(ici.page, 1);
      expect(ici.place, isNull);
      // La personne choisit cette page : elle est a elle, meme la premiere.
      expect(ici.aller(1, dans: enfants), isTrue);
      expect(ici.place!.page, 1);
      ici.aller(2, dans: enfants);
      expect(ici.place!.page, 2);
    },
  );

  test('une place d une ancienne edition : sa page d aujourd hui, et la ligne '
      'qu on y lit aujourd hui', () {
    const LivreClasse livre = LivreClasse.priere;
    final ReglageLivre enfants = _tailles.first;
    final VoletLivre volet = _volet(livre, enfants, PartieLivre.priere);
    // D'avant le 24/12/2026 : la place ne disait pas encore l'edition lue.
    final PlaceLivre place = PlaceLivre(
      partie: volet.partie,
      pages: volet.fichier,
      page: 9,
      lieu: const LieuLivre(40, 2, 3),
    );
    final _Reseau reseau = _Reseau()..arriver(volet.fichier);
    final EndroitDuLecteur ici = EndroitDuLecteur(
      livre: livre,
      reglage: enfants,
      fichier: reseau.lire,
      redemander: reseau.demander,
      place: place,
    )..choisir(enfants);
    final int page = place.pageDans(livre, volet)!;
    expect(ici.page, page);
    expect(ici.place!.lieu, _Verite(livre, page, enfants).ligne);
  });

  test('le reseau revient : la page d ou l on vient se redemande aussi, et la '
      'ligne est exacte', () {
    const LivreClasse livre = LivreClasse.coran;
    final ReglageLivre enfants = _tailles.first, adultes = _tailles.last;
    final _Reseau reseau = _Reseau()
      ..manquer('coran-enfants')
      ..manquer('coran-adultes');
    final EndroitDuLecteur ici = EndroitDuLecteur(
      livre: livre,
      reglage: enfants,
      fichier: reseau.lire,
      redemander: reseau.demander,
    );
    expect(ici.aller(61, dans: enfants), isTrue);
    ici.choisir(adultes);
    expect(
      reseau.enRoute,
      unorderedEquals(<String>['coran-enfants', 'coran-adultes']),
    );
    reseau.arriver('coran-adultes');
    ici.avancer();
    expect(ici.page, isNull, reason: 'sa ligne n est pas encore lue');
    reseau.arriver('coran-enfants');
    ici.avancer();
    expect(ici.page, _Verite(livre, 61, enfants).dansTaille(adultes));
    expect(ici.place, isNotNull);
  });

  test('la ligne ne se saura jamais : une page proche, qui ne se garde que '
      'quand la personne la choisit', () {
    final ReglageLivre enfants = _tailles.first, adultes = _tailles.last;
    final _Reseau reseau = _Reseau()..arriver('coran-adultes');
    final EndroitDuLecteur ici = EndroitDuLecteur(
      livre: LivreClasse.coran,
      reglage: enfants,
      fichier: reseau.lire,
      redemander: reseau.demander,
    );
    ici
      ..aller(61, dans: enfants)
      ..choisir(adultes);
    reseau.manquer('coran-enfants');
    ici.avancer();
    final int page = ici.page!;
    expect(page, greaterThan(1));
    expect(ici.place, isNull);
    // « Aller a », la lecon de cette page meme.
    expect(ici.aller(page, dans: adultes), isTrue);
    expect(ici.page, page);
    expect(ici.place!.page, page);
  });

  test('une place dont la ligne vient d une autre taille : la premiere page '
      'd une partie n en cache pas la ligne', () {
    // Al-Fatiha, versets 5 a 7 : la page 2 des enfants, dans la page 1 des
    // adultes, gardee en la regardant ainsi.
    final ReglageLivre enfants = _tailles.first, adultes = _tailles.last;
    final _Reseau reseau = _Reseau()
      ..arriver('coran-enfants')
      ..arriver('coran-adultes');
    final EndroitDuLecteur avant = EndroitDuLecteur(
      livre: LivreClasse.coran,
      reglage: enfants,
      fichier: reseau.lire,
      redemander: reseau.demander,
    )..aller(2, dans: enfants);
    avant.choisir(adultes);
    final PlaceLivre gardee = PlaceLivre.depuis(avant.place!.garde)!;
    expect(gardee.page, 1);
    expect((gardee.lieu.debut, gardee.lieu.fin), (5, 7));
    final EndroitDuLecteur ici = EndroitDuLecteur(
      livre: LivreClasse.coran,
      reglage: adultes,
      fichier: reseau.lire,
      redemander: reseau.demander,
      place: gardee,
    )..choisir(adultes);
    expect(ici.page, 1);
    ici.choisir(enfants);
    expect(ici.page, 2);
    expect(ici.place!.page, 2);
  });

  test('chaque page de chaque taille se retrouve, apres une autre taille et le '
      'livre rouvert', () {
    for (final LivreClasse livre in <LivreClasse>[
      LivreClasse.coran,
      LivreClasse.apprendre,
    ]) {
      final _Reseau reseau = _Reseau();
      for (final ReglageLivre r in _tailles) {
        for (final VoletLivre v in r.plan(livre).ouverts) {
          reseau.arriver(v.fichier);
        }
      }
      EndroitDuLecteur ouvrir(ReglageLivre r, [PlaceLivre? place]) =>
          EndroitDuLecteur(
            livre: livre,
            reglage: r,
            fichier: reseau.lire,
            redemander: reseau.demander,
            place: place,
          )..choisir(r);
      for (final ReglageLivre sienne in _tailles) {
        final PlanLivre plan = sienne.plan(livre);
        for (int rang = 0; rang < plan.pages; rang++) {
          final int page = plan.numero(rang);
          for (final ReglageLivre autre in _tailles) {
            final EndroitDuLecteur avant = ouvrir(sienne)
              ..aller(page, dans: sienne)
              ..choisir(autre);
            final EndroitDuLecteur ici = ouvrir(
              autre,
              PlaceLivre.depuis(avant.place!.garde),
            )..choisir(sienne);
            expect(
              ici.page,
              page,
              reason: '${livre.name} ${sienne.garde}, par ${autre.garde}',
            );
          }
        }
      }
    }
  });

  test('un numero qu on savait revient avec sa taille, meme sans reseau', () {
    final ReglageLivre enfants = _tailles.first, adultes = _tailles.last;
    final _Reseau reseau = _Reseau()..arriver('coran-adultes');
    final EndroitDuLecteur ici = EndroitDuLecteur(
      livre: LivreClasse.coran,
      reglage: enfants,
      fichier: reseau.lire,
      redemander: reseau.demander,
    )..aller(63, dans: enfants);
    reseau.manquer('coran-enfants');
    ici
      ..avancer()
      ..choisir(adultes);
    reseau.manquer('coran-enfants');
    ici.avancer();
    expect(ici.page, isNotNull);
    expect(ici.place, isNull, reason: 'une page proche ne se garde pas');
    ici.choisir(enfants);
    reseau.manquer('coran-enfants');
    ici.avancer();
    expect(ici.reglage, enfants);
    expect(ici.page, 63);
    // Son fichier arrive enfin : la meme page, qui se garde.
    ici.choisir(enfants);
    reseau.arriver('coran-enfants');
    ici.avancer();
    expect(ici.place!.page, 63);
  });

  for (final LivreClasse livre in <LivreClasse>[
    LivreClasse.coran,
    LivreClasse.apprendre,
    LivreClasse.priere,
  ]) {
    test('${livre.name} : trois mille suites de gestes, la meme ligne a chaque '
        'pas', () {
      int montrees = 0, approchees = 0, gardees = 0, attentes = 0, changees = 0;
      int rouverts = 0;
      for (int graine = 0; graine < 3000; graine++) {
        final math.Random hasard = math.Random(graine);
        final _Reseau reseau = _Reseau();
        final List<String> suite = <String>[];
        ReglageLivre reglageAuHasard() {
          final ReglageLivre r = _tailles[hasard.nextInt(3)];
          return livre.dessine
              ? r.avec(femme: hasard.nextBool(), lecture: hasard.nextBool())
              : r;
        }

        int pageAuHasard(ReglageLivre r) {
          final PlanLivre plan = r.plan(livre);
          return plan.numero(hasard.nextInt(plan.pages));
        }

        // Ouvert pour la premiere fois, ou a une place gardee : dans la meme
        // taille, dans une autre, ou d'un livre remis en page depuis.
        final ReglageLivre depart = reglageAuHasard();
        _Verite vrai = _Verite(livre, depart.plan(livre).premier, depart);
        PlaceLivre? place;
        bool remis = false;
        if (hasard.nextInt(4) > 0) {
          final ReglageLivre avant = reglageAuHasard();
          vrai = _Verite(livre, pageAuHasard(avant), avant);
          final VoletLivre v = _volet(livre, avant, vrai.partie);
          remis = hasard.nextInt(4) == 0;
          place = PlaceLivre(
            partie: vrai.partie,
            pages: remis
                ? '${v.fichier}@00000000'
                : PlaceLivre.pagesDe(livre, v),
            page: vrai.numero,
            lieu: vrai.ligne,
          );
        }
        EndroitDuLecteur ouvrir(ReglageLivre reglage, PlaceLivre? place) =>
            EndroitDuLecteur(
              livre: livre,
              reglage: reglage,
              fichier: reseau.lire,
              redemander: reseau.demander,
              place: place,
            )..choisir(reglage);
        EndroitDuLecteur ici = ouvrir(depart, place);
        suite.add('ouvrir ${depart.garde} a ${place?.garde}');

        // Un livre remis en page : seule la ligne se retrouve, pas le numero.
        int attendu(ReglageLivre r) {
          if (!remis) return vrai.dansTaille(r);
          final VoletLivre v = _volet(livre, r, vrai.partie);
          return v.etat.premier +
              _site(v.fichier).pageDe(vrai.ligne, r.version(livre)) -
              1;
        }

        ReglageLivre choisi = depart;
        // Une place gardee dit sa ligne ; sinon, il faut lire la page.
        bool ligneGardee = place != null;

        // Peut-on savoir a coup sur ou l'on est, dans [r] ?
        bool seSait(ReglageLivre r) =>
            ligneGardee ||
            livre.dessine ||
            r.age == vrai.dans.age ||
            vrai.numero == _volet(livre, vrai.dans, vrai.partie).etat.premier ||
            reseau.lire(vrai.dans.fichier(livre, vrai.partie)).value != null;

        void verifier() {
          String dit(String quoi) =>
              '$quoi, graine $graine\n${suite.join('\n')}';
          final int? page = ici.page;
          final bool sue = seSait(ici.reglage);
          if (page == null) {
            attentes++;
          } else if (sue) {
            montrees++;
            expect(page, attendu(ici.reglage), reason: dit('page'));
          } else {
            // Sa ligne ne peut pas se lire : une page proche, qui ne se garde
            // pas. L'endroit, lui, n'a pas change.
            approchees++;
            expect(
              (page - attendu(ici.reglage)).abs(),
              lessThanOrEqualTo(math.max(2, ici.volet.etat.pages ~/ 5)),
              reason: dit('une page trop loin : $page'),
            );
          }
          // Une page lue se garde ; une autre, jamais.
          final bool lue =
              page != null &&
              sue &&
              reseau.lire(ici.volet.fichier).value != null;
          expect(ici.place != null, lue, reason: dit('gardee, ou non'));
          if (ici.place case final PlaceLivre p) {
            gardees++;
            expect(p.partie, vrai.partie, reason: dit('partie'));
            expect(p.page, page, reason: dit('page gardee'));
            expect(
              p.pages,
              PlaceLivre.pagesDe(livre, ici.volet),
              reason: dit('pages'),
            );
            expect(
              (p.lieu.chapitre, p.lieu.debut),
              (vrai.ligne.chapitre, vrai.ligne.debut),
              reason: dit('ligne gardee'),
            );
          }
          // Rien en route : la taille choisie est la, avec sa page ; ou la page
          // dit qu'elle n'est pas arrivee.
          if (reseau.enRoute.isEmpty) {
            expect(ici.demande, isNull, reason: dit('on attend pour rien'));
            expect(ici.reglage, choisi, reason: dit('taille'));
            expect(
              page != null || reseau.lire(ici.volet.fichier).hasError,
              isTrue,
              reason: dit('ni page ni phrase'),
            );
          }
        }

        verifier();
        final int pas = 3 + hasard.nextInt(14);
        for (int i = 0; i < pas; i++) {
          final int geste = hasard.nextInt(10);
          if (geste < 3) {
            // Un fichier arrive, ou manque.
            final List<String> route = reseau.enRoute;
            if (route.isEmpty) continue;
            final String nom = route[hasard.nextInt(route.length)];
            if (hasard.nextInt(3) == 0) {
              reseau.manquer(nom);
              suite.add('$nom manque');
            } else {
              reseau.arriver(nom);
              suite.add('$nom arrive');
            }
            ici.avancer();
          } else if (geste < 6) {
            // Il choisit une taille : l'endroit ne change pas.
            choisi = reglageAuHasard();
            suite.add('choisir ${choisi.garde}');
            ici.choisir(choisi);
            changees++;
          } else if (geste < 8) {
            // Il tourne la page montree.
            final int? page = ici.page;
            if (page == null) continue;
            final ReglageLivre dans = ici.reglage;
            final int? suivante = hasard.nextBool()
                ? ici.plan.apres(page)
                : ici.plan.avant(page);
            if (suivante == null) continue;
            suite.add('tourner a $suivante (${dans.garde})');
            expect(ici.aller(suivante, dans: dans), isTrue);
            // Le feuilletage le redit en arrivant : elle y est deja.
            expect(ici.aller(suivante, dans: dans), isFalse);
            vrai = _Verite(livre, suivante, dans);
            remis = ligneGardee = false;
          } else if (geste == 8 && hasard.nextBool()) {
            // Il ferme le livre, et le rouvre : rien n'a change.
            final PlaceLivre? gardee = ici.place;
            if (gardee == null) continue;
            suite.add('rouvrir a ${gardee.garde}');
            ici = ouvrir(ici.reglage, PlaceLivre.depuis(gardee.garde));
            choisi = ici.reglage;
            ligneGardee = true;
            rouverts++;
          } else if (geste == 8) {
            // Une feuille ouverte dans une taille d'avant repond maintenant.
            final ReglageLivre dans = reglageAuHasard();
            final int page = pageAuHasard(dans);
            suite.add('aller a $page (${dans.garde})');
            if (ici.aller(page, dans: dans)) {
              vrai = _Verite(livre, page, dans);
              remis = ligneGardee = false;
            }
          } else {
            // « Reessayer ».
            if (!reseau.lire(ici.volet.fichier).hasError) continue;
            suite.add('reessayer');
            ici.choisir(ici.reglage);
            choisi = ici.reglage;
          }
          verifier();
        }
        // Le reseau revient : tout finit par se montrer.
        for (int tour = 0; tour < 4; tour++) {
          for (final String nom in reseau.etats.keys.toList()) {
            if (reseau.lire(nom).value == null) reseau.arriver(nom);
          }
          ici.avancer();
        }
        suite.add('tout arrive');
        verifier();
        expect(ici.page, isNotNull, reason: suite.join('\n'));
      }
      // Le hasard a bien tout visite.
      expect(montrees, greaterThan(10000));
      expect(gardees, greaterThan(5000));
      expect(changees, greaterThan(5000));
      expect(rouverts, greaterThan(500));
      if (!livre.dessine) {
        expect(attentes, greaterThan(500));
        expect(approchees, greaterThan(50));
      }
    });
  }
}
