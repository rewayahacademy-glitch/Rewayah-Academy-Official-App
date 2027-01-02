import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/livres_classe/livre_classe.dart';
import '../../core/preferences/preferences_locales.dart'
    show StockagePreferences;
import '../../core/session/session_controleur.dart';
import '../../core/session/session_state.dart';
import '../../core/tc_bibliotheque/library_resource.dart' show PolitiqueAcces;
import '../tc_mushaf/preferences_mushaf.dart' show stockageMushafProvider;

/// Ce que l'appareil retient des livres de classe pour la personne connectee :
/// les livres que le serveur lui a deja ouverts (pour les relire sans reseau),
/// et l'affichage qu'un enseignant a choisi pour chaque classe.
///
/// La place dans un livre et l'affichage de chacun sont dans le carnet
/// (`carnet_lecture.dart`) : ils suivent le compte.
class MemoireLivresClasse {
  /// Cree la memoire.
  const MemoireLivresClasse(this._stockage, this._profil);

  final StockagePreferences _stockage;
  final String _profil;

  String _cleClasse(String groupe) =>
      'livresClasse.reglage.$_profil.classe.$groupe';

  String _cleOuvert(LivreClasse l) => 'livresClasse.ouvert.${l.name}.$_profil';

  Future<String?> _lire(String cle) async {
    try {
      return await _stockage.lire(cle);
    } on Object {
      // Un stockage illisible ne ferme pas le livre : on part du debut.
      return null;
    }
  }

  Future<void> _ecrire(String cle, String valeur) async {
    try {
      await _stockage.ecrire(cle, valeur);
    } on Object {
      // Rien a dire a la personne : elle lit.
      return;
    }
  }

  /// Le reglage que l'enseignant a choisi pour la Classe [groupe], dans la
  /// salle ; `null` sans choix.
  Future<ReglageLivre?> reglageDeClasse(String groupe) async =>
      ReglageLivre.depuis(await _lire(_cleClasse(groupe)));

  /// Garde le reglage de la Classe [groupe].
  Future<void> garderReglageDeClasse(String groupe, ReglageLivre r) =>
      _ecrire(_cleClasse(groupe), r.garde);

  /// Vrai quand le serveur a deja ouvert [livre] a cette personne, ici.
  Future<bool> dejaOuvert(LivreClasse livre) async =>
      await _lire(_cleOuvert(livre)) == '1';

  /// Retient la derniere reponse du serveur pour [livre].
  Future<void> garderOuvert(LivreClasse livre, {required bool ouvert}) =>
      _ecrire(_cleOuvert(livre), ouvert ? '1' : '0');

  /// Qui voyait [livre] avant que la direction le ferme depuis cet appareil ;
  /// `null` s'il n'y a rien de retenu, ou si le livre a change depuis :
  /// [revision] est celle qu'il porte maintenant, et le serveur l'augmente a
  /// chaque ecriture, attribution a une classe comprise. C'est l'etat du livre,
  /// pas celui d'une personne : il vaut pour tout compte de la direction.
  Future<PolitiqueAcces?> accesAvantFermeture(
    LivreClasse livre, {
    required int revision,
  }) async {
    final List<String> garde = (await _lire(_cleAvant(livre)) ?? '').split('@');
    if (garde.length != 2 || garde[1] != '$revision') return null;
    return PolitiqueAcces.depuisSql(garde[0]);
  }

  /// Retient qui voyait [livre], qui vient d'etre ferme a la [revision].
  Future<void> garderAccesAvantFermeture(
    LivreClasse livre,
    PolitiqueAcces acces, {
    required int revision,
  }) => _ecrire(_cleAvant(livre), '${acces.valeurSql}@$revision');

  /// Ou en est la personne dans le jeu de la lecon [lecon] : l'etape a ouvrir,
  /// et les lettres qui avaient demande de l'aide.
  Future<({int etape, List<String> aRevoir})> etapeDuJeu(String lecon) async {
    final List<String> garde = (await _lire(_cleJeu(lecon)) ?? '').split('|');
    return (
      etape: int.tryParse(garde.first) ?? 0,
      aRevoir: garde.length < 2 || garde[1].isEmpty
          ? const <String>[]
          : garde[1].split(' '),
    );
  }

  /// Retient [etape] et [aRevoir] pour la prochaine fois.
  Future<void> garderEtapeDuJeu(
    String lecon,
    int etape, [
    List<String> aRevoir = const <String>[],
  ]) => _ecrire(_cleJeu(lecon), '$etape|${aRevoir.join(' ')}');

  /// Les lettres que la personne a apprises en entier, une par une.
  Future<Set<String>> lettresApprises() async =>
      (await _lire(_cleLettres) ?? '').split('').toSet();

  /// Retient qu'elle a fini [lettre].
  Future<void> garderLettreApprise(String lettre) async =>
      _ecrire(_cleLettres, <String>{...await lettresApprises(), lettre}.join());

  String get _cleLettres => 'livresClasse.lettresApprises.$_profil';

  String _cleJeu(String lecon) => 'livresClasse.jeu.$lecon.$_profil';

  String _cleAvant(LivreClasse l) => 'livresClasse.avant.${l.name}';
}

/// Le compte connecte ; `null` sans session. Tout ce que l'application retient
/// d'un livre lui appartient : un autre compte sur le meme appareil repart de
/// zero.
final Provider<String?> profilDesLivresProvider = Provider<String?>((Ref ref) {
  try {
    return ref.watch(sessionProvider.select((SessionState s) => s.profileId));
  } on Object {
    // Aucune session lisible (harnais, demarrage).
    return null;
  }
});

/// La memoire des livres de classe de la personne connectee.
final Provider<MemoireLivresClasse> memoireLivresClasseProvider =
    Provider<MemoireLivresClasse>(
      (Ref ref) => MemoireLivresClasse(
        ref.watch(stockageMushafProvider),
        ref.watch(profilDesLivresProvider) ?? 'anonyme',
      ),
    );
