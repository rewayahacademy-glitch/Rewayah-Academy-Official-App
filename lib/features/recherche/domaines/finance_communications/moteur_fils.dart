import '../../../../core/i18n/strings.g.dart';
import '../../../../core/recherche/budgets_recherche.dart';
import '../../../../core/recherche/modeles_recherche.dart';
import '../../../../core/recherche/normalisation_recherche.dart';
import '../../../../core/recherche/port_recherche.dart';
import '../../../com_messages/port_messages_metier.dart';
import '../../../com_studio/port_studio.dart';
import '../classes_supports/pagination_domaine.dart';

/// Le moteur « Fils et canaux » (RECH-D4, spec RECH-03 §3 « Communications »).
///
/// Il cherche **les fils**, pas les messages : l'interlocuteur, sa fonction et
/// l'objet auquel le fil est lie ; et les **noms des canaux** du Studio.
/// Jamais le corps d'un message, jamais l'apercu du dernier message (un apercu
/// est un morceau de message), jamais une piece jointe ni un fichier. La
/// recherche dans le texte d'un fil reste interne a ce fil, dans le module
/// Communications (`recherche_fils.dart`, `recherche_studio.dart`).
///
/// Il ne recode pas Communications : il lit `PortMessagesMetier.fils()` et
/// `PortStudio.rechercher`, dont le serveur ne rend que ce que la personne a
/// le droit de lire. Aucun droit supplementaire n'est ajoute ici. Un fil
/// qui n'est pas un fil metier (annonce, publication) est ecarte.
///
/// **Une panne de l'une des deux sources fait echouer le domaine** : un fil
/// manquant ne se fait pas passer pour « aucun resultat ».
///
/// **Le comptable** (RECHERCHE D4, 08/11/2026) : seuls les fils « Profil de
/// paiement » lui sont rendus, les seuls que le serveur lui donne (`com_est_partie` :
/// l'equipe n'y est partie, pour un comptable, que pour ce type d'objet) et les
/// seuls qui ont, chez lui, un ecran (`Routes.comptableFilProfilPaiementPour`).
/// Le resultat porte l'identifiant du beneficiaire (l'objet du fil), pas celui
/// du fil : c'est ce que l'adresse attend. Aucun canal du Studio, jamais.
///
/// **Reserve** : filtre local sur la liste des fils deja autorises par le
/// serveur (`com_lister_fils_resume`, par pages ; `com_lister_fils` avec un
/// serveur d'avant). PERF-C : au plus [pagesCherchees] pages.
class MoteurFils implements MoteurRechercheDomaine {
  /// Cree le moteur sur les fils metier et, si le Studio est servi, ses canaux.
  const MoteurFils({
    required this.messages,
    this.studio,
    this.espacesStudio = const <EspaceRecherche>{
      EspaceRecherche.administration,
    },
    this.espaces,
  });

  /// Les fils metier.
  final PortMessagesMetier messages;

  /// Le Studio, ou `null` quand l'application n'en a pas.
  final PortStudio? studio;

  /// Les espaces qui ont un Studio (reserve a l'administration en V1).
  final Set<EspaceRecherche> espacesStudio;

  /// Les espaces auxquels ce moteur repond ; `null` : tous, l'Interface
  /// guidee exceptee.
  final Set<EspaceRecherche>? espaces;

  /// PERF-C (29/11/2026) : avec une liste lue par pages
  /// (`com_lister_fils_resume`), la recherche parcourt au plus ce nombre de
  /// pages de 50 : les 500 conversations a l'activite la plus recente. Avant,
  /// chaque recherche relisait tous les messages de tous les fils.
  static const int pagesCherchees = 10;

  /// Les fils ou chercher : toute la liste d'un port sans pages, sinon ses
  /// [pagesCherchees] premieres pages.
  Future<List<ResumeFil>> _filsCherchables() async {
    final PortMessagesMetier port = messages;
    if (port is! PortPagesFils) return port.fils();
    final List<ResumeFil> tous = <ResumeFil>[];
    CurseurFils? apres;
    for (int i = 0; i < pagesCherchees; i++) {
      final PageFils page = await (port as PortPagesFils).pageFils(
        apres: apres,
      );
      tous.addAll(page.fils);
      apres = page.suivante;
      if (apres == null) break;
    }
    return tous;
  }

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
    final List<ResumeFil> fils = await _filsCherchables();
    final PortStudio? leStudio = espacesStudio.contains(contexte.espace)
        ? studio
        : null;
    final List<ResumeCanal> canaux = leStudio == null
        ? const <ResumeCanal>[]
        : (await leStudio.rechercher(requete)).sansCanalAbsent().canaux;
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
      for (final ResumeCanal c in canaux)
        if (correspondTousLesTermes(normaliserPourRecherche(c.nom), cle))
          ResultatRecherche(
            type: TypeResultat.fil,
            reference: c.id,
            titre: c.nom,
            contexte: t.recherche.contexte.canalStudio,
            cible: CibleRecherche(kind: KindCible.canal, reference: c.id),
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
