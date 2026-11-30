// GESTION-CLASSES, CL-E3 : « Creer une classe » (`creer_classe`, origine
// `main`), une page de geste : qui et quand, la langue, l'enseignant, le
// motif. Remplace la feuille « Nouvelle classe » de l'ancienne liste. Les
// origines `proposition`, `regroupement` et `offre` du meme geste appartiennent
// a la page « A ouvrir » (CL-E5).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/admin/enseignants_classe.dart'
    show EnseignantClasse, classerEnseignants, enseignantsDuPortProvider;
import '../../../core/admin/service_groupes.dart' show TypePublicGroupe;
import '../../../core/capacites/port_creation_classe.dart'
    show fuseauServeurParDefaut;
import '../../../core/capacites/port_enseignants_classe.dart'
    show EnseignantPropose, GenreClasse;
import '../../../core/gestion_eleves/port_gestes_classe.dart';
import '../../../core/gestion_eleves/retour_geste.dart';
import '../../../core/i18n/strings.g.dart';
import '../../../core/offres/offre_horaire.dart' show LangueCours;
import '../../../core/offres/service_offres.dart' show languesCoursProvider;
import '../../../core/planning/service_planning.dart' show Creneau;
import '../../../core/router/routes_gestion_eleves.dart';
import '../../../core/tc_horloge/creneau_chez_moi.dart'
    show fuseauDeSaisieLu, legendeFuseauSaisie;
import '../../../core/tc_horloge/mon_horloge.dart' show monHorlogeProvider;
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/filter_pill.dart';
import '../../../core/widgets/selecteur_motif.dart'
    show RangeePuces, SelecteurEntier;
import 'gestes_communs.dart';
import 'page_geste_classe.dart';

/// Les publics qu'une classe cree a la main peut avoir : le type, le genre.
/// Une classe d'enfants mixte reste fermee (reglage de la direction).
const List<({String type, String genre})> _publics =
    <({String type, String genre})>[
      (type: 'enfant', genre: 'hommes'),
      (type: 'enfant', genre: 'femmes'),
      (type: 'adulte', genre: 'hommes'),
      (type: 'adulte', genre: 'femmes'),
      (type: 'adulte', genre: 'mixte'),
    ];

const List<String> _niveaux = <String>[
  'debut_lettres',
  'lettres_avec_aide',
  'lecture_lente',
  'lecture_courante',
  'memorisation_partielle',
];

/// La page « Creer une classe » (origine : a la main).
class GesteCreerClasse extends ConsumerStatefulWidget {
  /// Cree la page.
  const GesteCreerClasse({super.key});

  @override
  ConsumerState<GesteCreerClasse> createState() => _CreerEtat();
}

class _CreerEtat extends ConsumerState<GesteCreerClasse> {
  int _public = 0;
  String? _langue;
  final Set<int> _jours = <int>{};
  int _heure = 18;
  int _duree = 60;
  String? _niveau;
  String? _enseignant;

  TypePublicGroupe get _type => _publics[_public].type == 'enfant'
      ? TypePublicGroupe.enfant
      : TypePublicGroupe.adulte;

  GenreClasse get _genre => switch (_publics[_public].genre) {
    'hommes' => GenreClasse.hommes,
    'femmes' => GenreClasse.femmes,
    _ => GenreClasse.mixte,
  };

  String get _fuseau => fuseauDeSaisieLu(
    ref.read(monHorlogeProvider).value,
    fuseauServeurParDefaut,
  );

  List<Creneau> get _creneaux => <Creneau>[
    for (final int j in _jours.toList()..sort())
      Creneau(jour: j, heure: _heure, fuseau: _fuseau),
  ];

  String _libellePublic(int i) {
    final p = t.ge.classes.public;
    final ({String type, String genre}) x = _publics[i];
    final bool e = x.type == 'enfant';
    return switch (x.genre) {
      'hommes' => e ? p.garcons : p.hommes,
      'femmes' => e ? p.filles : p.femmes,
      _ => p.adultesMixte,
    };
  }

  String _libelleNiveau(String code) {
    final n = t.ge.classes.geste.creer.niveaux;
    return switch (code) {
      'debut_lettres' => n.debutLettres,
      'lettres_avec_aide' => n.lettresAvecAide,
      'lecture_lente' => n.lectureLente,
      'lecture_courante' => n.lectureCourante,
      _ => n.memorisationPartielle,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l = t.ge.classes.geste;
    final List<LangueCours> langues =
        ref.watch(languesCoursProvider).value ?? const <LangueCours>[];
    final AsyncValue<List<EnseignantPropose>> lus = ref.watch(
      enseignantsDuPortProvider(_type),
    );
    final List<EnseignantClasse> enseignants = classerEnseignants(
      lus.value ?? const <EnseignantPropose>[],
      genre: _genre,
      creneaux: _creneaux.isEmpty ? null : _creneaux,
    );
    final EnseignantClasse? choisi = enseignants
        .where((EnseignantClasse e) => e.enseignant.id == _enseignant)
        .firstOrNull;
    final List<String> jours = t.commun.dates.jours;
    final int placeLangue = langues.indexWhere(
      (LangueCours x) => x.code == _langue,
    );
    final String quand = <String>[
      for (final int j in _jours.toList()..sort()) jourEnMots(j),
    ].join(', ');
    return PageGesteClasse(
      titre: l.creer.titre,
      libelleRetour: t.ge.classes.barre.classes,
      adresseRetour: RoutesGestionEleves.classes,
      contexte: l.creer.contexte,
      numeroMotif: 6,
      motifs: <String>[
        l.creer.motifFamilles,
        l.creer.motifCreneau,
        l.creer.motifOrganisation,
      ],
      libelleBouton: l.creer.bouton,
      formulaire: <Widget>[
        TitreChampGeste(titre: l.creer.public, aide: l.creer.publicAide),
        RangeePuces(
          libelles: <String>[
            for (int i = 0; i < _publics.length; i++) _libellePublic(i),
          ],
          retenue: _public,
          onChoix: (int i) => setState(() {
            _public = i;
            _enseignant = null;
          }),
        ),
        TitreChampGeste(titre: l.creer.langue, aide: l.creer.langueAide),
        RangeePuces(
          libelles: <String>[for (final LangueCours x in langues) x.nom],
          retenue: placeLangue < 0 ? null : placeLangue,
          onChoix: (int i) => setState(() => _langue = langues[i].code),
        ),
        TitreChampGeste(titre: l.creer.horaire, aide: l.creer.horaireAide),
        // Choix de formulaire, pas un filtre : plusieurs jours se choisissent.
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: <Widget>[
            for (int i = 0; i < jours.length; i++)
              FilterPill(
                key: ValueKey<String>('creer-jour-${i + 1}'),
                libelle: jours[i],
                retenue: _jours.contains(i + 1),
                onPress: () => setState(() {
                  if (!_jours.add(i + 1)) _jours.remove(i + 1);
                  _enseignant = null;
                }),
              ),
          ],
        ),
        Ecart.vSm,
        Text(
          _jours.isEmpty ? l.creer.aucunJour : quand,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        Ecart.vSm,
        SelecteurEntier(
          libelleChamp: l.creer.heure(fuseau: legendeFuseauSaisie(_fuseau)),
          proposees: const <int>[8, 10, 12, 14, 16, 17, 18, 19, 20, 21],
          min: 0,
          max: 23,
          affichage: (int v) => t.admin.regroupements.heure(heure: '$v'),
          valeurInitiale: _heure,
          onChange: (int? v) => setState(() {
            _heure = v ?? _heure;
            _enseignant = null;
          }),
        ),
        Ecart.vSm,
        SelecteurEntier(
          libelleChamp: l.creer.duree,
          proposees: const <int>[30, 45, 60, 90],
          min: 15,
          max: 240,
          affichage: (int v) => l.creneaux.minutes(n: '$v'),
          valeurInitiale: _duree,
          onChange: (int? v) => setState(() => _duree = v ?? _duree),
        ),
        TitreChampGeste(titre: l.creer.niveau, aide: l.creer.niveauAide),
        RangeePuces(
          libelles: <String>[
            for (final String n in _niveaux) _libelleNiveau(n),
          ],
          retenue: _niveau == null ? null : _niveaux.indexOf(_niveau!),
          onChoix: (int i) => setState(() => _niveau = _niveaux[i]),
        ),
        TitreChampGeste(
          titre: l.creer.enseignant,
          aide: l.creer.enseignantAide,
        ),
        ListeOptionsGeste(
          etat: lus,
          vide: l.creer.aucunEnseignant,
          onReessayer: () => ref.invalidate(enseignantsDuPortProvider(_type)),
          options: () => <Widget>[
            for (final EnseignantClasse e in enseignants)
              OptionCarteGeste(
                cle: ValueKey<String>('enseignant-${e.enseignant.id}'),
                titre: e.enseignant.libelle,
                detail: l.enseignant.charge(
                  n: '${e.enseignant.classesActives}',
                ),
                mention: e.genreCompatible == false
                    ? l.creer.genreIncompatible
                    : e.pris
                    ? l.creer.dejaEnClasse
                    : null,
                choisissable: e.choisissable,
                retenue: _enseignant == e.enseignant.id,
                onChoix: () => setState(() => _enseignant = e.enseignant.id),
              ),
          ],
        ),
      ],
      apercu: <LigneApercu>[
        LigneApercu(
          TonApercu.fait,
          l.creer.apercuClasse(
            public: _libellePublic(_public),
            enseignant: choisi?.enseignant.libelle ?? l.creer.leChoisi,
          ),
        ),
        LigneApercu(TonApercu.info, l.creer.apercuNom),
        LigneApercu(TonApercu.info, l.creer.apercuAucunEleve),
        LigneApercu(TonApercu.fait, l.creer.apercuSeances),
        if (_niveau == 'debut_lettres' || _niveau == 'lettres_avec_aide')
          LigneApercu(TonApercu.attention, l.creer.apercuDebutants),
      ],
      valider: () {
        if (_langue == null) return l.creer.choisirLangue;
        if (_jours.isEmpty) return l.creer.choisirJour;
        if (_enseignant == null) return l.creer.choisirEnseignant;
        return null;
      },
      appeler: (WidgetRef r, String motif, String cle) => r
          .read(portGestesClasseProvider)
          .creer(
            'main',
            <String, Object?>{
              'type_public': _publics[_public].type,
              'genre': _publics[_public].genre,
              'langue': _langue,
              'creneaux': <Map<String, Object?>>[
                for (final int j in _jours.toList()..sort())
                  <String, Object?>{
                    'jour': j,
                    'heure': _heure,
                    'duree': _duree,
                  },
              ],
              'enseignant': _enseignant,
              'niveau': ?_niveau,
              'fuseau': _fuseau,
            },
            motif: motif,
            cle: cle,
          ),
      apres: (BuildContext ctx, WidgetRef r, reponse) {
        final Object? classe = reponse.donnees['classe'];
        final String? id = classe is Map ? classe['id'] as String? : null;
        final String nom = classe is Map
            ? (classe['libelle'] as String? ?? '')
            : '';
        final String phrase = l.creer.fait(classe: nom);
        if (id == null) {
          relireApresGesteClasse(r, null);
          ctx.go(RoutesGestionEleves.classes);
          return RetourGeste(
            adresse: RoutesGestionEleves.classes,
            phrase: phrase,
          );
        }
        return versLeDossier(ctx, r, id, phrase);
      },
    );
  }
}
