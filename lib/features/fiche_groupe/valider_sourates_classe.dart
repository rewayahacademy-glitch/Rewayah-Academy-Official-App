// Les sourates recitees, sur la page de la Classe, a cote de leur retrait :
// l'enseignant valide pour un eleve les sourates des bases qu'il a recitees, et
// dit qu'il est pret pour le petit bilan. L'ancien cahier portait ces deux
// gestes. Le serveur decide de qui peut valider, et de quoi ; rien n'est montre
// comme fait avant sa reponse.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/avatar_tile.dart';
import '../../core/widgets/case_a_cocher.dart';
import '../../core/widgets/filter_pill.dart';
import '../../core/widgets/groupe_reglages.dart';
import '../../core/widgets/local_feedback.dart';
import '../../core/widgets/section_header.dart';
import 'observations_eleve.dart';
import 'sourates_classe.dart';

/// Une ligne par eleve de la Classe [groupeId] ; l'appui ouvre sa feuille.
class SouratesAValiderClasse extends ConsumerWidget {
  /// Cree la section ; [noms] : le prenom de chaque eleve, par `studentId`.
  const SouratesAValiderClasse({
    required this.groupeId,
    required this.noms,
    this.ecartAvant,
    super.key,
  });

  /// L'ecart pose avant la section, seulement quand elle rend quelque chose.
  final Widget? ecartAvant;

  /// La Classe.
  final String groupeId;

  /// Le nom a montrer pour chaque eleve, par `studentId`.
  final Map<String, String> noms;

  /// La cle de la ligne de l'eleve [id].
  static Key cleEleve(String id) => ValueKey<String>('sourates-valider-$id');

  Future<void> _ouvrir(
    BuildContext context,
    WidgetRef ref,
    String eleveId,
    List<SourateBases> sourates,
    bool pret,
  ) async {
    final bool? fait = await AppBottomSheet.ouvrir<bool>(
      context,
      titre: noms[eleveId]!,
      constructeur: (BuildContext _) => FeuilleRecitation(
        sourates: sourates,
        pret: pret,
        valider: (int numero) => ref
            .read(portSouratesClasseProvider)
            .valider(groupeId: groupeId, eleveId: eleveId, numero: numero),
        direPret: (bool pret) => ref
            .read(portObservationsClasseProvider)
            .direPretBilan(groupeId: groupeId, eleveId: eleveId, pret: pret),
      ),
    );
    if (!context.mounted) return;
    // Relu dans tous les cas : une partie a pu passer avant un echec.
    ref
      ..invalidate(souratesClasseProvider(groupeId))
      ..invalidate(souratesRetirablesProvider(groupeId))
      ..invalidate(observationsClasseProvider(groupeId));
    if (fait ?? false) {
      ref
          .read(avisEphemereProvider.notifier)
          .reussite(t.cahierSourates.enregistre);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<Map<String, List<SourateBases>>> lues = ref.watch(
      souratesClasseProvider(groupeId),
    );
    final Map<String, ObservationsEleve>? observations = ref
        .watch(observationsClasseProvider(groupeId))
        .value;
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    final List<String> eleves =
        <String>[
          for (final MapEntry<String, List<SourateBases>> e
              in (lues.value ?? const <String, List<SourateBases>>{}).entries)
            if (noms.containsKey(e.key) && e.value.isNotEmpty) e.key,
        ]..sort(
          (String a, String b) =>
              noms[a]!.toLowerCase().compareTo(noms[b]!.toLowerCase()),
        );
    if (lues.hasError && !lues.hasValue) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ?ecartAvant,
          GroupeReglages(
            lignes: <LigneRubrique>[
              LigneRubrique(
                cle: const ValueKey<String>('sourates-valider-erreur'),
                libelle: t.cahierSourates.titre,
                legende: t.souratesRetirables.erreur,
                onPress: () => ref.invalidate(souratesClasseProvider(groupeId)),
              ),
            ],
          ),
        ],
      );
    }
    if (eleves.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ?ecartAvant,
        SectionHeader(titre: t.cahierSourates.titre),
        Ecart.vSm,
        GroupeReglages(
          lignes: <LigneRubrique>[
            for (final String id in eleves)
              LigneRubrique(
                cle: cleEleve(id),
                meneur: AvatarTile(prenom: noms[id]!),
                libelle: noms[id]!,
                legende: <String>[
                  _ouEnEstIl(lues.requireValue[id]!),
                  if (observations?[id]?.pretBilan ?? false)
                    t.cahierC3.pretBilan,
                ].join('\n'),
                onPress: _choisir(
                  context,
                  ref,
                  id,
                  lues.requireValue[id]!,
                  observations,
                  horsLigne: horsLigne,
                ),
              ),
          ],
        ),
      ],
    );
  }

  /// Ouvre la feuille de l'eleve [id] ; nul hors ligne, ou tant que « pret »
  /// n'est pas lu : la feuille le dirait a tort.
  VoidCallback? _choisir(
    BuildContext context,
    WidgetRef ref,
    String id,
    List<SourateBases> sourates,
    Map<String, ObservationsEleve>? observations, {
    required bool horsLigne,
  }) {
    if (horsLigne || observations == null) return null;
    final bool pret = observations[id]?.pretBilan ?? false;
    return () => unawaited(_ouvrir(context, ref, id, sourates, pret));
  }

  static String _ouEnEstIl(List<SourateBases> sourates) {
    final int n = sourates.where((SourateBases s) => s.validee).length;
    return n == sourates.length
        ? t.cahierSourates.toutes
        : t.cahierSourates.dejaValidees(n: '$n', total: '${sourates.length}');
  }
}

/// La feuille d'un eleve.
@visibleForTesting
class FeuilleRecitation extends StatefulWidget {
  /// Cree la feuille.
  const FeuilleRecitation({
    required this.sourates,
    required this.pret,
    required this.valider,
    required this.direPret,
    super.key,
  });

  /// Les sourates des bases, dans l'ordre d'etude.
  final List<SourateBases> sourates;

  /// Ce que le serveur a : l'eleve est pret pour le petit bilan.
  final bool pret;

  /// Valide une sourate, au serveur.
  final Future<void> Function(int numero) valider;

  /// Dit que l'eleve est pret, ou qu'il ne l'est plus, au serveur.
  final Future<void> Function(bool pret) direPret;

  /// La cle du bouton.
  static const Key cleEnregistrer = ValueKey<String>('recitation-enregistrer');

  /// La cle de « Pret pour le petit bilan ».
  static const Key clePret = ValueKey<String>('recitation-pret');

  /// La cle de la sourate [numero].
  static Key cleSourate(int numero) => ValueKey<String>('recitation-$numero');

  @override
  State<FeuilleRecitation> createState() => _EtatFeuilleRecitation();
}

class _EtatFeuilleRecitation extends State<FeuilleRecitation> {
  final Set<int> _cochees = <int>{};
  late bool _pret = widget.pret;
  bool _enCours = false;
  String? _echec;

  Future<void> _enregistrer() async {
    if (_enCours) return;
    if (_cochees.isEmpty && _pret == widget.pret) {
      Navigator.of(context).pop(false);
      return;
    }
    setState(() {
      _enCours = true;
      _echec = null;
    });
    try {
      // Une sourate deja validee se revalide sans effet : reessayer ne risque
      // rien.
      for (final int numero in _cochees) {
        await widget.valider(numero);
      }
      if (_pret != widget.pret) await widget.direPret(_pret);
      if (mounted) Navigator.of(context).pop(true);
    } on ValidationSourateRefusee {
      _dire(t.cahierSourates.validerRefus);
    } on Object {
      _dire(t.cahierSourates.validerEchec);
    }
  }

  void _dire(String echec) {
    if (!mounted) return;
    setState(() {
      _enCours = false;
      _echec = echec;
    });
  }

  @override
  Widget build(BuildContext context) {
    final List<SourateBases> reste = <SourateBases>[
      for (final SourateBases s in widget.sourates)
        if (!s.validee) s,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (reste.isEmpty)
          Text(t.cahierSourates.toutes)
        else ...<Widget>[
          Text(t.cahierSourates.aide),
          Ecart.vMd,
          // Choix de formulaire, pas un filtre : les sourates recitees.
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: <Widget>[
              for (final SourateBases s in reste)
                FilterPill(
                  key: FeuilleRecitation.cleSourate(s.numero),
                  libelle: s.nom,
                  retenue: _cochees.contains(s.numero),
                  onPress: () => setState(
                    () => _cochees.contains(s.numero)
                        ? _cochees.remove(s.numero)
                        : _cochees.add(s.numero),
                  ),
                ),
            ],
          ),
        ],
        Ecart.vXl,
        GroupeReglages(
          lignes: <LigneRubrique>[
            LigneRubrique(
              cle: FeuilleRecitation.clePret,
              libelle: t.cahierC3.pretBilan,
              legende: t.cahierC3.pretBilanDetail,
              cochee: _pret,
              // La ligne entiere se touche ; la case, elle, le montre.
              marque: IgnorePointer(
                child: ExcludeSemantics(
                  child: CaseACocher(
                    valeur: _pret,
                    libelle: t.cahierC3.pretBilan,
                    onChange: (bool _) {},
                  ),
                ),
              ),
              onPress: () => setState(() => _pret = !_pret),
            ),
          ],
        ),
        LocalFeedback(
          message: _echec,
          nature: NatureAvis.echec,
          persistant: true,
        ),
        Ecart.vXl,
        ActionPrincipale(
          key: FeuilleRecitation.cleEnregistrer,
          libelle: t.commun.valider,
          enCours: _enCours,
          onPress: _enregistrer,
        ),
      ],
    );
  }
}
