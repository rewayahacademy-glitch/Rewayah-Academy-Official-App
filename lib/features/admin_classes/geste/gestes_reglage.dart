// GESTION-CLASSES, CL-E3 : les gestes qui reglent la classe elle-meme :
// `regler_classe` (nom, capacite, langue, genre) et `modifier_creneaux_classe`
// (ajouter, modifier, retirer des creneaux, toutes les operations ou aucune).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/gestion_eleves/modeles_classes.dart';
import '../../../core/gestion_eleves/modeles_dossier_classe.dart';
import '../../../core/gestion_eleves/port_gestes_classe.dart';
import '../../../core/i18n/strings.g.dart';
import '../../../core/offres/offre_horaire.dart' show LangueCours;
import '../../../core/offres/service_offres.dart' show languesCoursProvider;
import '../../../core/router/routes_gestion_eleves.dart';
import '../../../core/tc_horloge/creneau_chez_moi.dart' show legendeFuseauSaisie;
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/action_principale.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/champ_etiquete.dart';
import '../../../core/widgets/lien_fleche.dart';
import '../../../core/widgets/selecteur_motif.dart'
    show RangeePuces, SelecteurEntier;
import '../libelles_classes.dart';
import 'gestes_communs.dart';
import 'page_geste_classe.dart';

String _contexte(DossierClasse d) => <String>[
  t.ge.classes.geste.classeNommee(nom: nomDossier(d)),
  libellePublicClasse(d.classe),
  creneauxEnMots(d.classe),
].where((String s) => s.isNotEmpty).join(' · ');

/// Regler la classe : nom, capacite, langue de cours, genre. Seuls les champs
/// changes partent au serveur.
class GesteReglerClasse extends ConsumerStatefulWidget {
  /// Cree la page.
  const GesteReglerClasse({required this.dossier, super.key});

  /// Le dossier de la classe.
  final DossierClasse dossier;

  @override
  ConsumerState<GesteReglerClasse> createState() => _ReglerEtat();
}

class _ReglerEtat extends ConsumerState<GesteReglerClasse> {
  late final TextEditingController _nom = TextEditingController(
    text: widget.dossier.reglages.nom ?? widget.dossier.classe.libelle,
  );
  late int _capacite = widget.dossier.reglages.capacite;
  late String? _langue = widget.dossier.reglages.langue;
  late String? _genre = widget.dossier.reglages.mixte
      ? 'mixte'
      : widget.dossier.reglages.genre;

  @override
  void dispose() {
    _nom.dispose();
    super.dispose();
  }

  Map<String, Object?> get _changements {
    final ReglagesClasse r = widget.dossier.reglages;
    final String nom = _nom.text.trim();
    final String? genreAvant = r.mixte ? 'mixte' : r.genre;
    return <String, Object?>{
      if (nom.isNotEmpty && nom != (r.nom ?? widget.dossier.classe.libelle))
        'nom': nom,
      if (_capacite != r.capacite) 'capacite': _capacite,
      if (_langue != null && _langue != r.langue) 'langue': _langue,
      if (_genre != null && _genre != genreAvant) 'genre': _genre,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l = t.ge.classes.geste;
    final DossierClasse d = widget.dossier;
    final String id = d.classe.id;
    final bool enfant = d.classe.type == 'enfant';
    final List<LangueCours> langues =
        ref.watch(languesCoursProvider).value ?? const <LangueCours>[];
    final List<(String, String)> genres = <(String, String)>[
      (
        'hommes',
        enfant ? t.ge.classes.public.garcons : t.ge.classes.public.hommes,
      ),
      (
        'femmes',
        enfant ? t.ge.classes.public.filles : t.ge.classes.public.femmes,
      ),
      ('mixte', l.regler.mixte),
    ];
    final Map<String, Object?> c = _changements;
    return PageGesteClasse(
      titre: l.regler.titre,
      libelleRetour: l.classeNommee(nom: nomDossier(d)),
      adresseRetour: RoutesGestionEleves.classePour(id),
      contexte: _contexte(d),
      numeroMotif: 5,
      motifs: <String>[
        l.regler.motifCorrection,
        l.regler.motifDemandeFamilles,
        l.regler.motifOrganisation,
      ],
      libelleBouton: l.regler.bouton,
      formulaire: <Widget>[
        TitreChampGeste(titre: l.regler.nom, aide: l.regler.nomAide),
        ChampEtiquete(
          libelle: l.regler.nomChamp,
          controller: _nom,
          onChanged: (String _) => setState(() {}),
        ),
        TitreChampGeste(titre: l.regler.capacite, aide: l.regler.capaciteAide),
        SelecteurEntier(
          proposees: const <int>[1, 2, 3, 4, 5, 6],
          min: 1,
          max: 6,
          affichage: (int v) => '$v',
          valeurInitiale: _capacite,
          onChange: (int? v) => setState(() => _capacite = v ?? _capacite),
        ),
        TitreChampGeste(titre: l.regler.langue, aide: l.regler.langueAide),
        RangeePuces(
          libelles: <String>[for (final LangueCours x in langues) x.nom],
          retenue: langues.indexWhere((LangueCours x) => x.code == _langue) < 0
              ? null
              : langues.indexWhere((LangueCours x) => x.code == _langue),
          onChoix: (int i) => setState(() => _langue = langues[i].code),
        ),
        TitreChampGeste(titre: l.regler.genre, aide: l.regler.genreAide),
        RangeePuces(
          libelles: <String>[for (final (String, String) g in genres) g.$2],
          retenue: genres.indexWhere(((String, String) g) => g.$1 == _genre) < 0
              ? null
              : genres.indexWhere(((String, String) g) => g.$1 == _genre),
          onChoix: (int i) => setState(() => _genre = genres[i].$1),
        ),
      ],
      apercu: <LigneApercu>[
        if (c.isEmpty) LigneApercu(TonApercu.info, l.regler.apercuRien),
        if (c.containsKey('nom'))
          LigneApercu(
            TonApercu.fait,
            l.regler.apercuNom(avant: nomDossier(d), apres: '${c['nom']}'),
          ),
        if (c.containsKey('capacite'))
          LigneApercu(
            TonApercu.fait,
            l.regler.apercuCapacite(
              avant: '${d.reglages.capacite}',
              apres: '${c['capacite']}',
            ),
          ),
        if (c.containsKey('langue'))
          LigneApercu(TonApercu.fait, l.regler.apercuLangue),
        if (c.containsKey('genre'))
          LigneApercu(TonApercu.attention, l.regler.apercuGenre),
        LigneApercu(TonApercu.info, l.regler.apercuSeances),
        LigneApercu(TonApercu.info, l.apercuJournal),
      ],
      valider: () => c.isEmpty ? l.regler.rienAChanger : null,
      appeler: (WidgetRef r, String motif, String cle) => r
          .read(portGestesClasseProvider)
          .regler(id, _changements, motif: motif, cle: cle),
      apres: (BuildContext ctx, WidgetRef r, _) =>
          versLeDossier(ctx, r, id, l.regler.fait(classe: nomDossier(d))),
    );
  }
}

/// Un creneau en cours d'edition.
class _LigneCreneau {
  _LigneCreneau({
    required this.jour,
    required this.heure,
    required this.duree,
    this.origine,
  });

  final CreneauLigneClasse? origine;
  int jour;
  int heure;
  int duree;
  bool retire = false;

  bool get change =>
      origine != null &&
      (origine!.jour != jour ||
          origine!.heure != heure ||
          origine!.duree != duree);
}

/// Modifier les creneaux : ajouter, modifier, retirer. Les operations partent
/// ensemble et le serveur les applique toutes ou aucune.
class GesteModifierCreneaux extends ConsumerStatefulWidget {
  /// Cree la page.
  const GesteModifierCreneaux({required this.dossier, super.key});

  /// Le dossier de la classe.
  final DossierClasse dossier;

  @override
  ConsumerState<GesteModifierCreneaux> createState() => _CreneauxEtat();
}

class _CreneauxEtat extends ConsumerState<GesteModifierCreneaux> {
  late final List<_LigneCreneau> _lignes = <_LigneCreneau>[
    for (final CreneauLigneClasse k in widget.dossier.classe.creneaux)
      _LigneCreneau(jour: k.jour, heure: k.heure, duree: k.duree, origine: k),
  ];

  List<Map<String, Object?>> get _operations => <Map<String, Object?>>[
    for (final _LigneCreneau x in _lignes)
      if (x.origine == null && !x.retire)
        <String, Object?>{
          'op': 'ajouter',
          'jour': x.jour,
          'heure': x.heure,
          'duree': x.duree,
        },
    for (final _LigneCreneau x in _lignes)
      if (x.origine != null && !x.retire && x.change)
        <String, Object?>{
          'op': 'modifier',
          'jour': x.origine!.jour,
          'heure': x.origine!.heure,
          'nouveau_jour': x.jour,
          'nouvelle_heure': x.heure,
          'nouvelle_duree': x.duree,
        },
    for (final _LigneCreneau x in _lignes)
      if (x.origine != null && x.retire)
        <String, Object?>{
          'op': 'retirer',
          'jour': x.origine!.jour,
          'heure': x.origine!.heure,
        },
  ];

  int get _restants => _lignes.where((_LigneCreneau x) => !x.retire).length;

  @override
  Widget build(BuildContext context) {
    final l = t.ge.classes.geste;
    final DossierClasse d = widget.dossier;
    final String id = d.classe.id;
    final List<Map<String, Object?>> ops = _operations;
    int n(String op) =>
        ops.where((Map<String, Object?> o) => o['op'] == op).length;
    final List<String> jours = t.commun.dates.jours;
    return PageGesteClasse(
      titre: l.creneaux.titre,
      libelleRetour: l.classeNommee(nom: nomDossier(d)),
      adresseRetour: RoutesGestionEleves.classePour(id),
      contexte: _contexte(d),
      numeroMotif: 2,
      motifs: <String>[
        l.creneaux.motifEnseignant,
        l.creneaux.motifFamilles,
        l.creneaux.motifOrganisation,
      ],
      libelleBouton: l.creneaux.bouton,
      formulaire: <Widget>[
        TitreChampGeste(titre: l.creneaux.champ, aide: l.creneaux.aide),
        for (int i = 0; i < _lignes.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: AppCard(
              key: ValueKey<String>('creneau-$i'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (_lignes[i].retire)
                    Text(
                      l.creneaux.seraRetire(
                        creneau:
                            '${jourEnMots(_lignes[i].jour)} ${heureEnMots(_lignes[i].heure)}',
                      ),
                    )
                  else ...<Widget>[
                    RangeePuces(
                      libelles: jours,
                      retenue: _lignes[i].jour - 1,
                      onChoix: (int j) =>
                          setState(() => _lignes[i].jour = j + 1),
                    ),
                    Ecart.vSm,
                    SelecteurEntier(
                      libelleChamp:
                          '${l.creneaux.heure} · ${legendeFuseauSaisie(d.classe.fuseau)}',
                      proposees: const <int>[
                        8,
                        10,
                        12,
                        14,
                        16,
                        17,
                        18,
                        19,
                        20,
                        21,
                      ],
                      min: 0,
                      max: 23,
                      affichage: heureEnMots,
                      valeurInitiale: _lignes[i].heure,
                      onChange: (int? v) => setState(
                        () => _lignes[i].heure = v ?? _lignes[i].heure,
                      ),
                    ),
                    Ecart.vSm,
                    SelecteurEntier(
                      libelleChamp: l.creneaux.duree,
                      proposees: const <int>[30, 45, 60, 90],
                      min: 15,
                      max: 240,
                      affichage: (int v) => l.creneaux.minutes(n: '$v'),
                      valeurInitiale: _lignes[i].duree,
                      onChange: (int? v) => setState(
                        () => _lignes[i].duree = v ?? _lignes[i].duree,
                      ),
                    ),
                  ],
                  Ecart.vSm,
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: LienFleche(
                      fleche: false,
                      libelle: _lignes[i].retire
                          ? l.creneaux.garder
                          : l.creneaux.retirer,
                      onPress: () => setState(() {
                        if (_lignes[i].origine == null) {
                          _lignes.removeAt(i);
                        } else {
                          _lignes[i].retire = !_lignes[i].retire;
                        }
                      }),
                    ),
                  ),
                ],
              ),
            ),
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: ActionPrincipale(
            libelle: l.creneaux.ajouter,
            niveau: NiveauAction.secondaire,
            pleineLargeur: false,
            onPress: () => setState(
              () => _lignes.add(_LigneCreneau(jour: 1, heure: 18, duree: 60)),
            ),
          ),
        ),
      ],
      apercu: <LigneApercu>[
        if (ops.isEmpty) LigneApercu(TonApercu.info, l.creneaux.apercuRien),
        if (n('ajouter') > 0)
          LigneApercu(
            TonApercu.fait,
            l.creneaux.apercuAjoutes(n: '${n('ajouter')}'),
          ),
        if (n('modifier') > 0)
          LigneApercu(
            TonApercu.attention,
            l.creneaux.apercuModifies(n: '${n('modifier')}'),
          ),
        if (n('retirer') > 0)
          LigneApercu(
            TonApercu.attention,
            l.creneaux.apercuRetires(n: '${n('retirer')}'),
          ),
        LigneApercu(TonApercu.info, l.creneaux.apercuPrevenus),
        LigneApercu(TonApercu.info, l.creneaux.apercuToutOuRien),
      ],
      valider: () => ops.isEmpty
          ? l.creneaux.rienAChanger
          : (_restants == 0 ? l.creneaux.dernier : null),
      appeler: (WidgetRef r, String motif, String cle) => r
          .read(portGestesClasseProvider)
          .modifierCreneaux(id, _operations, motif: motif, cle: cle),
      apres: (BuildContext ctx, WidgetRef r, _) =>
          versLeDossier(ctx, r, id, l.creneaux.fait(classe: nomDossier(d))),
    );
  }
}
