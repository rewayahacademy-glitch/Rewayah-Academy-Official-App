// PERSONNES-UNE-PAGE, etape (f) point 2 (pilote, 21/11/2026 : « on ne perd
// aucune fonction et on ne garde pas de doublons deguises »).
//
// L'etat d'une selection de dossiers et ses gestes, sortis de la file des
// candidatures et de la liste des enseignants pour servir aussi a la page
// unique « Personnes ». Rien n'est reecrit : ce qui est retenu, « Selectionner
// la page », « Selectionner les N resultats », la barre du lot, ce qui reste
// retenu apres un lot et le geste d'une ligne sont le code de
// `candidatures_page.dart` et de `enseignants_page.dart`, deplace ici. Les
// trois pages l'appellent ; aucune ne decide un droit (le serveur refuse).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/candidature/gestes_candidature.dart';
import '../../core/candidature/modeles_candidatures_direction.dart';
import '../../core/candidature/modeles_lot_candidatures.dart';
import '../../core/candidature/port_candidatures_direction.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/widgets/local_feedback.dart' show NatureAvis;
import '../admin_candidature/geste_de_ligne.dart';
import '../selection_personnes/barre_choix.dart';
import 'libelles_candidatures.dart' show nomAffiche;
import 'lot_candidatures.dart';

/// Ce qu'une page retient pour un lot : des identifiants de candidature, dans
/// l'ordre ou ils ont ete retenus, gardes d'une page a l'autre. [L] : la ligne
/// gardee avec l'identifiant quand la page en a besoin (les gestes qu'un
/// enseignant permet en lot se lisent sur sa ligne).
class SelectionLot<L> {
  /// Les identifiants retenus. L'ordre d'insertion est garde : apres
  /// « Selectionner les N resultats », c'est l'ordre de la liste rendu par le
  /// serveur.
  final Set<String> ids = <String>{};

  /// Les lignes retenues dont la page a donne la ligne, par identifiant.
  final Map<String, L> lignes = <String, L>{};

  /// La selection est celle de tous les resultats du filtre ([totalTous] est
  /// le nombre exact rendu par le serveur).
  bool tousRetenus = false;

  /// Le nombre exact de resultats du filtre, ou `null`.
  int? totalTous;

  /// La lecture de tous les resultats est en cours.
  bool lectureTous = false;

  /// La lecture de tous les resultats a echoue : la selection n'a pas change.
  bool echecTous = false;

  /// Le nombre de dossiers retenus.
  int get nombre => ids.length;

  /// Vrai sans rien de retenu.
  bool get estVide => ids.isEmpty;

  /// Vrai quand [id] est retenu.
  bool contient(String id) => ids.contains(id);

  /// Retient [id], ou le relache s'il l'etait.
  void basculer(String id, [L? ligne]) {
    if (ids.remove(id)) {
      lignes.remove(id);
    } else {
      retenir(id, ligne);
    }
    oublierTous();
  }

  /// Retient [id].
  void retenir(String id, [L? ligne]) {
    ids.add(id);
    if (ligne != null) lignes[id] = ligne;
  }

  /// Relache [id].
  void relacher(String id) {
    ids.remove(id);
    lignes.remove(id);
  }

  /// Relache tout.
  void vider() {
    ids.clear();
    lignes.clear();
  }

  /// Relache tout, et oublie « tous les resultats ».
  void relacherTout() {
    vider();
    oublierTous();
  }

  /// La selection n'est plus « tous les resultats ».
  void oublierTous() {
    tousRetenus = false;
    totalTous = null;
    echecTous = false;
  }

  /// Aucune candidature de ce lot ne peut recevoir le geste : elles restent
  /// retenues, en fin d'ordre ; le lot suivant porte sur les suivantes.
  void reporterEnFin(List<String> tentes) {
    final List<String> tentees = <String>[
      for (final String id in tentes)
        if (ids.remove(id)) id,
    ];
    ids.addAll(tentees);
  }

  /// Le serveur a rendu son rapport. Les lignes reussies sortent de la
  /// selection ; celles qui n'etaient pas dans ce lot restent retenues, puis
  /// les exclues et les refusees, en fin d'ordre. [toutRelacher] : la page relache tout apres un lot.
  /// Rend la phrase a dire (le compte, apres la reponse du serveur ; les
  /// refus du serveur y sont dits).
  String apresRapport(RapportLot rapport, {bool toutRelacher = false}) {
    if (toutRelacher) {
      relacherTout();
    } else {
      for (final LigneRapportLot l in rapport.lignes) {
        if (l.issue == IssueLigneLot.reussie) relacher(l.id);
      }
      reporterEnFin(<String>[
        for (final LigneRapportLot l in rapport.lignes)
          if (l.issue != IssueLigneLot.reussie) l.id,
      ]);
      oublierTous();
    }
    final r = t.admin.candidatures.lot.feuille.rapport;
    if (rapport.rejoue) return r.rejoue;
    final String reussies = r.reussies(n: rapport.reussies);
    // Des refus : la phrase les dit, comme sa nature (`natureRapportLot`).
    if (rapport.refusees == 0) return reussies;
    return r.bilanRefus(
      reussies: reussies,
      refusees: r.refusees(n: rapport.refusees),
    );
  }
}

/// La nature de la phrase de [SelectionLot.apresRapport], lue dans le
/// rapport du serveur : un lot rejoue n'a rien ecrit (information) ; un lot
/// ou le serveur a refuse au moins une ligne, ou qui n'a rien traite, est un
/// echec, jamais une coche ; sinon une reussite.
NatureAvis natureRapportLot(RapportLot rapport) {
  if (rapport.rejoue) return NatureAvis.information;
  if (rapport.refusees > 0 || rapport.reussies == 0) return NatureAvis.echec;
  return NatureAvis.reussite;
}

/// « Selectionner les N resultats » : le serveur rend le nombre exact et les
/// identifiants du filtre en cours, dans l'ordre de la liste. Une lecture sans
/// effet : la selection ne change qu'a la reponse ; un echec le dit et laisse
/// la selection telle quelle. [encoreCourant] : faux quand le filtre ou le tri
/// a change pendant la lecture (la reponse ne vaut plus). [maj] : le
/// `setState` de la page ; [monte] : la page est encore a l'ecran.
Future<void> retenirTousLesResultats<L>({
  required SelectionLot<L> selection,
  required PortCandidaturesDirection port,
  required FiltreCandidatures filtre,
  required TriCandidatures tri,
  required bool Function() encoreCourant,
  required void Function(VoidCallback) maj,
  required bool Function() monte,
}) async {
  if (selection.lectureTous) return;
  maj(() {
    selection
      ..lectureTous = true
      ..echecTous = false;
  });
  try {
    final SelectionCandidatures sel = await port.selectionnerTout(
      filtre: filtre,
      tri: tri,
    );
    if (!monte()) return;
    if (!encoreCourant()) {
      maj(() => selection.lectureTous = false);
      return;
    }
    maj(() {
      selection
        ..lectureTous = false
        ..vider()
        ..ids.addAll(sel.ids)
        ..tousRetenus = true
        ..totalTous = sel.total;
    });
  } on Object {
    if (!monte()) return;
    maj(() {
      selection
        ..lectureTous = false
        ..echecTous = true;
    });
  }
}

/// Ouvre la feuille du lot sur ce que [selection] retient. Au-dela du plafond
/// du serveur, le lot porte sur les premieres retenues, dans l'ordre de la
/// liste ; la barre le dit avant.
Future<void> lancerLotDeLaSelection<L>(
  BuildContext context, {
  required SelectionLot<L> selection,
  required GesteLot geste,
  required CapacitesCandidatures capacites,
  required void Function(RapportLot rapport) onRapport,
  void Function(List<String> ids)? onAucunEligible,
}) => ouvrirFeuilleLot(
  context,
  geste: geste,
  ids: selection.ids.take(plafondLotCandidatures).toList(),
  capacites: capacites,
  onRapport: onRapport,
  onAucunEligible: selection.nombre > plafondLotCandidatures
      ? onAucunEligible
      : null,
);

/// La barre des dossiers coches (`BarreChoix`, la meme sur toutes les listes) :
/// les actions communes a toutes les listes ([avant], « Exporter les fiches »
/// d'abord), les gestes du lot que les capacites ouvrent, puis [apres]
/// (« Supprimer »). Un geste que le serveur n'accepte pas pour tout le monde
/// reste propose : la feuille du lot nomme ceux qu'il exclut, et pourquoi. Hors
/// ligne, aucune action : la phrase dit pourquoi.
class BarreLot extends StatelessWidget {
  /// Cree la barre.
  const BarreLot({
    required this.nombre,
    required this.capacites,
    required this.horsLigne,
    required this.onRelacher,
    required this.onLancer,
    required this.cleOperation,
    this.surLaPage,
    this.gestes = GesteLot.values,
    this.avant = const <ActionChoix>[],
    this.apres = const <ActionChoix>[],
    this.nombreTout = 0,
    this.onToutCocher,
    this.compte,
    this.lecture = false,
    this.phrase = '',
    this.cleBarre,
    super.key,
  });

  /// La cle de la barre elle-meme.
  final Key? cleBarre;

  /// Le compte en mots ; `null` : « 3 selectionnees ».
  final String? compte;

  /// Les actions avant les gestes du lot.
  final List<ActionChoix> avant;

  /// Les actions apres eux.
  final List<ActionChoix> apres;

  /// Le nombre de dossiers de la page affichee.
  final int nombreTout;

  /// Coche la page ; `null` : elle l'est deja.
  final VoidCallback? onToutCocher;

  /// Vrai : les dossiers coches se lisent avant une action.
  final bool lecture;

  /// Ce que la page a de plus a dire (« Lecture de tous les resultats »).
  final String phrase;

  /// Le nombre de dossiers retenus.
  final int nombre;

  /// Ceux de la page affichee, ou `null` : tous.
  final int? surLaPage;

  /// Les capacites lues au serveur.
  final CapacitesCandidatures capacites;

  /// Vrai hors connexion.
  final bool horsLigne;

  /// Les gestes proposes.
  final List<GesteLot> gestes;

  /// Relache la selection.
  final VoidCallback onRelacher;

  /// Lance un geste du lot.
  final void Function(GesteLot geste) onLancer;

  /// La cle de l'operation d'un geste.
  final Key Function(GesteLot geste) cleOperation;

  /// La cle du menu « Autres actions » (« Actions » au telephone).
  static const Key cleAutres = BarreChoix.cleAutres;

  @override
  Widget build(BuildContext context) {
    final l = t.admin.candidatures.lot;
    final int n = nombre;
    final bool tropNombreuses = n > plafondLotCandidatures;
    final List<ActionChoix> duLot = <ActionChoix>[
      // « Ecrire » d'abord : le plus courant.
      for (final GesteLot g in <GesteLot>[
        if (gestes.contains(GesteLot.ecrire)) GesteLot.ecrire,
        ...gestes.where((GesteLot g) => g != GesteLot.ecrire),
      ])
        // « Ecrire » n'est pas un geste de la fiche : il suit le droit d'agir
        // en lot, que le serveur controle a nouveau.
        if (g.geste == null
            ? capacites.peutAgirEnLot
            : capacites.geste(g.geste!.capacite))
          ActionChoix(
            cle: cleOperation(g),
            libelle: libelleGesteLot(g),
            destructive: g == GesteLot.refuser,
            onPress: () => onLancer(g),
          ),
    ];
    return BarreChoix(
      cleBarre: cleBarre,
      compte: compte ?? l.selectionnees(n: n),
      nombre: n,
      surLaPage: surLaPage,
      nombreTout: nombreTout,
      onToutCocher: onToutCocher,
      onRelacher: onRelacher,
      phrase: horsLigne
          ? t.admin.candidatures.selection.horsLigne
          : lecture
          ? t.choisir.lecture
          : phrase.isNotEmpty
          ? phrase
          : tropNombreuses
          ? l.parTranche(
              n: plafondLotCandidatures,
              reste: n - plafondLotCandidatures,
            )
          : '',
      actions: horsLigne
          ? const <ActionChoix>[]
          : <ActionChoix>[...avant, ...duLot, ...apres],
    );
  }
}

/// Le geste d'une ligne et ce que la page en dit : le nom du dossier qui se
/// lit, l'echec en mots, le retour apres la reponse du serveur.
mixin GesteDeLigneEtat<W extends ConsumerStatefulWidget> on ConsumerState<W> {
  /// Le nom de la candidature dont le dossier se lit avant un geste du menu,
  /// ou `null`.
  String? ouvertureLigne;

  /// L'echec d'un geste du menu, dit en mots, ou `null` : rien n'a ete fait.
  String? echecLigne;

  /// Le retour du dernier geste ou du dernier lot : dit seulement apres la
  /// reponse du serveur.
  String? retourLigne;

  /// Ce que dit [retourLigne] : la reussite d'un geste ou d'un lot, ou une
  /// information (la selection retiree par un filtre).
  NatureAvis natureRetourLigne = NatureAvis.reussite;

  /// Le geste d'une ligne : lire le dossier (la ligne n'en porte ni la version
  /// ni les reponses), rappeler la table des gestes sur ce qu'on vient de lire,
  /// puis ouvrir **la meme feuille** que la fiche. Rien n'est fait si le geste
  /// n'est plus permis. [relire] : la liste se relit (filtres, tri et page
  /// gardes).
  Future<void> jouerGesteDeLigne(
    LigneCandidature ligne,
    GesteCandidature geste,
    CapacitesCandidatures capacites, {
    required VoidCallback relire,
  }) async {
    if (ouvertureLigne != null) return;
    setState(() {
      ouvertureLigne = nomAffiche(ligne);
      echecLigne = null;
      retourLigne = null;
    });
    final ResultatGesteDeLigne resultat = await lancerGesteDeLigne(
      context,
      ref,
      ligne: ligne,
      geste: geste,
      capacites: capacites,
      onLu: () {
        if (mounted) setState(() => ouvertureLigne = null);
      },
    );
    if (!mounted) return;
    if (resultat.aRelire) relire();
    setState(() {
      ouvertureLigne = null;
      if (resultat.echec) {
        echecLigne = resultat.message;
      } else if (resultat.issue != IssueGesteDeLigne.renonce) {
        retourLigne = resultat.message;
        natureRetourLigne = NatureAvis.reussite;
      }
    });
  }
}
