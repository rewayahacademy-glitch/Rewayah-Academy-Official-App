import 'package:flutter/foundation.dart';

/// Une ligne, ou un passage, d'une page du livre.
typedef RangDePage = ({int page, int rang});

/// Comment la personne regarde les pages ouvertes : telles quelles, une ligne a
/// la fois, ou les mots caches pour reciter.
///
/// Rien ne s'ecrit nulle part : ni la ligne suivie, ni ce qu'on a recite.
@immutable
class RegardPage {
  /// Cree un regard ; sans rien, les pages telles quelles.
  const RegardPage({
    this.recite = false,
    this.suivie,
    this.montres = const <RangDePage>{},
  });

  /// Vrai quand les mots sont caches.
  final bool recite;

  /// La ligne suivie : elle reste claire, le reste s'efface un peu.
  final RangDePage? suivie;

  /// Les passages montres, pendant qu'on recite.
  final Set<RangDePage> montres;

  /// Vrai quand le passage [rang] de [page] est montre.
  bool montre(int page, int rang) => montres.contains((page: page, rang: rang));

  /// La ligne touchee : on la suit ; la meme, une seconde fois : tout revient.
  RegardPage suivre(int page, int rang) {
    final RangDePage ici = (page: page, rang: rang);
    return RegardPage(suivie: suivie == ici ? null : ici);
  }

  /// Toucher ailleurs : tout revient.
  RegardPage toutRevoir() => RegardPage(recite: recite, montres: montres);

  /// Le passage touche se montre ; une seconde fois, il se cache.
  RegardPage montrer(int page, int rang) {
    final RangDePage ici = (page: page, rang: rang);
    return RegardPage(
      recite: recite,
      montres: montres.contains(ici)
          ? (<RangDePage>{...montres}..remove(ici))
          : <RangDePage>{...montres, ici},
    );
  }

  /// « Reciter », puis « Montrer ».
  RegardPage basculer() => RegardPage(recite: !recite);

  /// On tourne la page : elle est claire, ou toute couverte si l'on recite.
  RegardPage tourner() => RegardPage(recite: recite);

  /// Au clavier, d'une ligne ou d'un passage a l'autre dans [ordre] : le
  /// suivant s'allume ou se montre ; en arriere, le dernier revient. Apres la
  /// derniere ligne, tout revient.
  RegardPage avancer(List<RangDePage> ordre, {bool enArriere = false}) {
    if (ordre.isEmpty) return this;
    if (recite) {
      final RangDePage? cible = enArriere
          ? ordre.where(montres.contains).lastOrNull
          : ordre.where((RangDePage r) => !montres.contains(r)).firstOrNull;
      return cible == null ? this : montrer(cible.page, cible.rang);
    }
    final RangDePage? ici = suivie;
    final int i = ici == null
        ? (enArriere ? ordre.length : -1)
        : ordre.indexOf(ici);
    final int vers = enArriere ? i - 1 : i + 1;
    return RegardPage(
      suivie: vers < 0 || vers >= ordre.length ? null : ordre[vers],
    );
  }
}

/// Change le regard, a partir de celui du moment.
typedef ChangerLeRegard = void Function(
  RegardPage Function(RegardPage avant) geste,
);
