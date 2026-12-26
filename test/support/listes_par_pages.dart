// Une liste du serveur pour les essais, rendue page par page comme lui : le
// curseur est le rang de la ligne suivante, opaque pour l'ecran.

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/service_evaluations.dart';
import 'package:rewayah_academy/core/admin/service_qualite.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/finance/mouvements_profil.dart';
import 'package:rewayah_academy/core/fraicheur/avis_flottant.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/widgets/entete_page.dart';
import 'package:rewayah_academy/core/widgets/pied_de_liste.dart';

/// La page de [toutes] qui suit [curseur].
PageCurseur<T> pageDe<T>(List<T> toutes, {String? curseur, int taille = 20}) =>
    PageCurseur<T>.enMemoire(toutes, curseur: curseur, taille: taille);

/// Le pied de la liste montree.
Finder get piedDeListe => find.byKey(PiedDeListe.cle);

/// La tranche ecrite dans le pied (« 21-40 sur 45 »).
String trancheMontree(WidgetTester tester) => tester
    .widget<Text>(find.byKey(const ValueKey<String>('nav-position')))
    .data!;

/// Les fleches du pied ; une fleche sans page n'est pas rendue.
Finder get pageSuivante => find.byKey(const ValueKey<String>('nav-suivant'));

/// Voir [pageSuivante].
Finder get pagePrecedente =>
    find.byKey(const ValueKey<String>('nav-precedent'));

/// Revient du detail ouvert a sa liste. Au telephone, un message en haut couvre
/// le bouton de retour : il se ferme d'abord.
Future<void> revenirALaListe(WidgetTester tester) async {
  final Finder croix = find.byKey(AvisFlottant.cleFermer);
  if (croix.evaluate().isNotEmpty) {
    await tester.tap(croix);
    await tester.pumpAndSettle();
  }
  final Finder retour = find.byType(DisqueRetour);
  await tester.ensureVisible(retour);
  await tester.tap(retour);
  await tester.pumpAndSettle();
}

/// Le message en haut de l'ecran.
Finder avisEnHaut(String message) => find.widgetWithText(AvisFlottant, message);

/// [n] seances debitees, la plus recente d'abord, chacune a son montant : « −1 »
/// pour la premiere, « −45 » pour la quarante-cinquieme.
List<MouvementProfil> mouvementsEnNombre(int n) => <MouvementProfil>[
  for (int i = 1; i <= n; i++)
    MouvementProfil(
      id: 'm-$i',
      date: DateTime(2026, 10, 4, 18, 30).subtract(Duration(days: i)),
      nature: NatureMouvement.debitSeance,
      montant: Montant(-100 * i, 'USD'),
    ),
];

/// La page des evaluations du serveur, sur une liste donnee.
PageEvaluations pageEvaluationsDe(
  List<EvaluationAdmin> toutes,
  VueEvaluations vue, {
  String? curseur,
  int taille = 20,
}) {
  List<EvaluationAdmin> dans(VueEvaluations v) => <EvaluationAdmin>[
    for (final EvaluationAdmin e in toutes)
      if (switch (v) {
        VueEvaluations.toutes => true,
        VueEvaluations.planifiees => e.statut == StatutEvaluation.planifiee,
        VueEvaluations.realisees => e.statut == StatutEvaluation.realisee,
        VueEvaluations.annulees => e.statut == StatutEvaluation.annulee,
        VueEvaluations.certifications => e.type == TypeEvaluation.certification,
      })
        e,
  ];
  final PageCurseur<EvaluationAdmin> p = pageDe<EvaluationAdmin>(
    dans(vue),
    curseur: curseur,
    taille: taille,
  );
  return PageEvaluations(
    lignes: p.lignes,
    total: p.total,
    suivant: p.suivant,
    taille: p.taille,
    comptes: <VueEvaluations, int>{
      for (final VueEvaluations v in VueEvaluations.values) v: dans(v).length,
    },
  );
}

/// La page Qualite du serveur, sur une liste donnee.
class FauxServiceQualite implements ServiceQualite {
  /// Cree le service.
  FauxServiceQualite(this.anomalies, {this.taille = 20});

  /// Toutes les lignes, dans l'ordre du serveur.
  List<AnomalieQualite> anomalies;

  /// La taille d'une page.
  final int taille;

  /// Chaque page demandee.
  final List<(VueQualite, String?)> lues = <(VueQualite, String?)>[];

  /// Une panne, levee a chaque lecture tant qu'elle est posee.
  Exception? erreur;

  List<AnomalieQualite> _dans(VueQualite vue) => <AnomalieQualite>[
    for (final AnomalieQualite a in anomalies)
      if (switch (vue) {
        VueQualite.toutes => true,
        VueQualite.ouvertes => a.controleStatut == StatutControleQualite.ouvert,
        VueQualite.traitees => a.controleStatut == StatutControleQualite.traite,
      })
        a,
  ];

  @override
  Future<PageQualite> page(VueQualite vue, {String? curseur}) async {
    lues.add((vue, curseur));
    if (erreur case final Exception e) throw e;
    final PageCurseur<AnomalieQualite> p = pageDe<AnomalieQualite>(
      _dans(vue),
      curseur: curseur,
      taille: taille,
    );
    return PageQualite(
      lignes: p.lignes,
      total: p.total,
      suivant: p.suivant,
      taille: p.taille,
      comptes: <VueQualite, int>{
        for (final VueQualite v in VueQualite.values) v: _dans(v).length,
      },
    );
  }

  @override
  Future<void> traiter({
    required TypeAnomalieQualite type,
    required String refId,
    String? note,
  }) async {
    anomalies = <AnomalieQualite>[
      for (final AnomalieQualite a in anomalies)
        if (a.type == type && a.refId == refId)
          AnomalieQualite(
            type: a.type,
            refId: a.refId,
            studentId: a.studentId,
            studentPrenom: a.studentPrenom,
            studentNom: a.studentNom,
            teacherId: a.teacherId,
            teacherPrenom: a.teacherPrenom,
            teacherNom: a.teacherNom,
            depuis: a.depuis,
            controleStatut: StatutControleQualite.traite,
            controleNote: note,
          )
        else
          a,
    ];
  }
}
