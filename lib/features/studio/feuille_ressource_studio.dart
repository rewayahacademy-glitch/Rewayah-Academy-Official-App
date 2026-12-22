part of 'suivi_studio_page.dart';

/// Ajouter une video, un document ou un lien.
class _FeuilleRessource extends ConsumerStatefulWidget {
  const _FeuilleRessource();

  @override
  ConsumerState<_FeuilleRessource> createState() => _RessourceEtat();
}

class _RessourceEtat extends ConsumerState<_FeuilleRessource> {
  final String _cle = const Uuid().v4();
  final TextEditingController _nom = TextEditingController();
  final TextEditingController _adresse = TextEditingController();
  final TextEditingController _utilite = TextEditingController();
  final TextEditingController _minutes = TextEditingController();
  NatureRessource _nature = NatureRessource.video;
  TravailStudio? _pour = TravailStudio.etudier;
  bool _envoi = false;
  String? _erreur;

  @override
  void dispose() {
    _nom.dispose();
    _adresse.dispose();
    _utilite.dispose();
    _minutes.dispose();
    super.dispose();
  }

  Future<void> _ajouter() async {
    final String nom = _nom.text.trim();
    final Uri? adresse = Uri.tryParse(_adresse.text.trim());
    if (nom.isEmpty ||
        nom.length > 80 ||
        adresse == null ||
        !adresse.isScheme('https') ||
        adresse.host.isEmpty) {
      setState(() => _erreur = t.studio.ajout.refus);
      return;
    }
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    try {
      await ref
          .read(portStudioProvider)!
          .ajouterRessource(
            nature: _nature,
            titre: nom,
            adresse: adresse.toString(),
            cle: _cle,
            travail: _pour,
            utilite: _utilite.text.trim().isEmpty ? null : _utilite.text.trim(),
            minutes: int.tryParse(_minutes.text.trim()),
          );
      if (mounted) Navigator.of(context).pop(true);
    } on RefusStudio {
      if (mounted) {
        setState(() {
          _envoi = false;
          _erreur = t.studio.ajout.refus;
        });
      }
    } on Object {
      if (mounted) {
        setState(() {
          _envoi = false;
          _erreur = t.studio.ajout.echec;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = t.studio.ajout;
    final n = t.studio.aides;
    final TextTheme textes = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(a.nature, style: textes.titleSmall),
        Ecart.vSm,
        ControleSegmente<NatureRessource>(
          segments: <Segment<NatureRessource>>[
            Segment<NatureRessource>(
              valeur: NatureRessource.video,
              libelle: n.video,
            ),
            Segment<NatureRessource>(
              valeur: NatureRessource.document,
              libelle: n.document,
            ),
            Segment<NatureRessource>(
              valeur: NatureRessource.lien,
              libelle: n.lien,
            ),
          ],
          valeur: _nature,
          onChange: (NatureRessource v) => setState(() => _nature = v),
        ),
        Ecart.vLg,
        Text(a.pour, style: textes.titleSmall),
        Ecart.vSm,
        ChoiceCardGroup(
          autoriserSaisieLibre: false,
          compacte: true,
          valeurInitiale: ReponseChoix(
            valeurs: <String>{TravailStudio.etudier.name},
          ),
          options: <OptionChoix>[
            OptionChoix(
              valeur: TravailStudio.etudier.name,
              libelle: n.pourEtudier,
            ),
            OptionChoix(
              valeur: TravailStudio.planifier.name,
              libelle: n.pourPlanifier,
            ),
            OptionChoix(valeur: 'tous', libelle: n.pourTous),
          ],
          onChange: (ReponseChoix v) => setState(
            () => _pour = v.valeurs.isEmpty
                ? null
                : TravailStudio.de(v.valeurs.first),
          ),
        ),
        Ecart.vLg,
        ChampEtiquete(libelle: a.nom, controller: _nom, obligatoire: true),
        Ecart.vLg,
        ChampEtiquete(
          libelle: a.adresse,
          controller: _adresse,
          aide: a.adresseAide,
          obligatoire: true,
          keyboardType: TextInputType.url,
          autocorrection: false,
          directionTexte: TextDirection.ltr,
        ),
        Ecart.vLg,
        ChampEtiquete(libelle: a.utilite, controller: _utilite),
        Ecart.vLg,
        ChampEtiquete(
          libelle: a.minutes,
          controller: _minutes,
          keyboardType: TextInputType.number,
        ),
        if (_erreur case final String phrase) ...<Widget>[
          Ecart.vMd,
          LocalFeedback(message: phrase, nature: NatureAvis.echec),
        ],
        Ecart.vXl,
        ActionPrincipale(
          libelle: a.enregistrer,
          enCours: _envoi,
          onPress: () => unawaited(_ajouter()),
        ),
      ],
    );
  }
}
