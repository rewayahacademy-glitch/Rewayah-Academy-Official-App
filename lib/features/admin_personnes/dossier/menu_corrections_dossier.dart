// V1-E-ELEVES-FAMILLES-B : le menu « Corriger le compte » du dossier de
// l'eleve (CONTRAT-V1 §3.1, K1 a K5 ; DECISIONS C5 : la correction des
// comptes est au super administrateur par defaut, deleguable).
//
// Chaque geste passe par la meme feuille, en trois temps : les champs du
// geste, puis ce qui va changer (`apercu_correction`, rien n'est ecrit), puis
// le motif et la confirmation. Le menu n'existe que pour qui a la capacite
// `comptes.corriger` ; le serveur reste la barriere.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/admin/fiche_eleve_direction.dart';
import '../../../core/gestion_eleves/capacites_direction.dart';
import '../../../core/gestion_eleves/modeles_eleves_familles.dart';
import '../../../core/gestion_eleves/port_corrections_comptes.dart';
import '../../../core/gestion_eleves/port_eleves.dart';
import '../../../core/gestion_eleves/reponse_geste.dart';
import '../../../core/i18n/isolat_bidi.dart' show isolerSens;
import '../../../core/i18n/strings.g.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/action_principale.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/widgets/bandeau_attention.dart';
import '../../../core/widgets/carte_lignes.dart';
import '../../../core/widgets/champ_etiquete.dart';
import '../../../core/widgets/controle_segmente.dart';
import '../../../core/widgets/menu_actions.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/status_pill.dart';
import 'feuille_confirmation.dart' show messageDeRefus;
import 'fournisseurs_dossier.dart';

/// Les textes d'un geste de correction (titre, phrase, cote de la personne).
({String titre, String phrase, String cote}) _textes(GesteCorrection g) {
  final k = t.ge.comptes.gestes;
  return switch (g) {
    GesteCorrection.changerEleveEnTuteur => (
      titre: k.k1.titre,
      phrase: k.k1.phrase,
      cote: k.k1.cote,
    ),
    GesteCorrection.retirerProfilEleve || GesteCorrection.retablirProfilEleve =>
      (titre: k.k2.titre, phrase: k.k2.phrase, cote: k.k2.cote),
    GesteCorrection.corrigerIdentite => (
      titre: k.k3.titre,
      phrase: k.k3.phrase,
      cote: k.k3.cote,
    ),
    GesteCorrection.ajouterEnfant => (
      titre: k.k4a.titre,
      phrase: k.k4a.phrase,
      cote: k.k4a.cote,
    ),
    GesteCorrection.rattacherEnfant => (
      titre: k.k4b.titre,
      phrase: k.k4b.phrase,
      cote: k.k4b.cote,
    ),
    GesteCorrection.changerType => (
      titre: k.k5.titre,
      phrase: k.k5.phrase,
      cote: k.k5.cote,
    ),
  };
}

/// Le menu « Corriger le compte » ; rien sans la capacite `comptes.corriger`.
class MenuCorrectionsDossier extends ConsumerWidget {
  /// Cree le menu.
  const MenuCorrectionsDossier({required this.fiche, super.key});

  /// La fiche de l'eleve.
  final FicheEleveDirection fiche;

  /// Le declencheur (tests).
  static const Key cle = ValueKey<String>('dossier-corriger');

  /// Une entree du menu, par le nom SQL du geste.
  static Key cleGeste(GesteCorrection g) =>
      ValueKey<String>('dossier-geste-${g.nomSql}');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final CapacitesDirection caps =
        ref.watch(capacitesDirectionProvider).value ??
        CapacitesDirection.aucune;
    if (!caps.a(CapaciteDirection.comptesCorriger)) {
      return const SizedBox.shrink();
    }
    final String? foyer =
        ref.watch(dossierEleveProvider(fiche.id)).value?.famille?.id ??
        fiche.foyerId;
    final bool adulte = fiche.tranche == 'adulte';
    final bool enfant = fiche.tranche == 'enfant';
    final List<GesteCorrection> gestes = <GesteCorrection>[
      GesteCorrection.corrigerIdentite,
      if (adulte) GesteCorrection.changerEleveEnTuteur,
      if (foyer != null) GesteCorrection.ajouterEnfant,
      if (enfant) GesteCorrection.rattacherEnfant,
      GesteCorrection.changerType,
      GesteCorrection.retirerProfilEleve,
    ];
    return MenuActions(
      key: cle,
      etiquette: true,
      libelle: t.ge.comptes.menu,
      actions: <EntreeAction>[
        for (final GesteCorrection g in gestes)
          EntreeAction(
            libelle: _textes(g).titre,
            destructif: g == GesteCorrection.retirerProfilEleve,
            onChoix: () => FeuilleCorrection.ouvrir(
              context,
              geste: g,
              fiche: fiche,
              foyerId: foyer,
            ),
          ),
      ],
    );
  }
}

enum _Etape { saisie, apercu, fait }

/// La feuille d'une correction : champs, apercu, motif, confirmation.
class FeuilleCorrection extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleCorrection({
    required this.geste,
    required this.fiche,
    required this.foyerId,
    super.key,
  });

  /// Le geste.
  final GesteCorrection geste;

  /// La fiche de l'eleve.
  final FicheEleveDirection fiche;

  /// Le foyer de l'eleve, quand il est connu.
  final String? foyerId;

  /// Le bouton qui passe a l'apercu.
  static const Key cleContinuer = ValueKey<String>('correction-continuer');

  /// Le bouton de confirmation.
  static const Key cleConfirmer = ValueKey<String>('correction-confirmer');

  /// Le champ du motif.
  static const Key cleMotif = ValueKey<String>('correction-motif');

  /// L'apercu (tests).
  static const Key cleApercu = ValueKey<String>('correction-apercu');

  /// La phrase « correction faite ».
  static const Key cleFait = ValueKey<String>('correction-fait');

  /// L'erreur.
  static const Key cleErreur = ValueKey<String>('correction-erreur');

  /// Ouvre la feuille.
  static Future<void> ouvrir(
    BuildContext context, {
    required GesteCorrection geste,
    required FicheEleveDirection fiche,
    required String? foyerId,
  }) => AppBottomSheet.ouvrir<void>(
    context,
    titre: _textes(geste).titre,
    libelleFermer: t.ge.comptes.etapes.fermer,
    constructeur: (BuildContext _) =>
        FeuilleCorrection(geste: geste, fiche: fiche, foyerId: foyerId),
  );

  @override
  ConsumerState<FeuilleCorrection> createState() => _EtatCorrection();
}

class _EtatCorrection extends ConsumerState<FeuilleCorrection> {
  final TextEditingController _prenom = TextEditingController();
  final TextEditingController _nom = TextEditingController();
  final TextEditingController _annee = TextEditingController();
  final TextEditingController _preuve = TextEditingController();
  final TextEditingController _motif = TextEditingController();
  final TextEditingController _recherche = TextEditingController();

  /// Une cle par intention, creee a l'ouverture de la feuille (§4.1).
  final String _cle = const Uuid().v4();
  _Etape _etape = _Etape.saisie;
  String? _genre;
  TypeEleve _type = TypeEleve.mineur;
  LigneFamille? _famille;
  List<LigneFamille>? _resultats;
  bool _rechercheEnCours = false;
  bool _rechercheEchec = false;
  Future<ApercuCorrection>? _apercu;
  bool _envoi = false;
  String? _erreur;
  ReponseGeste? _reponse;

  GesteCorrection get _g => widget.geste;
  FicheEleveDirection get _f => widget.fiche;

  @override
  void dispose() {
    for (final TextEditingController c in <TextEditingController>[
      _prenom,
      _nom,
      _annee,
      _preuve,
      _motif,
      _recherche,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  int? get _anneeSaisie => int.tryParse(_annee.text.trim());

  /// Les parametres de l'apercu : les noms du contrat, sans `p_`.
  Map<String, Object?> _parametres() => switch (_g) {
    GesteCorrection.corrigerIdentite => <String, Object?>{
      if (_prenom.text.trim().isNotEmpty) 'prenom': _prenom.text.trim(),
      if (_nom.text.trim().isNotEmpty) 'nom': _nom.text.trim(),
      'genre': ?_genre,
      'annee_naissance': ?_anneeSaisie,
    },
    GesteCorrection.ajouterEnfant => <String, Object?>{
      'foyer': widget.foyerId,
      'prenom': _prenom.text.trim(),
      if (_nom.text.trim().isNotEmpty) 'nom': _nom.text.trim(),
      'genre': _genre,
      'annee_naissance': _anneeSaisie,
    },
    GesteCorrection.rattacherEnfant => <String, Object?>{'foyer': _famille?.id},
    GesteCorrection.changerType => <String, Object?>{
      'type': _type.valeurSql,
      'annee_naissance': ?_anneeSaisie,
      'preuve': _preuve.text.trim(),
    },
    _ => const <String, Object?>{},
  };

  /// Vrai si l'annee saisie est plausible ; une annee vide est permise
  /// quand [obligatoire] est faux.
  bool _anneeValide({required bool obligatoire}) {
    final String brut = _annee.text.trim();
    if (brut.isEmpty) return !obligatoire;
    final int? a = int.tryParse(brut);
    return a != null && a >= 1900 && a <= DateTime.now().year;
  }

  /// Le premier champ qui ne va pas, en une phrase ; nul si tout va.
  String? _verifier() {
    final k = t.ge.comptes.etapes;
    switch (_g) {
      case GesteCorrection.corrigerIdentite:
        final bool rien =
            _prenom.text.trim().isEmpty &&
            _nom.text.trim().isEmpty &&
            _genre == null &&
            _annee.text.trim().isEmpty;
        if (rien) {
          return phraseDuCode(t, 'rien_a_changer', const <String, Object?>{});
        }
        if (!_anneeValide(obligatoire: false)) {
          return phraseDuCode(
            t,
            'parametre_invalide',
            const <String, Object?>{},
          );
        }
      case GesteCorrection.ajouterEnfant:
        if (_prenom.text.trim().isEmpty ||
            _genre == null ||
            !_anneeValide(obligatoire: true)) {
          return phraseDuCode(
            t,
            'parametre_invalide',
            const <String, Object?>{},
          );
        }
        final int age = DateTime.now().year - _anneeSaisie!;
        if (age < 6 || age > 17) {
          return phraseDuCode(t, 'age_hors_bornes', const <String, Object?>{});
        }
      case GesteCorrection.rattacherEnfant:
        if (_famille == null) {
          return phraseDuCode(
            t,
            'parametre_invalide',
            const <String, Object?>{},
          );
        }
      case GesteCorrection.changerType:
        if (_preuve.text.trim().length < 3) return k.motifManque;
        // « obligatoire pour un adulte » (p_annee_naissance, migration COMPTES).
        if (!_anneeValide(obligatoire: _type == TypeEleve.autonome)) {
          return phraseDuCode(
            t,
            'parametre_invalide',
            const <String, Object?>{},
          );
        }
      default:
        break;
    }
    return null;
  }

  void _versApercu() {
    final String? e = _verifier();
    if (e != null) {
      setState(() => _erreur = e);
      return;
    }
    setState(() {
      _erreur = null;
      _etape = _Etape.apercu;
      // Pour K4 a, la lecture serveur prend le foyer a la place du profil
      // (`private.ge_comptes_verif_ajout(p_foyer, ...)`).
      _apercu = ref
          .read(portCorrectionsComptesProvider)
          .apercu(
            _g,
            _g == GesteCorrection.ajouterEnfant ? widget.foyerId! : _f.id,
            _parametres(),
          );
    });
  }

  Future<ReponseGeste> _appeler(String motif) {
    final PortCorrectionsComptes p = ref.read(portCorrectionsComptesProvider);
    return switch (_g) {
      GesteCorrection.changerEleveEnTuteur => p.changerEleveEnTuteur(
        _f.id,
        motif: motif,
        cle: _cle,
      ),
      GesteCorrection.retirerProfilEleve => p.retirerProfilEleve(
        _f.id,
        motif: motif,
        cle: _cle,
      ),
      GesteCorrection.retablirProfilEleve => p.retablirProfilEleve(
        _f.id,
        motif: motif,
        cle: _cle,
      ),
      GesteCorrection.corrigerIdentite => p.corrigerIdentite(
        _f.id,
        prenom: _prenom.text.trim().isEmpty ? null : _prenom.text.trim(),
        nom: _nom.text.trim().isEmpty ? null : _nom.text.trim(),
        genre: _genre,
        anneeNaissance: _anneeSaisie,
        motif: motif,
        cle: _cle,
      ),
      GesteCorrection.ajouterEnfant => p.ajouterEnfant(
        widget.foyerId!,
        prenom: _prenom.text.trim(),
        nom: _nom.text.trim().isEmpty ? null : _nom.text.trim(),
        genre: _genre!,
        anneeNaissance: _anneeSaisie!,
        motif: motif,
        cle: _cle,
      ),
      GesteCorrection.rattacherEnfant => p.rattacherEnfant(
        _f.id,
        _famille!.id,
        motif: motif,
        cle: _cle,
      ),
      GesteCorrection.changerType => p.changerType(
        _f.id,
        _type,
        anneeNaissance: _anneeSaisie,
        preuve: _preuve.text.trim(),
        motif: motif,
        cle: _cle,
      ),
    };
  }

  Future<void> _confirmer() async {
    final String motif = _motif.text.trim();
    if (motif.length < 3) {
      setState(() => _erreur = t.ge.comptes.etapes.motifManque);
      return;
    }
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    try {
      final ReponseGeste r = await _appeler(motif);
      ref
        ..invalidate(ficheEleveDirectionProvider(_f.id))
        ..invalidate(dossierEleveProvider(_f.id));
      if (widget.foyerId != null) {
        ref.invalidate(familleDossierProvider(widget.foyerId!));
      }
      if (mounted) {
        setState(() {
          _reponse = r;
          _etape = _Etape.fait;
        });
      }
    } on Object catch (e) {
      if (mounted) {
        setState(
          () => _erreur = e is GesteRefuse || e is CapaciteManquante
              ? (e is CapaciteManquante
                    ? t.ge.comptes.etapes.droitManquant
                    : messageDeRefus(e))
              : t.ge.comptes.etapes.nonConfirme,
        );
      }
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  Future<void> _chercher() async {
    final String q = _recherche.text.trim();
    if (q.length < 2) return;
    setState(() {
      _rechercheEnCours = true;
      _rechercheEchec = false;
    });
    try {
      final r = await ref
          .read(portFamillesProvider)
          .lister(VueFamilles.toutes, recherche: q, taille: 10);
      if (mounted) {
        setState(
          () => _resultats = <LigneFamille>[
            for (final LigneFamille f in r.lignes)
              if (f.id != widget.foyerId) f,
          ],
        );
      }
    } on Object {
      if (mounted) setState(() => _rechercheEchec = true);
    } finally {
      if (mounted) setState(() => _rechercheEnCours = false);
    }
  }

  Widget _champsGenre({required bool inchange}) {
    final k = t.ge.comptes.champs;
    return ControleSegmente<String?>(
      segments: <Segment<String?>>[
        if (inchange) Segment<String?>(valeur: null, libelle: k.inchange),
        Segment<String?>(valeur: 'female', libelle: k.femme),
        Segment<String?>(valeur: 'male', libelle: k.homme),
      ],
      valeur: _genre,
      onChange: (String? v) => setState(() {
        _genre = v;
        _erreur = null;
      }),
    );
  }

  List<Widget> _saisie(BuildContext context) {
    final k = t.ge.comptes.champs;
    final TextTheme textes = Theme.of(context).textTheme;
    void efface(String _) => setState(() => _erreur = null);
    final Widget champAnnee = ChampEtiquete(
      libelle: k.anneeNaissance,
      aide: k.anneeAide,
      controller: _annee,
      keyboardType: TextInputType.number,
      onChanged: efface,
    );
    return switch (_g) {
      GesteCorrection.corrigerIdentite => <Widget>[
        Text(k.laisserVide, style: textes.bodyMedium),
        Ecart.vLg,
        ChampEtiquete(
          libelle: k.prenom,
          controller: _prenom,
          onChanged: efface,
        ),
        Ecart.vMd,
        ChampEtiquete(libelle: k.nom, controller: _nom, onChanged: efface),
        Ecart.vMd,
        _champsGenre(inchange: true),
        Ecart.vMd,
        champAnnee,
      ],
      GesteCorrection.ajouterEnfant => <Widget>[
        ChampEtiquete(
          libelle: k.prenom,
          controller: _prenom,
          onChanged: efface,
        ),
        Ecart.vMd,
        ChampEtiquete(libelle: k.nom, controller: _nom, onChanged: efface),
        Ecart.vMd,
        _champsGenre(inchange: false),
        Ecart.vMd,
        champAnnee,
      ],
      GesteCorrection.rattacherEnfant => <Widget>[
        ChampEtiquete(
          libelle: k.rechercher,
          aide: k.rechercherAide,
          controller: _recherche,
          onChanged: efface,
          onSubmitted: (String _) => _chercher(),
        ),
        Ecart.vSm,
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: ActionPrincipale(
            libelle: k.rechercher,
            niveau: NiveauAction.secondaire,
            pleineLargeur: false,
            enCours: _rechercheEnCours,
            onPress: _chercher,
          ),
        ),
        Ecart.vMd,
        if (_famille case final LigneFamille f)
          Text(
            k.choisie(nom: isolerSens(f.nom)),
            key: const ValueKey<String>('correction-famille-choisie'),
            style: textes.titleSmall,
          )
        else if (_rechercheEchec)
          Text(k.familleErreur, style: textes.bodyMedium)
        else if (_resultats != null && _resultats!.isEmpty)
          Text(k.aucuneFamille, style: textes.bodyMedium)
        else if (_resultats != null)
          CarteLignes(
            lignes: <Widget>[
              for (final LigneFamille f in _resultats!)
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Wrap(
                    spacing: AppSpacing.lg,
                    runSpacing: AppSpacing.sm,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Text(
                        '${isolerSens(f.nom)} · ${f.titulairePrenom}',
                        style: textes.titleSmall,
                      ),
                      ActionPrincipale(
                        key: ValueKey<String>('correction-famille-${f.id}'),
                        libelle: k.choisir,
                        niveau: NiveauAction.secondaire,
                        pleineLargeur: false,
                        onPress: () => setState(() {
                          _famille = f;
                          _erreur = null;
                        }),
                      ),
                    ],
                  ),
                ),
            ],
          ),
      ],
      GesteCorrection.changerType => <Widget>[
        ControleSegmente<TypeEleve>(
          segments: <Segment<TypeEleve>>[
            Segment<TypeEleve>(valeur: TypeEleve.mineur, libelle: k.enfant),
            Segment<TypeEleve>(valeur: TypeEleve.autonome, libelle: k.adulte),
          ],
          valeur: _type,
          onChange: (TypeEleve v) => setState(() => _type = v),
        ),
        Ecart.vMd,
        champAnnee,
        Ecart.vMd,
        ChampEtiquete(
          libelle: k.preuve,
          aide: k.preuveAide,
          controller: _preuve,
          maxLines: 2,
          onChanged: efface,
        ),
      ],
      _ => <Widget>[],
    };
  }

  Widget _apercuVue(BuildContext context, ApercuCorrection a) {
    final k = t.ge.comptes.etapes;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    int? n(List<String> cles) {
      for (final String c in cles) {
        final Object? v = a.effets[c];
        if (v is num) return v.toInt();
      }
      return null;
    }

    final List<String> lignes = <String>[
      if (n(<String>['classesQuittees']) case final int c when c > 0)
        k.classesQuittees(n: c),
      if (n(<String>['facturesAnnulees']) case final int c when c > 0)
        k.facturesAnnulees(n: c),
      if (n(<String>['seancesAVenirQuittees']) case final int c when c > 0)
        k.seancesQuittees(n: c),
      if (n(<String>['pausesAnnulees']) case final int c when c > 0)
        k.pausesAnnulees(n: c),
      if (n(<String>['facturesFuturesFinancees']) case final int c when c > 0)
        k.facturesFinancees(n: c),
      if (a.effets['factureMoisCourant'] != null) k.factureMois,
    ];
    return Column(
      key: FeuilleCorrection.cleApercu,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          k.apercuTitre,
          style: palette.inkStrong.applyTo(
            textes.titleSmall ?? const TextStyle(),
          ),
        ),
        Ecart.vSm,
        if (lignes.isEmpty)
          Text(k.aucunEffet, style: textes.bodyMedium)
        else
          for (final String l in lignes)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Text(l, style: textes.bodyMedium),
            ),
        Ecart.vMd,
        Text(
          k.coteTitre,
          style: palette.inkStrong.applyTo(
            textes.titleSmall ?? const TextStyle(),
          ),
        ),
        Ecart.vXs,
        Text(_textes(_g).cote, style: textes.bodyMedium),
        if (a.blocage case final BlocageCorrection bl) ...<Widget>[
          Ecart.vMd,
          BandeauAttention(
            titre: k.blocageTitre,
            message: phraseDuCode(t, bl.code, bl.params),
            ton: TonEtat.alerte,
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final k = t.ge.comptes.etapes;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final Widget? erreur = _erreur == null
        ? null
        : Semantics(
            liveRegion: true,
            child: Text(
              _erreur!,
              key: FeuilleCorrection.cleErreur,
              style: palette.inkAlert.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          );
    if (_etape == _Etape.fait) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Semantics(
            liveRegion: true,
            child: Text(
              '${k.faitTitre}. ${phraseDuCode(t, _reponse?.code ?? 'fait', _reponse?.params ?? const <String, Object?>{})}',
              key: FeuilleCorrection.cleFait,
              style: textes.bodyMedium,
            ),
          ),
          Ecart.vXl,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ActionPrincipale(
              libelle: k.fermer,
              niveau: NiveauAction.secondaire,
              pleineLargeur: false,
              onPress: () => Navigator.of(context).pop(),
            ),
          ),
        ],
      );
    }
    if (_etape == _Etape.apercu) {
      return FutureBuilder<ApercuCorrection>(
        future: _apercu,
        builder: (BuildContext context, AsyncSnapshot<ApercuCorrection> s) {
          if (s.hasError) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(k.apercuErreur, style: textes.bodyMedium),
                Ecart.vLg,
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: ActionPrincipale(
                    libelle: k.retour,
                    niveau: NiveauAction.secondaire,
                    pleineLargeur: false,
                    onPress: () => setState(() => _etape = _Etape.saisie),
                  ),
                ),
              ],
            );
          }
          final ApercuCorrection? a = s.data;
          if (a == null) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(k.apercuChargement, style: textes.bodyMedium),
                Ecart.vMd,
                const Skeleton.texte(lignes: 3),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              _apercuVue(context, a),
              if (a.permis) ...<Widget>[
                Ecart.vLg,
                Text(
                  k.motifTitre,
                  style: palette.inkStrong.applyTo(
                    textes.titleSmall ?? const TextStyle(),
                  ),
                ),
                Ecart.vSm,
                ChampEtiquete(
                  cleChamp: FeuilleCorrection.cleMotif,
                  libelle: k.motifLibelle,
                  aide: k.motifAide,
                  controller: _motif,
                  maxLines: 2,
                  onChanged: (String _) => setState(() => _erreur = null),
                ),
              ],
              Ecart.vLg,
              ?erreur,
              if (erreur != null) Ecart.vMd,
              if (a.permis)
                ActionPrincipale(
                  key: FeuilleCorrection.cleConfirmer,
                  libelle: k.confirmer,
                  enCours: _envoi,
                  onPress: _confirmer,
                ),
              Ecart.vSm,
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: ActionPrincipale(
                  libelle: k.retour,
                  niveau: NiveauAction.tertiaire,
                  pleineLargeur: false,
                  onPress: () => setState(() {
                    _etape = _Etape.saisie;
                    _erreur = null;
                  }),
                ),
              ),
            ],
          );
        },
      );
    }
    final bool sansChamp =
        _g == GesteCorrection.changerEleveEnTuteur ||
        _g == GesteCorrection.retirerProfilEleve ||
        _g == GesteCorrection.retablirProfilEleve;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(_textes(_g).phrase, style: textes.bodyMedium),
        if (!sansChamp) ...<Widget>[Ecart.vLg, ..._saisie(context)],
        Ecart.vLg,
        ?erreur,
        if (erreur != null) Ecart.vMd,
        ActionPrincipale(
          key: FeuilleCorrection.cleContinuer,
          libelle: k.continuer,
          niveau: NiveauAction.secondaire,
          onPress: _versApercu,
        ),
      ],
    );
  }
}
