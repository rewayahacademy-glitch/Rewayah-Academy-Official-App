import '../../../../core/recherche/budgets_recherche.dart';
import '../../../../core/recherche/modeles_recherche.dart';
import '../../../../core/recherche/normalisation_recherche.dart';
import '../../../../core/recherche/port_recherche.dart';
import '../../../com_messages/port_messages_metier.dart';
import '../classes_supports/pagination_domaine.dart';

/// Le moteur « Fils ».
///
/// Il cherche **les fils**, pas les messages : l'interlocuteur, sa fonction et
/// l'objet auquel le fil est lie. Jamais le corps d'un message, jamais l'apercu
/// du dernier message (un apercu est un morceau de message), jamais une piece
/// jointe ni un fichier. La recherche dans le texte d'un fil reste interne a ce
/// fil, dans le module Communications (`recherche_fils.dart`).
///
/// Il ne recode pas Communications : il lit `PortMessagesMetier.fils()`, dont le
/// serveur ne rend que ce que la personne a le droit de lire. Aucun droit
/// supplementaire n'est ajoute ici. Un fil qui n'est pas un fil metier (annonce,
/// publication) est ecarte. Une panne fait echouer le domaine : un fil manquant
/// ne se fait pas passer pour « aucun resultat ».
///
/// **Le comptable** : seuls les fils « Profil de paiement » lui sont rendus,
/// les seuls que le serveur lui donne (`com_est_partie` : l'equipe n'y est
/// partie, pour un comptable, que pour ce type d'objet) et les seuls qui ont,
/// chez lui, un ecran (`Routes.comptableFilProfilPaiementPour`). Le resultat
/// porte l'identifiant du beneficiaire (l'objet du fil), pas celui du fil :
/// c'est ce que l'adresse attend.
///
/// **Reserve** : filtre local sur la liste des fils deja autorises par le
/// serveur (`com_lister_fils_resume`, toutes les pages ; `com_lister_fils` avec
/// un serveur d'avant).
class MoteurFils implements MoteurRechercheDomaine {
  /// Cree le moteur sur les fils metier.
  const MoteurFils({required this.messages, this.espaces});

  /// Les fils metier.
  final PortMessagesMetier messages;

  /// Les espaces auxquels ce moteur repond ; `null` : tous, l'Interface
  /// guidee exceptee.
  final Set<EspaceRecherche>? espaces;

  @override
  DomaineRecherche get domaine => DomaineRecherche.fils;

  /// L'Interface guidee n'a pas de messagerie.
  @override
  Future<bool> disponiblePour(ContexteRecherche contexte) async =>
      contexte.espace != EspaceRecherche.eleveGuide &&
      (espaces?.contains(contexte.espace) ?? true);

  @override
  Future<ReponseDomaine> rechercher({
    required String requete,
    required ContexteRecherche contexte,
    String? curseur,
    int limite = BudgetsRecherche.limiteCommune,
  }) async {
    if (!await disponiblePour(contexte)) {
      return ReponseEchec(domaine, StatutRecherche.contexteRevoque);
    }
    final String cle = normaliserPourRecherche(requete);
    // Toute la liste, page apres page, sans limite. A des milliers de fils, il
    // faudra une recherche au serveur.
    final List<ResumeFil> fils = await lireTousLesFils(messages);
    final bool comptable = contexte.espace == EspaceRecherche.comptable;
    final List<ResultatRecherche> trouves = <ResultatRecherche>[
      for (final ResumeFil f in fils)
        if (estFilMetier(f) &&
            (!comptable || f.objet.type == TypeObjetLie.profilPaiement) &&
            correspondTousLesTermes(_champs(f), cle))
          ResultatRecherche(
            type: TypeResultat.fil,
            // Chez le comptable, l'adresse du fil est celle du beneficiaire.
            reference: comptable ? f.objet.id : f.id,
            titre: f.objet.libelle,
            contexte: _interlocuteurs(f),
            cible: CibleRecherche(
              kind: KindCible.fil,
              reference: comptable ? f.objet.id : f.id,
            ),
          ),
    ];
    return pageDeResultats(
      domaine: domaine,
      contexte: contexte,
      requeteNormalisee: cle,
      trouves: trouves,
      curseur: curseur,
      limite: limite,
    );
  }

  /// Les seuls champs ou une correspondance peut tomber : ni apercu, ni texte.
  static String _champs(ResumeFil f) => normaliserPourRecherche(
    <String>[
      for (final Participant p in f.interlocuteurs) ...<String>[
        p.nomAffiche,
        ?p.fonction,
      ],
      f.objet.libelle,
    ].join(' '),
  );

  static String? _interlocuteurs(ResumeFil f) {
    final List<String> noms = <String>[
      for (final Participant p in f.interlocuteurs) p.nomAffiche,
    ];
    return noms.isEmpty ? null : noms.join(', ');
  }
}
