part of 'suivi_studio_page.dart';

/// La raison d'une reprise : la personne la lit.
class _FeuilleRaison extends StatefulWidget {
  const _FeuilleRaison();

  @override
  State<_FeuilleRaison> createState() => _RaisonEtat();
}

class _RaisonEtat extends State<_FeuilleRaison> {
  final TextEditingController _raison = TextEditingController();
  bool _manque = false;

  void _envoyer() {
    final String raison = _raison.text.trim();
    if (raison.isEmpty) return setState(() => _manque = true);
    Navigator.of(context).pop(raison);
  }

  @override
  void dispose() {
    _raison.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      ZoneSaisie(
        libelle: t.studio.direction.raison,
        explication: t.studio.direction.raisonAide,
        controleur: _raison,
        minLignes: 3,
        onChanged: (String _) => setState(() => _manque = false),
      ),
      if (_manque) ...<Widget>[
        Ecart.vMd,
        LocalFeedback(
          message: t.studio.direction.raisonManque,
          nature: NatureAvis.echec,
        ),
      ],
      Ecart.vXl,
      ActionPrincipale(libelle: t.studio.direction.envoyer, onPress: _envoyer),
    ],
  );
}
