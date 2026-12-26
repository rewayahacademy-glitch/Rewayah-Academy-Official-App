// Le prix d'un cours individuel, a cote de la classe qu'il concerne ; le meme
// choix de prix a la creation.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/capacites/port_cours_individuel.dart';
import '../../core/finance/explication_recharge.dart' show nomDuMois;
import '../../core/finance/format_montant.dart';
import '../../core/finance/montant.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/magasin/version_magasin.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/ligne_cle_valeur.dart';
import '../../core/widgets/selecteur_motif.dart';
import '../../core/widgets/skeleton.dart';
import 'bas_de_feuille.dart';

/// Le prix par mois d'un cours, en unites entieres : des raccourcis autour de
/// [depart], « Autre » pour le reste. Les bornes sont celles du serveur.
class ChoixPrixCours extends StatelessWidget {
  /// Cree le choix.
  const ChoixPrixCours({
    required this.depart,
    required this.prix,
    required this.onChange,
    super.key,
  });

  /// Le prix de reference des raccourcis.
  final Montant depart;

  /// Le prix retenu.
  final Montant prix;

  /// Le prix choisi.
  final ValueChanged<Montant> onChange;

  @override
  Widget build(BuildContext context) {
    final String devise = depart.devise;
    final int min = _unites(Montant(_prixMin, devise));
    final int max = _unites(Montant(_prixMax, devise));
    final int milieu = _unites(depart);
    return SelecteurEntier(
      proposees: <int>[
        for (final int ecart in const <int>[-20, -10, 0, 10, 20])
          if (milieu + ecart >= min && milieu + ecart <= max) milieu + ecart,
      ],
      min: min,
      max: max,
      affichage: (int n) => formaterMontant(montantDepuisUnites(n, devise)),
      valeurInitiale: _unites(prix),
      libelleChamp: t.admin.groupes.individuel.prixTitre,
      onChange: (int? n) {
        if (n != null) onChange(montantDepuisUnites(n, devise));
      },
    );
  }

  /// En unites entieres ; un prix qui porte des centimes se lit arrondi, et
  /// n'est ecrit que si la direction en choisit un autre.
  int _unites(Montant m) =>
      unitesEntieresDe(m) ??
      m.mineur ~/ montantDepuisUnites(1, m.devise).mineur;
}

/// Les bornes d'un prix, en unites mineures (`creer_cours_individuel`).
const int _prixMin = 1000;
const int _prixMax = 100000;

/// Un mois rendu par le serveur, avec son annee : plusieurs mois payes d'avance
/// peuvent le repousser a l'annee d'apres.
String _mois(DateTime d) => nomDuMois(d, avecAnnee: true);

/// Les lignes du prix sur la page de la classe. Rien pour une classe de
/// groupe qui n'aurait qu'une place : le serveur seul dit le format.
class PrixCoursIndividuel extends ConsumerWidget {
  /// Cree les lignes.
  const PrixCoursIndividuel({
    required this.classeId,
    required this.modifiable,
    super.key,
  });

  /// La classe.
  final String classeId;

  /// Vrai quand la personne peut regler cette classe ouverte.
  final bool modifiable;

  /// « Changer le prix » (tests).
  static const Key cleChanger = ValueKey<String>('cours-individuel-prix');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final i = t.admin.groupes.individuel;
    final AsyncValue<CoursIndividuel?> lecture = ref.watch(
      coursIndividuelProvider(classeId),
    );
    final CoursIndividuel? cours = lecture.value;
    if (cours == null) {
      if (lecture.hasError) {
        return Padding(
          padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(i.lectureErreur),
              LienFleche(
                libelle: i.reessayer,
                onPress: () =>
                    ref.invalidate(coursIndividuelProvider(classeId)),
              ),
            ],
          ),
        );
      }
      if (lecture.isLoading) {
        return const Padding(
          padding: EdgeInsetsDirectional.only(bottom: AppSpacing.md),
          child: Skeleton(hauteur: AppSpacing.xl),
        );
      }
      return const SizedBox.shrink();
    }
    // La version des magasins dit le format, jamais le prix.
    if (VersionMagasin.active) {
      return LigneCleValeur(cle: i.formatTitre, valeur: i.nom);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        LigneCleValeur(cle: i.formatTitre, valeur: i.nom),
        Ecart.vMd,
        LigneCleValeur(
          cle: i.prixTitre,
          valeur: i.horsTaxes(prix: formaterMontant(cours.prix)),
          chiffres: true,
        ),
        Ecart.vMd,
        if (cours.suivant case final suivant?) ...<Widget>[
          LigneCleValeur(
            cle: switch (suivant.des) {
              final DateTime des => i.prixSuivant(mois: _mois(des)),
              null => i.prixApresPremierMois,
            },
            valeur: i.horsTaxes(prix: formaterMontant(suivant.prix)),
            chiffres: true,
          ),
          Ecart.vMd,
        ],
        if (cours.enseignantHeure case final Montant heure) ...<Widget>[
          LigneCleValeur(
            cle: i.partEnseignant,
            valeur: i.parHeure(montant: formaterMontant(heure)),
            chiffres: true,
          ),
          Ecart.vMd,
        ],
        if (modifiable) ...<Widget>[
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: ActionPrincipale(
              key: cleChanger,
              libelle: i.changer,
              niveau: NiveauAction.secondaire,
              pleineLargeur: false,
              onPress: () {
                // Une famille a pu ouvrir sa page de paiement depuis : le mois
                // est relu avant d'etre annonce.
                ref.invalidate(coursIndividuelProvider(classeId));
                AppBottomSheet.ouvrir<void>(
                  context,
                  titre: i.changer,
                  constructeur: (BuildContext _) =>
                      _FeuillePrix(classeId: classeId, cours: cours),
                );
              },
            ),
          ),
          Ecart.vMd,
        ],
      ],
    );
  }
}

class _FeuillePrix extends ConsumerStatefulWidget {
  const _FeuillePrix({required this.classeId, required this.cours});

  final String classeId;
  final CoursIndividuel cours;

  @override
  ConsumerState<_FeuillePrix> createState() => _FeuillePrixEtat();
}

class _FeuillePrixEtat extends ConsumerState<_FeuillePrix> {
  late final Montant _depart = widget.cours.suivant?.prix ?? widget.cours.prix;
  late Montant _prix = _depart;
  bool _envoi = false;
  String? _erreur;

  /// Le cours relu a l'ouverture de la feuille ; celui de la page en attendant.
  CoursIndividuel _cours() =>
      ref.read(coursIndividuelProvider(widget.classeId)).value ?? widget.cours;

  Future<void> _enregistrer() async {
    final i = t.admin.groupes.individuel;
    if (_prix == _depart && !_cours().peutAvancer) {
      setState(() => _erreur = i.rienAChanger);
      return;
    }
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    try {
      await ref
          .read(portCoursIndividuelProvider)
          .fixerPrix(widget.classeId, _prix);
      ref.invalidate(coursIndividuelProvider(widget.classeId));
      if (mounted) Navigator.of(context).pop();
    } on PrixCoursRefuse {
      if (mounted) setState(() => _erreur = i.prixRefuse);
    } on Object {
      if (mounted) setState(() => _erreur = i.nonConfirme);
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final i = t.admin.groupes.individuel;
    final CoursIndividuel cours =
        ref.watch(coursIndividuelProvider(widget.classeId)).value ??
        widget.cours;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(switch (cours.effetLe) {
          final DateTime effet => i.changerIntro(mois: _mois(effet)),
          null => i.changerIntroPremierMois,
        }, style: Theme.of(context).textTheme.bodyMedium),
        if (cours.pageOuverte && cours.effetLe != null) ...<Widget>[
          Ecart.vSm,
          Text(i.pageOuverte, style: Theme.of(context).textTheme.bodyMedium),
        ],
        Ecart.vLg,
        ChoixPrixCours(
          depart: _depart,
          prix: _prix,
          onChange: (Montant p) => setState(() {
            _prix = p;
            _erreur = null;
          }),
        ),
        if (_erreur case final String erreur) ...<Widget>[
          Ecart.vMd,
          MessageAlerte(erreur),
        ],
        Ecart.vXxl,
        BasDeFeuille(
          libelle: i.enregistrer,
          enCours: _envoi,
          horsLigne: i.horsLigne,
          onPress: _enregistrer,
        ),
      ],
    );
  }
}
