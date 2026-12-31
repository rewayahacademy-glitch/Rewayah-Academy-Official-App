// Le cadre d'une page vivante, sans navigateur : il retient ce qu'on lui
// demande et rend les mots de la page.
import 'package:flutter/widgets.dart';
import 'package:rewayah_academy/core/pages_vivantes/cadre_page_vivante.dart';

/// Un cadre de memoire.
class FauxCadrePageVivante implements CadrePageVivante {
  /// Les pages demandees, dans l'ordre ; une reconstruction de l'ecran n'en est
  /// pas une nouvelle.
  final List<Uri> pages = <Uri>[];

  /// Le nom dit au lecteur d'ecran.
  String? titre;

  /// Dit un mot de la page.
  late ValueChanged<MotPageVivante> dire;

  /// La page ne peut pas s'ouvrir.
  late VoidCallback manquer;

  @override
  Widget ouvrir({
    required Uri page,
    required String titre,
    required ValueChanged<MotPageVivante> surMot,
    required VoidCallback surAbsente,
  }) {
    this.titre = titre;
    dire = surMot;
    manquer = surAbsente;
    return _Vue(page: page, surOuverture: pages.add);
  }
}

class _Vue extends StatefulWidget {
  const _Vue({required this.page, required this.surOuverture});

  final Uri page;
  final ValueChanged<Uri> surOuverture;

  @override
  State<_Vue> createState() => _VueEtat();
}

class _VueEtat extends State<_Vue> {
  @override
  void initState() {
    super.initState();
    widget.surOuverture(widget.page);
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}
