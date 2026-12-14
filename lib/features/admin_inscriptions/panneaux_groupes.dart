// GESTION-ELEVES, V1-E-BARRE-INSCRIPTIONS : les deux operations groupees de la
// page Inscriptions, rendues comme une page (jamais une feuille du bas) :
// placer plusieurs eleves (`placer_plusieurs`, succes partiel ligne par ligne)
// et ecrire un e-mail a plusieurs familles (un envoi par famille, dit ligne par
// ligne : le serveur n'a pas d'envoi groupe).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/gestion_eleves/port_arrivees.dart';
import '../../core/gestion_eleves/port_placement.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/local_feedback.dart' show NatureAvis, RetourAvis;
import 'libelles_inscriptions.dart';
import 'selecteur_classes.dart';

/// Placer plusieurs eleves : chacun a sa classe conseillee la mieux notee,
/// modifiable ; un refus sur une ligne ne bloque pas les autres.
class PanneauPlacerGroupe extends ConsumerStatefulWidget {
  /// Cree le panneau pour les [demandes] retenues.
  const PanneauPlacerGroupe({
    required this.demandes,
    required this.onFait,
    this.onEcrit,
    super.key,
  });

  /// Les demandes retenues dans la liste.
  final List<LigneArrivee> demandes;

  /// Appele une fois le resultat lu : la phrase a dire sur la liste et sa
  /// nature (un refus, meme partiel, n'est jamais une reussite).
  final ValueChanged<RetourAvis> onFait;

  /// Appele quand un resultat est montre avec au moins un eleve place : le
  /// serveur a deja ecrit, la liste qui porte le panneau est perimee meme si
  /// l'on revient sans « Fermer ».
  final VoidCallback? onEcrit;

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

  /// La raison de l'arret d'un paquet apres le premier, sous le resultat.
  String? _arret;

  /// LOT 4 quater : les eleves que l'arret a laisses sans envoi (le paquet
  /// arrete et ceux d'apres). Ils ne sont ni places ni refuses : le bilan les
  /// compte a part et les nomme, un par ligne.
  List<PlacementEleve> _nonEnvoyes = const <PlacementEleve>[];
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
    // L'ordre de la page, jamais celui ou chaque choix est arrive : les
    // lignes du resultat suivent les eleves tels qu'ils sont montres.
    final Set<String> vus = <String>{};
    final List<PlacementEleve> lignes = <PlacementEleve>[
      for (final s in _sujets)
        if (_choix[s.apprenant.eleveId] case final String classe)
          if (vus.add(s.apprenant.eleveId!))
            PlacementEleve(eleve: s.apprenant.eleveId!, classe: classe),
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
      // La raison de l'arret d'un paquet apres le premier : ce qui est deja
      // ecrit reste dit, ligne par ligne.
      String? arret;
      List<PlacementEleve> nonEnvoyes = const <PlacementEleve>[];
      for (int i = 0; i < lignes.length; i += 50) {
        final ResultatPlacements r;
        try {
          r = await ref
              .read(portPlacementProvider)
              .placerPlusieurs(
                lignes.sublist(
                  i,
                  i + 50 > lignes.length ? lignes.length : i + 50,
                ),
                motif: t.ge.inscriptions.gestes.motifPlacer,
                cle: i == 0 ? _cle : const Uuid().v4(),
              );
        } on Object catch (e) {
          // Le premier paquet : rien n'est ecrit, l'erreur seule.
          if (i == 0) rethrow;
          arret = phraseEchec(e);
          nonEnvoyes = lignes.sublist(i);
          break;
        }
        // Un refus du geste entier (cle deja utilisee, motif, valeur) rend
        // une reponse sans aucune ligne : c'est une erreur, jamais « C'est
        // fait. ». Au premier paquet, la phrase du code le dit et rien
        // d'autre ne part ; apres, les paquets deja ecrits restent dits.
        if (!r.ok && r.places == 0 && r.refuses == 0) {
          if (i == 0) {
            if (mounted) setState(() => _erreur = phraseCode(r.code));
            return;
          }
          arret = phraseCode(r.code);
          nonEnvoyes = lignes.sublist(i);
          break;
        }
        toutes.addAll(r.lignes);
        places += r.places;
        refuses += r.refuses;
        ok = ok || r.ok;
      }
      final ResultatPlacements tout = ResultatPlacements(
        ok: ok,
        code: refuses == 0 && arret == null
            ? 'fait'
            // Aucune demande n'est acceptee ici : le partiel a sa phrase.
            : (places == 0 ? 'aucun_place' : 'fait_partiel_groupe'),
        lignes: toutes,
        places: places,
        refuses: refuses,
      );
      if (!mounted) return;
      if (tout.code == 'fait') {
        widget.onFait((
          message: phraseCode('fait'),
          nature: NatureAvis.reussite,
        ));
        return;
      }
      setState(() {
        _resultat = tout;
        _arret = arret;
        _nonEnvoyes = nonEnvoyes;
      });
      if (places > 0) widget.onEcrit?.call();
    } on Object catch (e) {
      if (mounted) setState(() => _erreur = phraseEchec(e));
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  /// LOT 4 quater (CLAUDE.md regle 4) : la phrase du bilan dit exactement ce
  /// qui s'est passe. Apres un arret, les eleves non envoyes sont comptes a
  /// part : jamais « Refuses : 0 » quand des eleves n'ont pas ete traites.
  String _bilan(ResultatPlacements resultat) {
    final int restants = _nonEnvoyes.length;
    if (_arret == null || restants == 0) {
      return phraseCode(resultat.code, <String, Object?>{
        'places': resultat.places,
        'refuses': resultat.refuses,
      });
    }
    return resultat.refuses == 0
        ? t.ge.placement.bilanArret(restants: restants, places: resultat.places)
        : t.ge.placement.bilanArretRefus(
            restants: restants,
            places: resultat.places,
            refuses: resultat.refuses,
          );
  }

  /// La raison de l'arret, nommee comme telle.
  String? get _raisonArret => switch (_arret) {
    final String arret => t.ge.placement.raisonArret(phrase: arret),
    null => null,
  };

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
            _bilan(resultat),
            key: const ValueKey<String>('groupe-resultat'),
            style: textes.titleMedium,
          ),
          if (_raisonArret case final String arret) ...<Widget>[
            Ecart.vSm,
            Text(
              arret,
              key: const ValueKey<String>('groupe-arret'),
              style: palette.inkAlert.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          ],
          Ecart.vLg,
          for (final LignePlacement l in resultat.lignes) ...<Widget>[
            Text(
              l.ok
                  ? '${_prenomDe(l.eleve)}\u00a0: ${phraseCode('fait')}'
                  : '${_prenomDe(l.eleve)}\u00a0: ${t.ge.placement.resultatRefus(phrase: phraseCode(l.code))}',
              style: l.ok
                  ? textes.bodyMedium
                  : palette.inkAlert.applyTo(
                      textes.bodyMedium ?? const TextStyle(),
                    ),
            ),
            Ecart.vSm,
          ],
          // LOT 4 quater : ceux que l'arret n'a pas envoyes, nommes un par
          // un apres les lignes traitees.
          for (final PlacementEleve p in _nonEnvoyes) ...<Widget>[
            Text(
              '${_prenomDe(p.eleve)}\u00a0: ${t.ge.placement.resultatPasEnvoye}',
              key: ValueKey<String>('groupe-pas-envoye-${p.eleve}'),
              style: palette.inkAlert.applyTo(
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
            // `aucun_place` comme `fait_partiel` portent des refus : un
            // echec, qui reste jusqu'a sa fermeture, jamais une coche.
            onPress: () => widget.onFait((
              message: <String>[_bilan(resultat), ?_raisonArret].join(' '),
              nature: resultat.refuses == 0 && _arret == null
                  ? NatureAvis.reussite
                  : NatureAvis.echec,
            )),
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
