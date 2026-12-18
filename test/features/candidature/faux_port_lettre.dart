// LETTRE-CANDIDATS : un faux serveur de la lettre pour les tests. Le texte
// vient des fichiers du depot (`docs/current/CANDIDATURES/LETTRE-CANDIDATS/`),
// jamais de l'application : c'est le meme texte que le serveur rendra.
import 'dart:async';
import 'dart:io';

import 'package:rewayah_academy/features/candidature/lettre/port_interactions_guide.dart';
import 'package:rewayah_academy/features/candidature/lettre/port_lettre.dart';

/// Les parties de la lettre dans [langue], lues dans le fichier du depot.
List<PartieLettre> partiesDuDepot(String langue) {
  final String brut = File(
    'docs/current/CANDIDATURES/LETTRE-CANDIDATS/LETTRE-$langue.md',
  ).readAsStringSync();
  final String depuis = brut.substring(brut.indexOf('## 1.'));
  final List<String> blocs = depuis.split(RegExp(r'^## ', multiLine: true))
    ..removeAt(0);
  return <PartieLettre>[
    for (int k = 0; k < blocs.length; k++)
      PartieLettre(
        code: 'p${k + 1}',
        titre: blocs[k]
            .split('\n')
            .first
            .replaceFirst(RegExp(r'^\d+\.\s*'), '')
            .trim(),
        corps: blocs[k].substring(blocs[k].indexOf('\n') + 1).trim(),
      ),
  ];
}

/// Un faux port : rend [reponse], ou la lettre du depot dans la langue
/// demandee quand [reponse] est nulle.
class FauxPortLettre implements PortLettre {
  /// Cree le faux port.
  FauxPortLettre({this.reponse, this.erreur});

  /// La reponse fixe, ou nulle pour la lettre ouverte.
  final LectureLettre? reponse;

  /// L'erreur a lever, le cas echeant.
  final Exception? erreur;

  /// Les langues demandees.
  final List<String> langues = <String>[];

  @override
  Future<LectureLettre> lire({required String langue}) async {
    langues.add(langue);
    if (erreur != null) throw erreur!;
    return reponse ??
        LectureLettre.ouverte(
          parties: partiesDuDepot(langue),
          version: '2026-11-20',
          langue: langue,
        );
  }
}

/// Un faux serveur des interactions : totaux de depart, fil vide, et une
/// panne a la demande.
class FauxPortInteractions implements PortInteractionsGuide {
  /// Cree le faux port avec [jaime] « J'aime » par partie au depart.
  FauxPortInteractions({
    this.jaime = 3,
    this.enPanne = false,
    this.commentairesOuverts = true,
    List<CommentaireGuide> fil = const <CommentaireGuide>[],
  }) {
    _fil.addAll(fil);
  }

  /// Les « J'aime » de depart par partie.
  final int jaime;

  /// Vrai : tout appel d'ecriture echoue.
  bool enPanne;

  /// H11-TER : le serveur n'a pas encore repondu a un avis tant que l'accord
  /// attend.
  Completer<void>? accord;

  /// H11-TER : le nombre d'avis recus.
  int avisRecus = 0;

  /// Faux : le serveur dit que la direction ne lit pas encore les
  /// commentaires (GUIDE-AVIS, 21/11/2026).
  final bool commentairesOuverts;

  final Map<String, AvisPartie> _avis = <String, AvisPartie>{};
  final List<CommentaireGuide> _fil = <CommentaireGuide>[];

  final List<String> _precisions = <String>[];

  /// Les commentaires recus.
  List<CommentaireGuide> get fil => List<CommentaireGuide>.unmodifiable(_fil);

  /// Les lignes « ce qui n'est pas clair » recues, `partie:phrase` (H4-BIS).
  List<String> get precisions => List<String>.unmodifiable(_precisions);

  AvisPartie _ligne(String code) =>
      _avis[code] ?? AvisPartie(code: code, jaime: jaime, pasClair: 0);

  @override
  Future<InteractionsGuide> lire() async => InteractionsGuide(
    avis: <String, AvisPartie>{
      for (int k = 1; k <= 14; k++) 'p$k': _ligne('p$k'),
    },
    commentaires: List<CommentaireGuide>.of(_fil),
    commentairesOuverts: commentairesOuverts,
  );

  @override
  Future<AvisPartie> donnerAvis({
    required String partie,
    AvisGuide? avis,
  }) async {
    avisRecus++;
    await accord?.future;
    if (enPanne) throw Exception('panne');
    return _avis[partie] = _ligne(partie).avec(avis);
  }

  @override
  Future<CommentaireGuide> commenter({
    required String partie,
    required String corps,
  }) async {
    if (enPanne) throw Exception('panne');
    final CommentaireGuide c = CommentaireGuide(
      id: 'c${_fil.length + 1}',
      partie: partie,
      corps: corps,
      creeLe: DateTime(2026, 11, 20, 23),
      auteur: AuteurCommentaire.moi,
    );
    _fil.add(c);
    return c;
  }

  @override
  Future<CommentaireGuide> preciserPasClair({
    required String partie,
    required String phrase,
  }) async {
    if (enPanne) throw Exception('panne');
    if (_ligne(partie).monAvis != AvisGuide.pasClair) {
      throw Exception('guide : aucun Pas clair sur cette partie');
    }
    _precisions.add('$partie:$phrase');
    return commenter(partie: partie, corps: phrase);
  }
}
