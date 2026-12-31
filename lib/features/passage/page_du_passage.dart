import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/passage/passage.dart';
import '../../core/passage/suite_reperes.dart';
import 'surface_passage.dart';

/// Ce que retient une piece qui montre un passage : le passage a l'ecran, et la
/// page ouverte. La meme chose pour le Coran et pour nos livres.
mixin PageDuPassage<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  /// Le passage donne par l'ecran.
  Passage get donne;

  /// Le passage que la personne vient de poser ; `null` : on lit.
  ValueChanged<Passage>? get onPassage;

  /// Les endroits du support, dans l'ordre.
  SuiteDeReperes get suite;

  /// La page de [b] ([bout] : ou il commence, ou ou il finit) ; `null` tant
  /// qu'elle se cherche. Ecoute ce qui la donne.
  int? pageDe(Borne b, Bout bout);

  /// Les endroits de [page], dans l'ordre, si elle est deja lue ; `null` sinon.
  List<Borne>? endroitsDe(int page);

  /// La page d'apres, d'avant ; `null` au bout.
  int? apres(int page);
  int? avant(int page);

  /// Le nom d'une page, dit par la bulle au bord de l'autre.
  String nomDe(int page);

  /// Le passage a l'ecran : il suit le doigt, puis se donne ([poser]).
  late Passage passage = donne;

  /// La page ouverte ; `null` : celle du bout a montrer.
  int? tournee;

  /// Le bout a montrer ; `null` : la fin quand on marque (l'enseignant la
  /// confirme), le debut quand on lit.
  Bout? montre;

  /// La derniere page montree : elle reste pendant qu'une autre se cherche.
  int? derniere;

  /// Vrai quand le doigt tient un rond.
  bool get tenu => _avant != null;

  /// Ce que l'ecran montrait quand le doigt a pris le rond.
  ({Passage passage, int? tournee, Bout? montre})? _avant;

  /// Vrai : on marque ; faux : on lit.
  bool get marque => onPassage != null;

  /// L'ecran a donne un autre passage que [ancien] (« le meme pour toute la
  /// classe ») : il s'ouvre a sa page.
  void recevoir(Passage ancien) {
    if (donne == ancien || donne == passage) return;
    passage = donne;
    tournee = null;
    montre = null;
  }

  /// Le doigt prend un rond.
  void tenir() => setState(
    () => _avant = (passage: passage, tournee: tournee, montre: montre),
  );

  /// Le geste est fini.
  void poser() {
    if (tenu) setState(() => _avant = null);
    if (passage != donne) onPassage?.call(passage);
  }

  /// Le geste n'a pas eu lieu : tout revient comme avant lui.
  void annuler() => setState(() {
    passage = _avant!.passage;
    tournee = _avant!.tournee;
    montre = _avant!.montre;
    _avant = null;
  });

  /// L'endroit a montrer, et le bout qu'il est.
  (Borne, Bout) get aMontrer =>
      switch (montre ?? (marque ? Bout.fin : Bout.debut)) {
        Bout.fin when passage.complet => (passage.fin!, Bout.fin),
        _ => (passage.debut, Bout.debut),
      };

  /// La page a ouvrir ; `null` tant qu'on ne la connait pas.
  int? pageOuverte() {
    final (Borne b, Bout bout) = aMontrer;
    final int? page = tournee ?? pageDe(b, bout) ?? derniere;
    if (page != null) derniere = page;
    return page;
  }

  /// Le passage change sous le doigt, au clavier, au lecteur d'ecran.
  void changer(Passage nouveau, Bout bout) {
    passage = nouveau;
    montrer(bout);
  }

  /// Ouvre la page de [bout] : celle qu'on voit, le plus souvent.
  void montrer(Bout bout) => setState(() {
    montre = bout;
    tournee = toutPres(aMontrer.$1);
  });

  /// Ouvre [page].
  void aller(int page) => setState(() => tournee = page);

  /// La page de [b] quand c'est la page montree ou l'une de ses voisines, deja
  /// lues ; `null` : elle est plus loin.
  int? toutPres(Borne b) {
    final int? ici = derniere;
    if (ici == null) return null;
    for (final int? page in <int?>[ici, avant(ici), apres(ici)]) {
      if (page != null && (endroitsDe(page)?.contains(b) ?? false)) return page;
    }
    return null;
  }

  /// La page d'a cote de [page], quand [bout] peut y aller : elle est deja lue,
  /// et l'autre bout n'est pas entre les deux. Une page sans rien a marquer se
  /// passe.
  PageAuBord? auBord(int page, Bout bout, int sens) {
    int? autre = page;
    do {
      autre = sens > 0 ? apres(autre!) : avant(autre!);
      if (autre == null) return null;
      final List<Borne>? endroits = endroitsDe(autre);
      if (endroits == null) return null;
      if (endroits.isEmpty) continue;
      final Borne la = sens > 0 ? endroits.first : endroits.last;
      final Passage p = suite.glisser(passage, bout, la);
      if ((bout == Bout.debut ? p.debut : p.fin) != la) return null;
      final int choisie = autre;
      return (
        nom: nomDe(choisie),
        tourner: () => setState(() {
          tournee = choisie;
          passage = p;
        }),
      );
    } while (true);
  }

  /// Le geste de chaque fleche ; `null` : pas de page de ce cote. On lit : les
  /// pages de la lecon, pas les autres.
  ({VoidCallback? suivante, VoidCallback? precedente}) fleches(int? page) {
    if (page == null) return (suivante: null, precedente: null);
    final int? premiere = marque ? null : pageDe(passage.debut, Bout.debut);
    final int? fin = marque
        ? null
        : pageDe(passage.fin ?? passage.debut, Bout.fin);
    final int? la = fin != null && page >= fin ? null : apres(page);
    final int? ici = premiere != null && page <= premiere ? null : avant(page);
    return (
      suivante: la == null ? null : () => aller(la),
      precedente: ici == null ? null : () => aller(ici),
    );
  }

  /// L'eleve a lu ailleurs : le passage recommence en [debut], dans l'[edition]
  /// du livre ouvert, et il ne reste qu'a toucher la fin.
  void recommencer(Borne debut, {int? page, int? edition}) => setState(() {
    passage = Passage(support: passage.support, edition: edition, debut: debut);
    tournee = page;
    montre = Bout.debut;
  });
}
