// GESTION-ELEVES, V1-E-BARRE-INSCRIPTIONS : les deux operations groupees de la
// page Inscriptions, rendues comme une page (jamais une feuille du bas) :
// placer plusieurs eleves (`placer_plusieurs`, succes partiel ligne par ligne)
// et ecrire un e-mail a plusieurs familles (un envoi par famille, dit ligne par
// ligne : le serveur n'a pas d'envoi groupe).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/admission/port_admissions_direction.dart';
import '../../core/gestion_eleves/port_arrivees.dart';
import '../../core/gestion_eleves/port_placement.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/champ_etiquete.dart';
import 'libelles_inscriptions.dart';
import 'selecteur_classes.dart';

/// Placer plusieurs eleves : chacun a sa classe conseillee la mieux notee,
/// modifiable ; un refus sur une ligne ne bloque pas les autres.
class PanneauPlacerGroupe extends ConsumerStatefulWidget {
  /// Cree le panneau pour les [demandes] retenues.
  const PanneauPlacerGroupe({
    required this.demandes,
    required this.onFait,
    super.key,
  });

  /// Les demandes retenues dans la liste.
  final List<LigneArrivee> demandes;

  /// Appele une fois le resultat lu : la phrase a dire sur la liste.
  final ValueChanged<String> onFait;

  /// La cle du bouton « Placer » (tests).
  static const ValueKey<String> clePlacer = ValueKey<String>('groupe-placer');

  @override
  ConsumerState<PanneauPlacerGroupe> createState() => _EtatPlacerGroupe();
}

class _EtatPlacerGroupe extends ConsumerState<PanneauPlacerGroupe> {
  final Map<String, String?> _choix = <String, String?>{};
  ResultatPlacements? _resultat;
  bool _envoi = false;
  String? _erreur;
  String _cle = const Uuid().v4();
  String _signature = '';

  List<({ApprenantArrivee apprenant, LigneArrivee demande})> get _sujets =>
      <({ApprenantArrivee apprenant, LigneArrivee demande})>[
        for (final LigneArrivee d in widget.demandes)
          for (final ApprenantArrivee a in d.aPlacer)
            (apprenant: a, demande: d),
      ];

  String _prenomDe(String? eleve) {
    for (final s in _sujets) {
      if (s.apprenant.eleveId == eleve) return s.apprenant.detail.prenom;
    }
    return '';
  }

  Future<void> _placer() async {
    final List<PlacementEleve> lignes = <PlacementEleve>[
      for (final MapEntry<String, String?> e in _choix.entries)
        if (e.value != null) PlacementEleve(eleve: e.key, classe: e.value!),
    ];
    if (lignes.isEmpty) {
      setState(() => _erreur = t.ge.placement.rienAChoisir);
      return;
    }
    if (ref.read(horsLigneProvider).value ?? false) {
      setState(() => _erreur = t.admissions.horsLigne);
      return;
    }
    // La meme intention garde sa cle ; un autre choix en prend une autre.
    final String signature = lignes
        .map((PlacementEleve p) => '${p.eleve}:${p.classe}')
        .join('|');
    if (signature != _signature) {
      _signature = signature;
      _cle = const Uuid().v4();
    }
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    try {
      final List<LignePlacement> toutes = <LignePlacement>[];
      int places = 0;
      int refuses = 0;
      bool ok = false;
      for (int i = 0; i < lignes.length; i += 50) {
        final ResultatPlacements r = await ref
            .read(portPlacementProvider)
            .placerPlusieurs(
              lignes.sublist(
                i,
                i + 50 > lignes.length ? lignes.length : i + 50,
              ),
              motif: t.ge.inscriptions.gestes.motifPlacer,
              cle: i == 0 ? _cle : const Uuid().v4(),
            );
        toutes.addAll(r.lignes);
        places += r.places;
        refuses += r.refuses;
        ok = ok || r.ok;
      }
      final ResultatPlacements tout = ResultatPlacements(
        ok: ok,
        code: refuses == 0
            ? 'fait'
            : (places == 0 ? 'aucun_place' : 'fait_partiel'),
        lignes: toutes,
        places: places,
        refuses: refuses,
      );
      if (!mounted) return;
      if (tout.code == 'fait') {
        widget.onFait(phraseCode('fait'));
        return;
      }
      setState(() => _resultat = tout);
    } on Object catch (e) {
      if (mounted) setState(() => _erreur = phraseEchec(e));
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final ResultatPlacements? resultat = _resultat;
    if (resultat != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            phraseCode(resultat.code, <String, Object?>{
              'places': resultat.places,
              'refuses': resultat.refuses,
            }),
            key: const ValueKey<String>('groupe-resultat'),
            style: textes.titleMedium,
          ),
          Ecart.vLg,
          for (final LignePlacement l in resultat.lignes) ...<Widget>[
            Text(
              l.ok
                  ? '${_prenomDe(l.eleve)}\u00a0: ${phraseCode('fait')}'
                  : '${_prenomDe(l.eleve)} : ${t.ge.placement.resultatRefus(phrase: phraseCode(l.code))}',
              style: l.ok
                  ? textes.bodyMedium
                  : palette.inkAlert.applyTo(
                      textes.bodyMedium ?? const TextStyle(),
                    ),
            ),
            Ecart.vSm,
          ],
          Ecart.vLg,
          ActionPrincipale(
            key: const ValueKey<String>('groupe-terminer'),
            libelle: t.commun.fermer,
            niveau: NiveauAction.secondaire,
            pleineLargeur: false,
            onPress: () => widget.onFait(
              phraseCode(resultat.code, <String, Object?>{
                'places': resultat.places,
                'refuses': resultat.refuses,
              }),
            ),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(t.ge.placement.contexteGroupe, style: textes.bodyMedium),
        Ecart.vXl,
        PileSelecteurs(
          sujets: <SujetAPlacer>[
            for (final s in _sujets)
              SujetAPlacer(
                cle: s.apprenant.eleveId!,
                prenom: s.apprenant.detail.prenom,
                eleveId: s.apprenant.eleveId,
                enfant: s.apprenant.enfant,
                photo: s.apprenant.photo,
              ),
          ],
          preselection: true,
          onChange: (String cle, String? classe) =>
              setState(() => _choix[cle] = classe),
        ),
        Ecart.vXl,
        if (_erreur != null) ...<Widget>[
          Semantics(
            liveRegion: true,
            child: Text(
              _erreur!,
              key: const ValueKey<String>('groupe-erreur'),
              style: palette.inkAlert.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          ),
          Ecart.vMd,
        ],
        ActionPrincipale(
          key: PanneauPlacerGroupe.clePlacer,
          libelle: t.ge.placement.confirmerPlacer,
          enCours: _envoi,
          pleineLargeur: false,
          onPress: _placer,
        ),
      ],
    );
  }
}

/// Une pile de selecteurs de classes, un par sujet, separes par 24.
class PileSelecteurs extends StatelessWidget {
  /// Cree la pile.
  const PileSelecteurs({
    required this.sujets,
    required this.onChange,
    this.preselection = false,
    super.key,
  });

  /// Ceux qu'on place.
  final List<SujetAPlacer> sujets;

  /// Vrai : la meilleure classe conforme est choisie d'avance.
  final bool preselection;

  /// Releve le choix d'un sujet.
  final void Function(String cle, String? classe) onChange;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppSpacing.xl,
    children: <Widget>[
      for (final SujetAPlacer s in sujets)
        SelecteurClasses(
          key: ValueKey<String>('sujet-${s.cle}'),
          sujet: s,
          preselection: preselection,
          onChange: (String? classe) => onChange(s.cle, classe),
        ),
    ],
  );
}

/// Ecrire un e-mail a plusieurs familles : le meme message, un envoi par
/// famille, le resultat dit ligne par ligne.
class PanneauEcrireGroupe extends ConsumerStatefulWidget {
  /// Cree le panneau pour les [demandes] retenues.
  const PanneauEcrireGroupe({
    required this.demandes,
    required this.onFait,
    super.key,
  });

  /// Les demandes retenues.
  final List<LigneArrivee> demandes;

  /// Appele une fois l'envoi fini : la phrase a dire sur la liste.
  final ValueChanged<String> onFait;

  /// La cle du bouton d'envoi (tests).
  static const ValueKey<String> cleEnvoyer = ValueKey<String>('groupe-ecrire');

  @override
  ConsumerState<PanneauEcrireGroupe> createState() => _EtatEcrireGroupe();
}

class _EtatEcrireGroupe extends ConsumerState<PanneauEcrireGroupe> {
  final TextEditingController _sujet = TextEditingController();
  final TextEditingController _message = TextEditingController();
  final Map<String, String> _cles = <String, String>{};
  bool _envoi = false;
  String? _erreur;
  List<({String nom, String? echec})>? _bilan;

  @override
  void dispose() {
    _sujet.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _envoyer() async {
    final String sujet = _sujet.text.trim();
    final String message = _message.text.trim();
    if (sujet.isEmpty || message.isEmpty) {
      setState(() => _erreur = t.admissions.manqueContact);
      return;
    }
    if (ref.read(horsLigneProvider).value ?? false) {
      setState(() => _erreur = t.admissions.horsLigne);
      return;
    }
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    final PortAdmissionsDirection port = ref.read(
      portAdmissionsDirectionProvider,
    );
    final List<({String nom, String? echec})> bilan =
        <({String nom, String? echec})>[];
    for (final LigneArrivee l in widget.demandes) {
      try {
        await port.contacter(
          l.aDemande(),
          sujet: sujet,
          message: message,
          cle: _cles.putIfAbsent(l.id, () => const Uuid().v4()),
        );
        bilan.add((nom: l.nom, echec: null));
      } on Object catch (e) {
        bilan.add((nom: l.nom, echec: phraseEchec(e)));
      }
    }
    if (!mounted) return;
    setState(() {
      _envoi = false;
      _bilan = bilan;
    });
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final e = t.ge.inscriptions.ecrire;
    final List<({String nom, String? echec})>? bilan = _bilan;
    if (bilan != null) {
      final int ko = bilan.where((b) => b.echec != null).length;
      final String phrase = e.groupeResultat(
        ok: '${bilan.length - ko}',
        ko: '$ko',
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            phrase,
            key: const ValueKey<String>('groupe-resultat'),
            style: textes.titleMedium,
          ),
          Ecart.vLg,
          for (final b in bilan) ...<Widget>[
            Text(
              b.echec == null ? b.nom : '${b.nom} : ${b.echec}',
              style: b.echec == null
                  ? textes.bodyMedium
                  : palette.inkAlert.applyTo(
                      textes.bodyMedium ?? const TextStyle(),
                    ),
            ),
            Ecart.vSm,
          ],
          Ecart.vLg,
          ActionPrincipale(
            key: const ValueKey<String>('groupe-terminer'),
            libelle: t.commun.fermer,
            niveau: NiveauAction.secondaire,
            pleineLargeur: false,
            onPress: () => widget.onFait(phrase),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(e.groupeContexte, style: textes.bodyMedium),
        Ecart.vLg,
        ChampEtiquete(
          libelle: e.sujet,
          controller: _sujet,
          onChanged: (String _) => setState(() => _erreur = null),
        ),
        Ecart.vMd,
        ChampEtiquete(
          libelle: e.message,
          controller: _message,
          maxLines: 6,
          onChanged: (String _) => setState(() => _erreur = null),
        ),
        Ecart.vXl,
        if (_erreur != null) ...<Widget>[
          Semantics(
            liveRegion: true,
            child: Text(
              _erreur!,
              key: const ValueKey<String>('groupe-erreur'),
              style: palette.inkAlert.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          ),
          Ecart.vMd,
        ],
        ActionPrincipale(
          key: PanneauEcrireGroupe.cleEnvoyer,
          libelle: e.envoyer,
          enCours: _envoi,
          pleineLargeur: false,
          onPress: _envoyer,
        ),
      ],
    );
  }
}
