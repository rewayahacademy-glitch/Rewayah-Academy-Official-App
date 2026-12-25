import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/livres_classe/catalogue_classe.g.dart';
import '../../core/livres_classe/livre_classe.dart';
import '../../core/livres_classe/livre_lu.dart';
import '../../core/preferences/preferences_locales.dart'
    show StockagePreferences;
import '../../core/session/session_controleur.dart';
import '../../core/session/session_state.dart';
import '../../core/tc_bibliotheque/library_resource.dart' show PolitiqueAcces;
import '../tc_mushaf/preferences_mushaf.dart' show stockageMushafProvider;

/// Un endroit d'un livre : la partie, et le lieu dans cette partie.
typedef EndroitLivre = ({PartieLivre partie, LieuLivre lieu});

/// Ou retrouver une place gardee dans l'ancien plan d'« Apprendre a lire »
/// (avant le 24/12/2026) : la premiere page de la lecon qui enseigne la meme
/// chose, jamais plus loin que ce que l'eleve a deja lu ([placesDuPlanDAvant]).
/// Sans cela, le livre ouvrirait, sans le dire, la lecon qui porte aujourd'hui
/// le meme rang. Un endroit que le nouveau plan n'a pas deplace reste le meme.
/// « Les sourates courtes » n'ont gagne que leur annonce, en tete : chaque lecon
/// y a avance d'un rang, avec les memes lignes.
EndroitLivre dansLePlanDuJour(PartieLivre partie, LieuLivre lieu) {
  if (partie == PartieLivre.sourates) {
    return (
      partie: partie,
      lieu: LieuLivre(lieu.chapitre + 1, lieu.debut, lieu.fin),
    );
  }
  final (PartieLivre, int)? ici = placesDuPlanDAvant[partie]?[lieu.chapitre];
  return ici == null
      ? (partie: partie, lieu: lieu)
      : (partie: ici.$1, lieu: LieuLivre(ici.$2, 1, 1));
}

/// L'endroit ou la personne s'est arretee dans un livre : la page, tant que le
/// livre garde les memes pages, et le lieu (la lecon et la ligne, la sourate et
/// le verset), pour la retrouver quand elles ont change : une autre taille, ou
/// un livre remis en page depuis.
@immutable
class PlaceLivre {
  /// Cree une place.
  const PlaceLivre({
    required this.partie,
    required this.pages,
    required this.page,
    required this.lieu,
  });

  /// Relit une place gardee ([garde]) ; `null` si illisible.
  static PlaceLivre? depuis(String? garde) {
    final List<String> p = (garde ?? '').split('|');
    if (p.length != 6) return null;
    final PartieLivre? partie = PartieLivre.values
        .where((PartieLivre x) => x.name == p.first)
        .firstOrNull;
    final List<int?> n = <int?>[
      for (final String x in p.skip(2)) int.tryParse(x),
    ];
    if (partie == null || n.contains(null) || n.first! < 1) return null;
    // Les deux regles, a la fin de « Lire dans le Coran » jusqu'au 24/12/2026,
    // se lisent depuis dans « Les sourates courtes » : une place d'avant ne dit
    // pas encore l'empreinte de ses pages.
    final String? empreinte = p[1].split('@').elementAtOrNull(1);
    final int? regle = partie == PartieLivre.lecture && empreinte == null
        ? _reglesDeplacees[n[1]]
        : null;
    final EndroitLivre la = regle != null
        ? (partie: PartieLivre.sourates, lieu: LieuLivre(regle, n[2]!, n[3]!))
        : (partie: partie, lieu: LieuLivre(n[1]!, n[2]!, n[3]!));
    final EndroitLivre ici =
        empreinte == null || empreintesDuPlanDAvant.contains(empreinte)
        ? dansLePlanDuJour(la.partie, la.lieu)
        : la;
    return PlaceLivre(
      partie: ici.partie,
      pages: p[1],
      page: n[0]!,
      lieu: ici.lieu,
    );
  }

  /// Le rang des deux regles dans l'ancienne table de « Lire dans le Coran »,
  /// et leur rang dans celle des « Sourates courtes » : les allongements longs,
  /// puis le noun sans voyelle et le tanwin.
  static const Map<int, int> _reglesDeplacees = <int, int>{16: 6, 17: 13};

  /// Ce qui dit que [page] vaut encore : le nom du fichier lu et le debut de
  /// son empreinte. Un livre dessine a les memes pages a tout age et pour
  /// chacun : un seul de ses fichiers repond pour tous.
  static String pagesDe(LivreClasse livre, VoletLivre volet) {
    final String nom = livre.dessine
        ? const ReglageLivre().fichier(livre, volet.partie)
        : volet.fichier;
    final String? empreinte = fichiersLivresClasse[nom]?.ressource?.empreinte;
    return empreinte == null ? nom : '$nom@${empreinte.substring(0, 8)}';
  }

  /// Vrai quand le numero de la page vaut encore dans [volet]. Une place gardee
  /// avant que l'empreinte soit retenue n'est sure que pour un livre dessine :
  /// aucun n'a change de pages depuis.
  bool memesPages(LivreClasse livre, VoletLivre volet) =>
      pages == pagesDe(livre, volet) || (livre.dessine && !pages.contains('@'));

  /// La partie du livre.
  final PartieLivre partie;

  /// Les pages ou l'on lisait ([pagesDe]).
  final String pages;

  /// Le numero de la page dans le livre.
  final int page;

  /// Le lieu, dans la partie.
  final LieuLivre lieu;

  /// La forme gardee.
  String get garde =>
      '${partie.name}|$pages|$page'
      '|${lieu.chapitre}|${lieu.debut}|${lieu.fin}';
}

/// Ce que l'appareil retient des livres de classe pour la personne connectee :
/// la taille et les dessins choisis (les memes pour tous les livres), la place
/// dans chaque livre, et les livres que le serveur lui a deja ouverts (pour
/// les relire sans reseau).
///
/// Garde sur l'appareil seulement, comme les reglages du lecteur du Coran, et
/// par le meme stockage ([stockageMushafProvider]).
class MemoireLivresClasse {
  /// Cree la memoire.
  const MemoireLivresClasse(this._stockage, this._profil);

  final StockagePreferences _stockage;
  final String _profil;

  String get _cleReglage => 'livresClasse.reglage.$_profil';

  String _clePlace(LivreClasse l) => 'livresClasse.place.${l.name}.$_profil';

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
      // Rien a dire a la personne : elle lit, sa place ne sera pas retenue.
      return;
    }
  }

  /// Le reglage choisi ; `null` sans choix.
  Future<ReglageLivre?> reglage() async =>
      ReglageLivre.depuis(await _lire(_cleReglage));

  /// Garde le reglage.
  Future<void> garderReglage(ReglageLivre r) => _ecrire(_cleReglage, r.garde);

  /// Le reglage que l'enseignant a choisi pour la Classe [groupe], dans la
  /// salle ; `null` sans choix.
  Future<ReglageLivre?> reglageDeClasse(String groupe) async =>
      ReglageLivre.depuis(await _lire('$_cleReglage.classe.$groupe'));

  /// Garde le reglage de la Classe [groupe].
  Future<void> garderReglageDeClasse(String groupe, ReglageLivre r) =>
      _ecrire('$_cleReglage.classe.$groupe', r.garde);

  /// La place dans [livre] ; `null` s'il n'a jamais ete ouvert.
  Future<PlaceLivre?> place(LivreClasse livre) async =>
      PlaceLivre.depuis(await _lire(_clePlace(livre)));

  /// Garde la place dans [livre].
  Future<void> garderPlace(LivreClasse livre, PlaceLivre place) =>
      _ecrire(_clePlace(livre), place.garde);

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
