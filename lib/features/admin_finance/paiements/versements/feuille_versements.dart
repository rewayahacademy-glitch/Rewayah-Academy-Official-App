// « Preparer et suivre un versement » : la liste, puis la fiche d'un versement
// ou d'une personne a payer, dans la meme feuille.
//
// La liste : ce qui est en cours, tous mois confondus ; puis, pour un mois
// termine, a qui il reste a verser et ce qui est deja traite.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/capacites/port_versement_ordres.dart';
import '../../../../core/finance/format_montant.dart';
import '../../../../core/i18n/strings.g.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/recherche/normalisation_recherche.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/action_principale.dart';
import '../../../../core/widgets/app_bottom_sheet.dart';
import '../../../../core/widgets/carte_lignes.dart';
import '../../../../core/widgets/champ_date.dart'
    show horlogeFormulairesProvider;
import '../../../../core/widgets/champ_recherche.dart';
import '../../../../core/widgets/comptable/ligne_activite.dart'
    show dateComptable;
import '../../../../core/widgets/lien_fleche.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../core/widgets/selecteur_mois.dart';
import '../../../../core/widgets/setting_row.dart';
import '../../../../core/widgets/texte_protege.dart';
import '../../../paiements_recus/etat_coordonnees.dart' show libelleMoisPaie;
import '../../reserve_delegation/composants_politique.dart' show BlocPolitique;
import 'detail_versement.dart';
import 'phrases_versement.dart';
import 'preparer_versement.dart';
import 'tableau_versements.dart';

/// Les douze derniers mois termines, le plus recent d'abord : le serveur ne
/// prepare rien pour un mois qui court encore.
List<DateTime> moisTermines(DateTime maintenant) => <DateTime>[
  for (int i = 1; i <= 12; i++) DateTime(maintenant.year, maintenant.month - i),
];

/// La feuille des versements.
class FeuilleVersements extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleVersements({super.key});

  /// La cle de « Retour a la liste ».
  static const Key cleRetour = ValueKey<String>('versements-retour');

  /// La cle de la recherche.
  static const Key cleRecherche = ValueKey<String>('versements-recherche');

  /// La cle de « Voir la suite ».
  static const Key cleSuite = ValueKey<String>('versements-suite');

  /// La cle de la ligne d'un versement.
  static Key cleOrdre(String id) => ValueKey<String>('versement-$id');

  /// La cle de la ligne d'une personne a payer.
  static Key clePersonne(String id) => ValueKey<String>('a-verser-$id');

  @override
  ConsumerState<FeuilleVersements> createState() => _FeuilleVersementsEtat();
}

class _FeuilleVersementsEtat extends ConsumerState<FeuilleVersements> {
  static const int _parPage = 20;

  /// Au-dela, la liste a sa recherche.
  static const int _sansRecherche = 8;

  final TextEditingController _recherche = TextEditingController();
  late final List<DateTime> _moisTermines = moisTermines(
    ref.read(horlogeFormulairesProvider)(),
  );
  late DateTime _mois = _moisTermines.first;
  int _montrees = _parPage;
  OrdreVersement? _ordre;
  PersonneAVerser? _personne;

  @override
  void dispose() {
    _recherche.dispose();
    super.dispose();
  }

  void _montrer({OrdreVersement? ordre, PersonneAVerser? personne}) {
    setState(() {
      _ordre = ordre;
      _personne = personne;
    });
    AppBottomSheet.remonterLeCorps(context);
  }

  @override
  Widget build(BuildContext context) {
    // Les deux lectures partent ensemble.
    ref.watch(versementsDuMoisProvider(_mois));
    final OrdreVersement? ordre = _ordre;
    final PersonneAVerser? personne = _personne;
    // Coordonnees de versement : hors de la selection.
    return TexteProtege(
      child: ordre == null && personne == null
          ? _liste()
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: LienFleche(
                    key: FeuilleVersements.cleRetour,
                    libelle: t.ge.personnes.retourListe,
                    icone: AppIcons.retour,
                    fleche: false,
                    alignerEnDebut: true,
                    onPress: _montrer,
                  ),
                ),
                Ecart.vMd,
                if (ordre != null)
                  DetailVersement(key: ValueKey<String>(ordre.id), ordre: ordre)
                else if (personne != null)
                  PreparerVersement(
                    key: ValueKey<String>(personne.enseignantId),
                    personne: personne,
                    mois: _mois,
                    onOrdre: (OrdreVersement o) => _montrer(ordre: o),
                    onPersonne: (PersonneAVerser? p) => _montrer(personne: p),
                  ),
              ],
            ),
    );
  }

  Widget _liste() {
    final v = t.admin.finance.versements;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _attenue(v.intro),
        Ecart.vLg,
        BlocPolitique<TableauVersements>(
          fournisseur: versementsEnCoursProvider,
          quoi: t.sansDonnees.versements,
          construire: (TableauVersements enCours) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ..._ordres(v.enCours, enCours.ordres),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: SelecteurMois(
                  mois: _moisTermines,
                  choisi: _mois,
                  onChoix: (DateTime m) => setState(() {
                    _mois = m;
                    _montrees = _parPage;
                  }),
                ),
              ),
              Ecart.vLg,
              BlocPolitique<TableauVersements>(
                key: ValueKey<DateTime>(_mois),
                fournisseur: versementsDuMoisProvider(_mois),
                quoi: t.sansDonnees.versements,
                construire: _duMois,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _duMois(TableauVersements lu) {
    final v = t.admin.finance.versements;
    final List<PersonneAVerser> aPayer = <PersonneAVerser>[
      for (final PersonneAVerser p in lu.personnes)
        if (!p.enCours) p,
    ];
    final String cherche = normaliserPourRecherche(_recherche.text);
    final List<PersonneAVerser> trouvees =
        cherche.isEmpty || aPayer.length <= _sansRecherche
        ? aPayer
        : <PersonneAVerser>[
            for (final PersonneAVerser p in aPayer)
              if (correspondTousLesTermes(
                normaliserPourRecherche('${p.nom} ${p.matricule ?? ''}'),
                cherche,
              ))
                p,
          ];
    final List<OrdreVersement> traites = <OrdreVersement>[
      for (final OrdreVersement o in lu.ordres)
        if (!o.enCours) o,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (lu.refus case final String refus) ...<Widget>[
          _attenue(phraseRefusVersement(refus)),
          Ecart.vSection,
        ] else if (lu.personnes.isEmpty) ...<Widget>[
          _attenue(v.vide(mois: libelleMoisPaie(_mois))),
          Ecart.vSection,
        ],
        if (aPayer.isNotEmpty) ...<Widget>[
          SectionHeader(titre: v.aVerser, compteur: aPayer.length),
          if (aPayer.length > _sansRecherche) ...<Widget>[
            Ecart.vSm,
            ChampRecherche(
              cleChamp: FeuilleVersements.cleRecherche,
              controleur: _recherche,
              libelle: t.commun.selecteurPersonne.rechercheEnseignant,
              aide: t.commun.selecteurPersonne.rechercheEnseignant,
              compact: true,
              onChange: (String _) => setState(() => _montrees = _parPage),
            ),
          ],
          Ecart.vMd,
          if (trouvees.isEmpty)
            _attenue(
              '${t.commun.selecteurPersonne.aucunResultat(recherche: _recherche.text.trim())}. '
              '${t.commun.selecteurPersonne.aucunResultatDetail}',
            )
          else
            CarteLignes(
              lignes: <Widget>[
                for (final PersonneAVerser p in trouvees.take(_montrees))
                  SettingRow(
                    key: FeuilleVersements.clePersonne(p.enseignantId),
                    title: nomEtMatricule(p.nom, p.matricule),
                    description: _detail(p),
                    value: formaterMontant(p.reste),
                    lien: true,
                    onPress: () => _montrer(personne: p),
                  ),
              ],
            ),
          if (trouvees.length > _montrees) ...<Widget>[
            Ecart.vMd,
            ActionPrincipale(
              key: FeuilleVersements.cleSuite,
              libelle: t.ge.eleves.suite,
              niveau: NiveauAction.tertiaire,
              onPress: () => setState(() => _montrees += _parPage),
            ),
          ],
          Ecart.vSection,
        ],
        ..._ordres(v.traites, traites),
      ],
    );
  }

  /// Ce qu'il faut savoir avant d'ouvrir : pourquoi rien n'est possible, ou
  /// que ce mois est deja dans un fichier Wise.
  String? _detail(PersonneAVerser p) {
    final v = t.admin.finance.versements;
    if (p.voiesPossibles.isEmpty) {
      final Set<String> raisons = <String>{
        for (final MapEntry<VoieVersement, String?> e in p.refus.entries)
          phraseRefusVersement(e.value!, voie: e.key),
      };
      return raisons.length == 1 ? raisons.single : v.aucunPossible;
    }
    return switch (p.fichierWiseLe) {
      null => null,
      final DateTime le => v.dansFichierWise(date: dateComptable(le)),
    };
  }

  List<Widget> _ordres(String titre, List<OrdreVersement> ordres) =>
      ordres.isEmpty
      ? const <Widget>[]
      : <Widget>[
          SectionHeader(titre: titre, compteur: ordres.length),
          Ecart.vMd,
          CarteLignes(
            lignes: <Widget>[
              for (final OrdreVersement o in ordres)
                SettingRow(
                  key: FeuilleVersements.cleOrdre(o.id),
                  title: nomEtMatricule(o.nom, o.matricule),
                  description:
                      '${prestataireEtMois(o)}. ${phraseEtatVersement(o)}',
                  value: formaterMontant(o.montant),
                  lien: true,
                  onPress: () => _montrer(ordre: o),
                ),
            ],
          ),
          Ecart.vSection,
        ];

  Widget _attenue(String texte) => Text(
    texte,
    style: AppPalette.of(context).inkMuted
        .applyTo(Theme.of(context).textTheme.bodyMedium ?? const TextStyle()),
  );
}
