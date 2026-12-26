// Historique du controleur : le modele des rapports de mission et le port de
// lecture.
//
// Un rapport envoye n'est jamais reecrit (C10) : le detail est en lecture, seul
// « Ajouter un complement » l'enrichit. Le statut vient du serveur, tel quel :
// Envoye, Complement ajoute, A terminer.
//
// Aucun serveur n'est branche (K-28) : le port par defaut echoue, honnete, et
// la demonstration le remplace.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart'
    show FutureProviderFamily, ProviderOrFamily;

import '../../core/gestion_eleves/page_curseur.dart';
import 'compte_rendu_controle.dart';
import 'observation_controle.dart';

/// Le statut d'un rapport.
enum StatutRapport {
  /// Envoye a l'administration.
  envoye,

  /// Un complement a ete ajoute au rapport envoye.
  complementAjoute,

  /// La visite est transmise, le compte rendu reste a terminer.
  aTerminer,
}

/// Un complement ajoute a un rapport envoye : le rapport parent n'est pas
/// modifie.
@immutable
class ComplementRapport {
  /// Cree le complement.
  const ComplementRapport({
    required this.date,
    required this.texte,
    this.motif,
    this.auteur,
  });

  /// Date et heure de l'ajout.
  final DateTime date;

  /// Le contenu.
  final String texte;

  /// Le motif, facultatif.
  final String? motif;

  /// Nom d'affichage de l'auteur, fixe par le serveur, jamais saisi par
  /// l'application. Nul : le controleur connecte (« Vous »). Revue CT-R m4.
  final String? auteur;
}

/// Un rapport de mission, en lecture.
@immutable
class RapportControle {
  /// Cree le rapport.
  const RapportControle({
    required this.id,
    required this.missionId,
    required this.classe,
    required this.enseignant,
    required this.debut,
    required this.dureeObservee,
    required this.statut,
    this.seanceId,
    this.faits,
    this.choix,
    this.observation,
    this.eleve,
    this.presents = const <String>[],
    this.complements = const <ComplementRapport>[],
    this.paysEnseignant,
  });

  /// Identifiant du rapport.
  final String id;

  /// La mission d'origine : son fil d'echanges.
  final String missionId;

  /// La seance observee : la reprise d'un compte rendu « A terminer » rouvre
  /// CETTE visite (revue CT-R B1). Nulle si le serveur ne la donne pas.
  final String? seanceId;

  /// La Classe observee.
  final String classe;

  /// L'enseignant, nom d'affichage professionnel (C8).
  final String enseignant;

  /// Le pays declare par l'enseignant (ENS-PAYS-1), nul s'il ne l'est pas ou
  /// tant que le serveur ne le rend pas (BR-1).
  final String? paysEnseignant;

  /// Debut de la seance observee.
  final DateTime debut;

  /// Duree de presence du controleur.
  final Duration dureeObservee;

  /// Statut.
  final StatutRapport statut;

  /// Les faits automatiques de la seance, nuls s'ils ne sont pas encore
  /// consolides.
  final FaitsVisite? faits;

  /// La reponse du controleur, nulle tant que le compte rendu est a terminer.
  final ChoixCompteRendu? choix;

  /// L'observation structuree, s'il y en a une.
  final ObservationControle? observation;

  /// Le prenom de l'eleve concerne, du roster autorise (C8), s'il y a lieu.
  final String? eleve;

  /// Les eleves presents seulement : prenom et initiale du nom, jamais les
  /// absents.
  final List<String> presents;

  /// Les complements, du plus ancien au plus recent.
  final List<ComplementRapport> complements;

  /// Une NOUVELLE vue du rapport avec [c] ajoute a la fin et le statut «
  /// Complement ajoute ». Le rapport d'origine n'est jamais modifie (C10) :
  /// aucun champ n'est reecrit, la liste est recopiee.
  RapportControle avecComplement(ComplementRapport c) => RapportControle(
    id: id,
    missionId: missionId,
    seanceId: seanceId,
    classe: classe,
    enseignant: enseignant,
    debut: debut,
    dureeObservee: dureeObservee,
    statut: StatutRapport.complementAjoute,
    faits: faits,
    choix: choix,
    observation: observation,
    eleve: eleve,
    presents: presents,
    complements: List<ComplementRapport>.unmodifiable(<ComplementRapport>[
      ...complements,
      c,
    ]),
  );
}

/// Ce que l'Historique demande : des filtres, cherches dans tous les rapports.
typedef FiltreRapports = ({
  /// Le debut de la seance observee, au plus tot ; ou toujours.
  DateTime? depuis,

  /// Une classe, par son nom ; ou toutes.
  String? classe,

  /// Un statut, ou tous.
  StatutRapport? statut,

  /// Le rapport d'une seule seance.
  String? seanceId,
});

/// Aucun filtre.
const FiltreRapports tousLesRapports = (
  depuis: null,
  classe: null,
  statut: null,
  seanceId: null,
);

/// Une page de rapports, et de quoi remplir les menus de filtre : les classes et
/// le nombre de chaque statut, comptes par le serveur sur tous les rapports.
@immutable
class PageRapports extends PageCurseur<RapportControle> {
  /// Cree une page, sur une page deja lue.
  PageRapports(
    PageCurseur<RapportControle> page, {
    required this.classes,
    required this.comptes,
  }) : super(
         lignes: page.lignes,
         total: page.total,
         suivant: page.suivant,
         taille: page.taille,
       );

  /// La meme page faite de rapports deja lus, avec les regles du serveur : la
  /// demonstration et les essais.
  factory PageRapports.enMemoire(
    Iterable<RapportControle> tous,
    FiltreRapports filtre, {
    String? curseur,
    int taille = 20,
  }) {
    final List<RapportControle> tries = tous.toList()
      ..sort(
        (RapportControle a, RapportControle b) => b.debut.compareTo(a.debut),
      );
    return PageRapports(
      PageCurseur<RapportControle>.enMemoire(
        <RapportControle>[
          for (final RapportControle r in tries)
            if ((filtre.classe ?? r.classe) == r.classe &&
                (filtre.statut ?? r.statut) == r.statut &&
                (filtre.seanceId ?? r.seanceId) == r.seanceId &&
                !(filtre.depuis?.isAfter(r.debut) ?? false))
              r,
        ],
        curseur: curseur,
        taille: taille,
      ),
      classes: <String>{
        for (final RapportControle r in tries) r.classe,
      }.toList()..sort(),
      comptes: <StatutRapport, int>{
        for (final StatutRapport s in StatutRapport.values)
          s: tries.where((RapportControle r) => r.statut == s).length,
      },
    );
  }

  /// Les classes de tous les rapports.
  final List<String> classes;

  /// Le nombre de rapports de chaque statut.
  final Map<StatutRapport, int> comptes;

  /// La meme page, [maj] a la place du rapport d'avant, les nombres compris.
  PageRapports avecRapport(RapportControle maj) {
    final StatutRapport? avant = lignes
        .where((RapportControle r) => r.id == maj.id)
        .firstOrNull
        ?.statut;
    return PageRapports(
      changee((RapportControle r) => r.id == maj.id ? maj : r),
      classes: classes,
      comptes: <StatutRapport, int>{
        for (final MapEntry<StatutRapport, int>(:StatutRapport key, :int value)
            in comptes.entries)
          key: avant == null
              ? value
              : value - (key == avant ? 1 : 0) + (key == maj.statut ? 1 : 0),
      },
    );
  }
}

/// Le port de l'Historique.
abstract interface class PortHistorique {
  /// Les rapports du controleur, du plus recent au plus ancien : la page qui
  /// suit [curseur].
  Future<PageRapports> rapports(FiltreRapports filtre, {String? curseur});

  /// Ajoute un complement au rapport [rapportId] : seuls le contenu et le motif
  /// facultatif partent, jamais le rapport. Rend le complement date par le
  /// serveur ; leve une erreur sans confirmation.
  Future<ComplementRapport> ajouterComplement(
    String rapportId, {
    required String texte,
    String? motif,
  });
}

/// Le port par defaut, sans serveur : tout echoue, rien n'est simule.
class HistoriqueIndisponible implements PortHistorique {
  /// Cree le port.
  const HistoriqueIndisponible();

  @override
  Future<PageRapports> rapports(
    FiltreRapports filtre, {
    String? curseur,
  }) async => throw StateError('Aucun serveur branche (BR-1).');

  @override
  Future<ComplementRapport> ajouterComplement(
    String rapportId, {
    required String texte,
    String? motif,
  }) async => throw StateError('Aucun serveur branche (BR-1).');
}

/// Le port de l'Historique : neutre par defaut, remplace en demonstration.
final Provider<PortHistorique> portHistoriqueProvider =
    Provider<PortHistorique>((Ref _) => const HistoriqueIndisponible());

/// Une page de l'Historique. Oubliee des qu'elle n'est plus montree : la page
/// d'avant se relit au lieu de mentir.
final FutureProviderFamily<
  PageRapports,
  ({FiltreRapports filtre, String? curseur})
>
rapportsControleurProvider = FutureProvider.autoDispose
    .family<PageRapports, ({FiltreRapports filtre, String? curseur})>(
      (Ref ref, ({FiltreRapports filtre, String? curseur}) cle) => ref
          .watch(portHistoriqueProvider)
          .rapports(cle.filtre, curseur: cle.curseur),
      dependencies: <ProviderOrFamily>[portHistoriqueProvider],
      retry: (int _, Object _) => null,
    );
