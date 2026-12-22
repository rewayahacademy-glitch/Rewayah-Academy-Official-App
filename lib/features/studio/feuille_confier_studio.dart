part of 'suivi_studio_page.dart';

/// Confier une mission en trois choix : a qui, pour quoi faire, combien. Pour
/// une [personne] deja en mission, seulement combien.
class _FeuilleConfier extends ConsumerStatefulWidget {
  const _FeuilleConfier({this.personne});

  final PersonneStudio? personne;

  @override
  ConsumerState<_FeuilleConfier> createState() => _ConfierEtat();
}

class _ConfierEtat extends ConsumerState<_FeuilleConfier> {
  /// La meme cle tant que la feuille est ouverte : rejouer ne double rien.
  final String _cle = const Uuid().v4();

  late ({String id, String nom})? _qui = switch (widget.personne) {
    final PersonneStudio p => (id: p.profilId, nom: p.nom),
    null => null,
  };
  late TravailStudio _quoi = widget.personne?.travail ?? TravailStudio.etudier;
  late int _jour = widget.personne?.objectif?.jour ?? 5;
  late int _semaine = widget.personne?.objectif?.semaine ?? 20;
  bool _envoi = false;
  String? _erreur;

  Future<void> _confier() async {
    final ({String id, String nom})? qui = _qui;
    if (qui == null) {
      setState(() => _erreur = t.studio.confier.manque);
      return;
    }
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    try {
      await ref
          .read(portStudioProvider)!
          .confier(
            qui.id,
            travail: _quoi,
            objectif: ObjectifStudio(jour: _jour, semaine: _semaine),
            cle: _cle,
          );
      if (!mounted) return;
      Navigator.of(context).pop(
        widget.personne == null
            ? t.studio.confier.fait(nom: qui.nom)
            : t.studio.confier.regle(nom: qui.nom),
      );
    } on Object {
      if (!mounted) return;
      setState(() {
        _envoi = false;
        _erreur = t.studio.confier.echec;
      });
    }
  }

  Widget _question(String texte) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    child: Semantics(
      header: true,
      child: Text(texte, style: Theme.of(context).textTheme.titleMedium),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final c = t.studio.confier;
    final ({String id, String nom})? qui = _qui;
    final AsyncValue<List<({String id, String nom})>> personnes =
        widget.personne != null
        ? const AsyncData<List<({String id, String nom})>>(
            <({String id, String nom})>[],
          )
        : ref.watch(personnesStudioProvider);
    if (personnes.isLoading) return const Skeleton(hauteur: 260);
    final List<({String id, String nom})> liste =
        personnes.value ?? const <({String id, String nom})>[];
    if (widget.personne == null && liste.isEmpty) {
      return personnes.hasError
          ? LocalFeedback(message: c.echec, nature: NatureAvis.echec)
          : Text(c.personne);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (widget.personne == null) ...<Widget>[
          _question(c.qui),
          ChoiceCardGroup(
            autoriserSaisieLibre: false,
            compacte: true,
            options: <OptionChoix>[
              for (final ({String id, String nom}) p in liste)
                OptionChoix(valeur: p.id, libelle: p.nom),
            ],
            onChange: (ReponseChoix v) => setState(() {
              _erreur = null;
              _qui = v.valeurs.isEmpty
                  ? null
                  : liste.firstWhere(
                      (({String id, String nom}) p) => p.id == v.valeurs.first,
                    );
            }),
          ),
          Ecart.vSm,
          TexteDiscret(c.cote),
          Ecart.vXxl,
          _question(c.quoi),
          ChoiceCardGroup(
            autoriserSaisieLibre: false,
            compacte: true,
            valeurInitiale: ReponseChoix(valeurs: <String>{_quoi.name}),
            options: <OptionChoix>[
              OptionChoix(
                valeur: TravailStudio.etudier.name,
                libelle: c.etudier,
                description: c.etudierDetail,
              ),
              OptionChoix(
                valeur: TravailStudio.planifier.name,
                libelle: c.planifier,
                description: c.planifierDetail,
              ),
            ],
            onChange: (ReponseChoix v) => setState(() {
              _quoi = v.valeurs.isEmpty
                  ? _quoi
                  : TravailStudio.de(v.valeurs.first) ?? _quoi;
            }),
          ),
          Ecart.vXxl,
          _question(c.combien),
        ],
        ChoixNombre(
          libelle: c.jour,
          valeur: _jour,
          min: 1,
          max: 30,
          libelleMoins: c.moins,
          libellePlus: c.plus,
          onChange: (int v) => setState(() {
            _jour = v;
            if (_semaine < v) _semaine = v;
          }),
        ),
        Ecart.vMd,
        ChoixNombre(
          libelle: c.semaine,
          valeur: _semaine,
          min: _jour,
          max: 150,
          libelleMoins: c.moins,
          libellePlus: c.plus,
          onChange: (int v) => setState(() => _semaine = v),
        ),
        if (qui != null) ...<Widget>[
          Ecart.vXl,
          Text(
            _quoi == TravailStudio.etudier
                ? c.resumeEtudier(nom: qui.nom, jour: _jour, semaine: _semaine)
                : c.resumePlanifier(
                    nom: qui.nom,
                    jour: _jour,
                    semaine: _semaine,
                  ),
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ],
        if (_erreur case final String phrase) ...<Widget>[
          Ecart.vMd,
          LocalFeedback(message: phrase, nature: NatureAvis.echec),
        ],
        Ecart.vXl,
        ActionPrincipale(
          libelle: widget.personne == null ? c.bouton : c.boutonRegler,
          enCours: _envoi,
          onPress: () => unawaited(_confier()),
        ),
      ],
    );
  }
}
