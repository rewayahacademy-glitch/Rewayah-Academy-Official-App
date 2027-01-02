// L'historique des seances d'un eleve, ecrit par le systeme (presence mesuree,
// points de fin de seance et page ou la classe s'est arretee), et ce que le
// serveur en deduit : ce qui est a renforcer, ce qui est acquis, le travail
// avant le prochain cours. Personne ne le remplit.
//
// UN seul composant, pose en raccourci la ou chaque role lit deja l'eleve : la
// fiche de l'eleve chez l'enseignant, l'onglet Historique du tuteur, le suivi
// de l'eleve, la fiche de classe de la direction. Le serveur decide de ce que
// chacun lit (la note et le tirage : enseignant et direction seuls ; rien pour
// le compte d'un enfant de 6 a 9 ans).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/isolat_bidi.dart' show isolerSens;
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/point_seance/passage_cahier.dart';
import '../../core/point_seance/port_point_seance.dart';
import '../../core/presence/presence_finie.dart';
import '../../core/presence/service_presence.dart' show PresenceTemps;
import '../../core/session/session_controleur.dart';
import '../../core/suivi/texte_programme.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/groupe_reglages.dart';
import '../../core/widgets/section_header.dart';
import '../passage/mots_du_passage.dart';
import 'cartes_cahier.dart' show libelleReponsePoint, phraseReponsePoint;
import 'piece_passage.dart' show passageEnEntier;

/// Ce que l'enseignant a dit d'un eleve a la seance [s] : sa lecon, ce qui est a
/// renforcer, ou la classe s'est arretee. Le Suivi et le detail d'une seance
/// disent la meme chose. Vide quand le point ne dit rien de lui.
List<String> lignesDuPoint(SeancePassee s) => <String>[
  // Sa lecon a lui ; la page de la classe ne se dit que sans elle.
  for (final PassageCahier p in s.passages)
    p.revision
        ? t.cahierEleve.revisionDe(quoi: passageEnEntier(p.passage))
        : enTeteDePhrase(passageEnEntier(p.passage)),
  if (s.reponse != null && s.remarques.isNotEmpty)
    phraseReponsePoint(s.reponse!, s.remarques),
  if (s.aRattraper case final PassageCahier p)
    t.historiqueSeances.aRattraper(quoi: passageEnEntier(p.passage))
  else if (s.passages.isEmpty)
    if (s.pageArret case final int page)
      t.historiqueSeances.arret(page: '$page'),
];

/// Le travail qui decoule des points de fin de seance ; nul : aucun.
String? phraseTravailDuPoint(HistoriqueSeances histo) {
  final DateTime? depuis = histo.aRenforcerDepuis;
  return switch (histo.travail) {
    null => null,
    TravailPoint.cible when depuis != null => t.historiqueSeances.travailCible(
      numero: '${depuis.day}',
      mois: t.commun.dates.mois[depuis.month - 1],
    ),
    _ => t.historiqueSeances.travailRelire,
  };
}

/// Le bloc « Historique des seances » de [eleveId], ou rien : sans port, pendant
/// la lecture, ou quand le serveur ne l'ouvre pas a la personne connectee.
class BlocHistoriqueSeances extends ConsumerWidget {
  /// Cree le bloc.
  const BlocHistoriqueSeances({
    this.eleveId,
    this.lignesMax = 6,
    this.avecTitre = true,
    this.seulementPoints = false,
    this.ecartAvant,
    this.ecartApres = Ecart.vXl,
    super.key,
  });

  /// Un ecart pose au-dessus du bloc, seulement quand il rend quelque chose
  /// (pas de vide quand il n'y a rien a montrer).
  final Widget? ecartAvant;

  /// L'ecart sous le bloc (24 par defaut).
  final Widget ecartApres;

  /// L'eleve ; nul : la personne connectee (son profil eleve).
  final String? eleveId;

  /// Le nombre de seances montrees.
  final int lignesMax;

  /// Faux quand le titre est deja porte par la feuille qui contient le bloc.
  final bool avecTitre;

  /// Vrai la ou la liste des seances et la presence sont deja sur la page
  /// (Historique du tuteur, Suivi de l'eleve) : seules les seances qui ont une
  /// reponse du point sont montrees, sans redire la presence.
  final bool seulementPoints;

  /// La cle du bloc lu.
  static const Key contenuKey = ValueKey<String>('historique-seances');

  /// La cle de la ligne d'echec.
  static const Key echecKey = ValueKey<String>('historique-seances-echec');

  /// La cle de la ligne vide.
  static const Key videKey = ValueKey<String>('historique-seances-vide');

  String _date(DateTime d) => t.historiqueSeances.date(
    jour: t.commun.dates.jours[d.weekday - 1],
    numero: '${d.day}',
    mois: t.commun.dates.mois[d.month - 1],
  );

  /// La meme phrase que l'Historique de la famille.
  String _presence(SeancePassee s) =>
      phrasePresenceFinie(
        switch (s.presence) {
          PresencePoint.presente => PresenceTemps.presente,
          PresencePoint.partielle => PresenceTemps.partielle,
          PresencePoint.absente => PresenceTemps.absente,
          PresencePoint.excusee => PresenceTemps.excusee,
          PresencePoint.inconnue => PresenceTemps.inconnue,
        },
        retardMinutes: s.retardMinutes,
        minutesConnectees: s.minutesConnectees,
        corrigePar: s.corrigePar,
      ) ??
      t.historiqueSeances.inconnu;

  /// Sans phrase, la ligne se lit seulement, comme avant.
  VoidCallback? _ouvrirPhrases(BuildContext context, List<String> phrases) {
    if (phrases.isEmpty) return null;
    return () => unawaited(_lirePhrases(context, phrases));
  }

  Future<void> _lirePhrases(BuildContext context, List<String> phrases) =>
      AppBottomSheet.ouvrir<void>(
        context,
        titre: t.historiqueSeances.ecritTitre,
        constructeur: (BuildContext feuille) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (final (int i, String p) in phrases.indexed) ...<Widget>[
              if (i > 0) Ecart.vMd,
              Text(isolerSens(p), style: Theme.of(feuille).textTheme.bodyLarge),
            ],
          ],
        ),
      );

  String? _jointes(List<String> lignes) =>
      lignes.isEmpty ? null : lignes.join('\n');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(portPointSeanceProvider) == null) {
      return const SizedBox.shrink();
    }
    final String? eleveId =
        this.eleveId ?? ref.watch(sessionProvider).profileId;
    if (eleveId == null) return const SizedBox.shrink();
    final AsyncValue<HistoriqueSeances?> lecture = ref.watch(
      historiqueSeancesProvider(eleveId),
    );
    final h = t.historiqueSeances;
    final List<LigneRubrique> lignes;
    final Key cle;
    if (lecture.hasError && !lecture.hasValue) {
      cle = echecKey;
      lignes = <LigneRubrique>[
        LigneRubrique(
          icone: AppIcons.suivi,
          libelle: h.titre,
          legende: h.illisible,
          onPress: () => ref.invalidate(historiqueSeancesProvider(eleveId)),
        ),
      ];
    } else if (!lecture.hasValue) {
      return const SizedBox.shrink();
    } else {
      final HistoriqueSeances? histo = lecture.value;
      // Le serveur ne l'ouvre pas a cette personne (enfant de 6 a 9 ans).
      if (histo == null) return const SizedBox.shrink();
      if (histo.seances.isEmpty) {
        cle = videKey;
        lignes = <LigneRubrique>[
          LigneRubrique(icone: AppIcons.suivi, libelle: h.vide),
        ];
      } else {
        cle = contenuKey;
        final DateTime? depuis = histo.aRenforcerDepuis;
        lignes = <LigneRubrique>[
          if (histo.points > 0)
            LigneRubrique(
              cle: const ValueKey<String>('historique-seances-synthese'),
              icone: AppIcons.suivi,
              libelle: histo.aRenforcer && depuis != null
                  ? h.aRenforcerDepuis(
                      numero: '${depuis.day}',
                      mois: t.commun.dates.mois[depuis.month - 1],
                    )
                  : h.rienARenforcer,
              legende: <String>[
                if (histo.etape case final String etape) texteProgramme(etape),
                if (histo.deuxDeSuite) h.deuxDeSuite,
                h.acquisCompte(n: '${histo.acquis}'),
                ?phraseTravailDuPoint(histo),
              ].join('\n'),
            ),
          for (final SeancePassee s
              in histo.seances
                  .where(
                    (SeancePassee s) =>
                        !seulementPoints ||
                        s.reponse != null ||
                        s.aRattraper != null ||
                        s.phrases.isNotEmpty,
                  )
                  .take(lignesMax))
            LigneRubrique(
              libelle: _date(s.debut),
              valeur: s.reponse == null
                  ? null
                  : libelleReponsePoint(s.reponse!),
              legende: _jointes(<String>[
                if (!seulementPoints) ...<String>[
                  _presence(s),
                  ?phraseCorrection(s.corrigePar),
                ],
                if (s.reponse == null && s.presence == PresencePoint.presente)
                  h.sansPoint,
                ...lignesDuPoint(s),
                if (s.tire) h.ecoute,
                if ((s.note ?? '').isNotEmpty) h.noteDe(note: s.note!),
                if (s.phrases.isNotEmpty) h.ecritClasse(n: s.phrases.length),
              ]),
              // Toutes les phrases se lisent d'un toucher.
              onPress: _ouvrirPhrases(context, s.phrases),
            ),
        ];
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ?ecartAvant,
        if (avecTitre) SectionHeader(titre: h.titre),
        GroupeReglages(key: cle, lignes: lignes),
        ecartApres,
      ],
    );
  }
}
