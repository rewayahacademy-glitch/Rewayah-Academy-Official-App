import 'package:flutter/widgets.dart';

/// Pendant la lecture du Coran en Mode Accessibilite, la barre du bas de
/// `NavShell` s'efface avec les commandes de [CommandesMasquables] et revient a
/// la meme touche.
///
/// `NavShell` pose ce controleur au-dessus de son contenu ; un descendant qui
/// le demande (`CommandesMasquables(effacerBarreBasse: true)`) y signale si ses
/// commandes sont visibles. Hors de `NavShell`, rien n'est pose et rien ne
/// change. Un widget de l'arbre, pas un fournisseur Riverpod : le lecteur du
/// Coran vit parfois dans un conteneur isole.
class ControleurBarreBasse extends ValueNotifier<bool> {
  /// Cree le controleur : la barre est visible.
  ControleurBarreBasse() : super(false);

  bool _libere = false;
  bool _commandes = false;
  int _feuilles = 0;

  /// Vrai : la barre du bas est effacee. Sans effet apres [dispose] (un
  /// signal differe peut arriver apres la fermeture de la coquille).
  void signaler({required bool effacee}) {
    _commandes = effacee;
    _maj();
  }

  /// La barre flotte sur la page ; une feuille du bas ouverte par la page monte
  /// depuis le bord de l'ecran, la ou est la barre. La barre s'efface donc tant
  /// que la feuille est ouverte. Rend la fonction qui la fait revenir (sans
  /// effet au second appel).
  VoidCallback effacerPourUneFeuille() {
    _feuilles++;
    _maj();
    bool rendue = false;
    return () {
      if (rendue) return;
      rendue = true;
      _feuilles--;
      _maj();
    };
  }

  void _maj() {
    if (!_libere) value = _commandes || _feuilles > 0;
  }

  @override
  void dispose() {
    _libere = true;
    super.dispose();
  }
}

/// Transmet le [ControleurBarreBasse] de `NavShell` a ses descendants.
class EffacementBarreBasse extends InheritedWidget {
  /// Pose le controleur.
  const EffacementBarreBasse({
    required this.controleur,
    required super.child,
    super.key,
  });

  /// Le controleur de la coquille.
  final ControleurBarreBasse controleur;

  /// Le controleur le plus proche, ou nul hors de `NavShell`.
  static ControleurBarreBasse? de(BuildContext context) =>
      context.getInheritedWidgetOfExactType<EffacementBarreBasse>()?.controleur;

  @override
  bool updateShouldNotify(EffacementBarreBasse oldWidget) =>
      controleur != oldWidget.controleur;
}

/// Un ecran qui prend tout le telephone (un livre ouvert, un jeu) : la barre du
/// bas s'efface tant qu'il est la, et revient quand il s'en va.
///
/// Il porte lui-meme sa fleche de retour, dans tous ses etats : c'est lui qui
/// efface la barre, jamais son adresse. Un ecran qui n'arrive pas a se charger
/// garde ainsi une sortie. Hors de `NavShell`, ou a cote d'une colonne, il n'y a
/// pas de barre : rien ne change.
class SansBarreBasse extends StatefulWidget {
  /// Efface la barre du bas tant que [child] est a l'ecran.
  const SansBarreBasse({required this.child, super.key});

  /// L'ecran.
  final Widget child;

  @override
  State<SansBarreBasse> createState() => _EtatSansBarreBasse();
}

class _EtatSansBarreBasse extends State<SansBarreBasse> {
  ControleurBarreBasse? _barre;
  VoidCallback? _rendre;

  @override
  void initState() {
    super.initState();
    _suivre();
  }

  // Le telephone tourne : la coquille change de forme, et sa barre est neuve.
  @override
  void activate() {
    super.activate();
    _suivre();
  }

  /// Apres la mise en page : la coquille, au-dessus, ne se reconstruit pas
  /// pendant qu'elle construit cet ecran.
  void _suivre() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    final ControleurBarreBasse? barre = EffacementBarreBasse.de(context);
    if (barre == _barre) return;
    _rendre?.call();
    _barre = barre;
    _rendre = barre?.effacerPourUneFeuille();
  });

  @override
  void dispose() {
    if (_rendre case final VoidCallback rendre) {
      WidgetsBinding.instance.addPostFrameCallback((_) => rendre());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
