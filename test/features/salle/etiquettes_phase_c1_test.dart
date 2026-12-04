// C1-FENETRE (arbitrage du pilote du 03/12/2026, consigne 34) : « un parent
// qui lit « Salle ouverte » a T-15 alors que la salle est fermee, c'est
// faux ». De T-20 a T-5, seul l'essai de la camera et du micro est ouvert ;
// les quatre etiquettes de phase le disent, et « Salle ouverte » revient a
// T-5. Un test par etiquette, en francais, en anglais et en arabe.
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/seance_famille/seance_famille.dart';
import 'package:rewayah_academy/core/tc_groupe/libelles_tc_groupe.dart';
import 'package:rewayah_academy/core/tc_horloge/emplacement_entree.dart';
import 'package:rewayah_academy/core/tc_horloge/session_clock_vm.dart';
import 'package:rewayah_academy/core/widgets/halo_compte.dart';
import 'package:rewayah_academy/core/widgets/selecteur_profils.dart'
    show PointStatut;
import 'package:rewayah_academy/core/widgets/status_pill.dart' show TonEtat;
import 'package:rewayah_academy/features/accueil_famille/bloc_seance.dart';
import 'package:rewayah_academy/features/classe_tuteur/carte_seance_classe.dart';
import 'package:rewayah_academy/features/notifications/halo_salle.dart'
    show haloEteintPendantEssai;

import '../../fixtures/tuteur/faux_seances_famille.dart';

/// Le debut du cours, et deux instants : T-15 (essai seulement) et T-4
/// (classe ouverte).
final DateTime _debut = DateTime.utc(2026, 9, 21, 15);
final DateTime _t15 = _debut.subtract(const Duration(minutes: 15));
final DateTime _t4 = _debut.subtract(const Duration(minutes: 4));
final DateTime _t18 = _debut.subtract(const Duration(minutes: 18));

/// Ce qu'un parent lirait « salle ouverte », dans la langue courante.
List<String> _ditOuverte() => <String>[
  LibellesGroupe.salleOuverteCourt,
  t.tuteur.accueil.etatCourt.salleOuverte,
  t.classe.entree.annonce.fenetreOuverte,
];

/// Faux si un texte dit que la salle est ouverte.
void _neditPasOuverte(String? texte) {
  if (texte == null) return;
  for (final String ouverte in _ditOuverte()) {
    expect(texte, isNot(contains(ouverte)), reason: texte);
  }
  if (LocaleSettings.currentLocale == AppLocale.fr) {
    expect(texte.toLowerCase(), isNot(contains('ouverte')), reason: texte);
  }
}

EmplacementEntree _emplacement(DateTime maintenant) => EmplacementEntree.pour(
  role: RoleEntree.eleve,
  horloge: _horloge(maintenant),
  nomClasse: 'Classe An-Nour',
);

const HorlogeAffichee _paris = HorlogeAffichee(
  fuseauIana: 'Europe/Paris',
  libelleVille: 'Paris',
  heureLocaleRendue: '17:00',
  dateLocaleRendue: 'Lundi 21 septembre',
);

AffichageSeance _affichage(DateTime maintenant) => AffichageSeance.depuis(
  seanceFictive(debutUtc: _debut, heureFoyer: _paris),
  maintenantServeurUtc: maintenant,
);

SessionClockVM _horloge(DateTime maintenant) => SessionClockVM.depuisFenetre(
  fenetre: FenetreSeance(
    debutUtc: _debut,
    finPrevueUtc: _debut.add(const Duration(minutes: 45)),
    fenetreAcces: const Duration(minutes: 20),
    graceApresFin: const Duration(minutes: 15),
  ),
  maintenantServeurUtc: maintenant,
  horlogeUtilisateur: _paris,
);

EtatHaloCompte _halo({required bool essai}) => EtatHaloCompte.salle(
  action: 'Rejoindre',
  chemin: '/',
  agir: (_) {},
  essaiSeulement: essai,
);

void main() {
  setUpAll(() async {
    await LocaleSettings.setLocale(AppLocale.ar);
    await LocaleSettings.setLocale(AppLocale.en);
    await LocaleSettings.setLocale(AppLocale.fr);
  });
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  for (final AppLocale langue in <AppLocale>[
    AppLocale.fr,
    AppLocale.en,
    AppLocale.ar,
  ]) {
    group(langue.languageCode, () {
      setUp(() => LocaleSettings.setLocaleSync(langue));

      test('1. LibellesGroupe.salleOuverteCourt : pastille et bandeau', () {
        final AffichageSeance avant = _affichage(_t15);
        final AffichageSeance apres = _affichage(_t4);
        expect(avant.etat, EtatSeanceFamille.salleOuverte);
        expect(avant.essaiSeulement, isTrue);
        expect(avant.pastille!.libelle, t.avantSalle.phaseCourt);
        expect(bandeauSeance(avant).gauche, t.avantSalle.phaseCourt);
        expect(
          avant.pastille!.libelle,
          isNot(LibellesGroupe.salleOuverteCourt),
        );
        // A T-5 et apres, la classe est ouverte : le mot revient.
        expect(apres.essaiSeulement, isFalse);
        expect(apres.pastille!.libelle, LibellesGroupe.salleOuverteCourt);
        expect(bandeauSeance(apres).gauche, LibellesGroupe.salleOuverteCourt);
      });

      test(
        '2. tuteur.accueil.etatCourt.salleOuverte : selecteur de profils',
        () {
          expect(_affichage(_t15).etatCourt, t.avantSalle.phaseCourt);
          expect(
            _affichage(_t4).etatCourt,
            t.tuteur.accueil.etatCourt.salleOuverte,
          );
        },
      );

      test('3. tc.groupe.temps.salleOuverte : ligne d etat de la carte', () {
        final String avant = LibellesGroupe.ligneEtat(_horloge(_t15));
        expect(avant, startsWith(t.avantSalle.phaseCourt));
        expect(avant, isNot(contains(LibellesGroupe.salleOuverteCourt)));
        final String apres = LibellesGroupe.ligneEtat(_horloge(_t4));
        expect(apres, contains(LibellesGroupe.salleOuverteCourt));
      });

      test('4. nav.halo.salleNom : le halo et son nom lu', () {
        final EtatHaloCompte essai = _halo(essai: true);
        expect(
          essai.nomAccessible('Compte'),
          t.avantSalle.haloNom(compte: 'Compte'),
        );
        expect(essai.motCourt, t.avantSalle.phaseCourt);
        expect(essai.titre, t.avantSalle.haloTitre);
        final EtatHaloCompte ouverte = _halo(essai: false);
        expect(
          ouverte.nomAccessible('Compte'),
          t.nav.halo.salleNom(compte: 'Compte'),
        );
      });

      // Relecture du pilote (03/12/2026, point 3) : a T-18 aucune surface ne
      // dit « ouverte », ni vert ni halo ; a T-4, toutes le disent.
      test('5. T-18 : aucune surface ne dit « ouverte » ; T-4 : toutes', () {
        final AffichageSeance a18 = _affichage(_t18);
        final EmplacementEntree e18 = _emplacement(_t18);
        expect(a18.essaiSeulement, isTrue);
        expect(a18.point, PointStatut.neutre);
        expect(a18.pastille!.ton, isNot(TonEtat.succes));
        expect(bandeauSeance(a18).ton, TonEtat.neutre);
        expect(e18.etat, EtatEntree.fenetreOuverte);
        expect(e18.essaiSeulement, isTrue);
        expect(e18.annonce, t.avantSalle.haloTitre);
        expect(haloEteintPendantEssai(_debut, _t18), isTrue);
        for (final String? texte in <String?>[
          a18.pastille!.libelle,
          a18.etatCourt,
          bandeauSeance(a18).gauche,
          LibellesGroupe.ligneEtat(_horloge(_t18)),
          e18.libelle,
          e18.annonce,
          e18.detail,
          e18.libelleLecteur,
        ]) {
          _neditPasOuverte(texte);
        }

        final AffichageSeance a4 = _affichage(_t4);
        final EmplacementEntree e4 = _emplacement(_t4);
        expect(a4.essaiSeulement, isFalse);
        expect(a4.point, PointStatut.succes);
        expect(bandeauSeance(a4).ton, TonEtat.succes);
        expect(a4.pastille!.libelle, LibellesGroupe.salleOuverteCourt);
        expect(a4.etatCourt, t.tuteur.accueil.etatCourt.salleOuverte);
        expect(
          LibellesGroupe.ligneEtat(_horloge(_t4)),
          contains(LibellesGroupe.salleOuverteCourt),
        );
        expect(e4.essaiSeulement, isFalse);
        expect(e4.annonce, t.classe.entree.annonce.fenetreOuverte);
        expect(haloEteintPendantEssai(_debut, _t4), isFalse);
      });
    });
  }
}
