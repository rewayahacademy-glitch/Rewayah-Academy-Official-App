// GESTION-CLASSES, CL-E3 : les gestes sur une seance : fixer la nouvelle date
// d'une seance non tenue (`fixer_date_seance`) et designer un remplacant
// (`designer_remplacant`, la regle unique du remplacement : jamais un second
// circuit). Le motif est facultatif pour l'un et l'autre (CL-S3, point 9).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/gestion_eleves/modeles_dossier_classe.dart';
import '../../../core/gestion_eleves/page_curseur.dart';
import '../../../core/gestion_eleves/port_conseils.dart';
import '../../../core/gestion_eleves/port_gestes_classe.dart';
import '../../../core/gestion_eleves/reponse_geste.dart';
import '../../../core/i18n/strings.g.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/router/routes_gestion_eleves.dart';
import '../../../core/tc_horloge/creneau_chez_moi.dart'
    show fuseauVuProvider, instantDeMurale, legendeFuseauSaisie;
import '../../../core/tc_horloge/fuseaux_interlocuteurs.dart' show FuseauVu;
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/champ_date.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/selecteur_motif.dart' show SelecteurEntier;
import '../../admin_inscriptions/libelles_inscriptions.dart' show dateEnMots;
import 'gestes_communs.dart';
import 'gestes_dossier.dart' show enseignantsConseillesClasseProvider;
import 'page_geste_classe.dart';

/// Une date et une heure d'une seance, en mots : « mardi 1 decembre 2026 a
/// 18:00 » (a l'heure de la personne qui regarde).
String dateHeureEnMots(String? utc) {
  final DateTime? d = DateTime.tryParse(utc ?? '')?.toLocal();
  if (d == null) return '';
  final String hh = d.hour.toString().padLeft(2, '0');
  final String mm = d.minute.toString().padLeft(2, '0');
  return '${dateEnMots(d)} · $hh:$mm';
}

/// Fixer la nouvelle date d'une seance non tenue.
class GesteFixerDate extends ConsumerStatefulWidget {
  /// Cree la page ; [reportId] : la ligne `aReprogrammer` a dater.
  const GesteFixerDate({
    required this.dossier,
    required this.reportId,
    super.key,
  });

  /// Le dossier de la classe.
  final DossierClasse dossier;

  /// Le report a dater.
  final String reportId;

  @override
  ConsumerState<GesteFixerDate> createState() => _DateEtat();
}

class _DateEtat extends ConsumerState<GesteFixerDate> {
  DateTime? _jour;
  int? _heure;
  int _minute = 0;

  DateTime get _aujourdhui => ref.read(horlogeFormulairesProvider)();

  @override
  Widget build(BuildContext context) {
    final l = t.ge.classes.geste;
    final DossierClasse d = widget.dossier;
    final String id = d.classe.id;
    final SeanceDossierClasse? report = d.aReprogrammer
        .where((SeanceDossierClasse s) => s.id == widget.reportId)
        .firstOrNull;
    final DateTime auj = _aujourdhui;
    // Deduit : le lendemain, a l'heure habituelle de la classe.
    _jour ??= DateTime(auj.year, auj.month, auj.day + 1);
    _heure ??= d.classe.creneaux.isEmpty ? 18 : d.classe.creneaux.first.heure;
    final String fuseau = d.classe.fuseau;
    final String hh = _heure!.toString().padLeft(2, '0');
    final String mm = _minute.toString().padLeft(2, '0');
    final String quand = '${ChampDate.ecrire(_jour!)} · $hh:$mm';
    return PageGesteClasse(
      titre: l.date.titre,
      libelleRetour: l.classeNommee(nom: nomDossier(d)),
      adresseRetour: RoutesGestionEleves.classePour(id),
      contexte: report == null
          ? null
          : l.date.contexte(
              classe: nomDossier(d),
              date: dateHeureEnMots(report.debut),
            ),
      motif: ModeMotif.facultatif,
      numeroMotif: 2,
      libelleBouton: l.date.bouton,
      etat: report == null
          ? EmptyState(
              message: l.date.plusARepro,
              icone: AppIcons.succes,
              libelleAction: l.classeNommee(nom: nomDossier(d)),
              onAction: () => context.go(RoutesGestionEleves.classePour(id)),
            )
          : null,
      formulaire: <Widget>[
        TitreChampGeste(
          titre: l.date.champ,
          aide: l.date.aide(fuseau: legendeFuseauSaisie(fuseau)),
        ),
        ChampDate(
          libelle: l.date.jour,
          valeur: _jour,
          aujourdhui: auj,
          onChoix: (DateTime v) => setState(() => _jour = v),
        ),
        Ecart.vSm,
        SelecteurEntier(
          libelleChamp: l.date.heure,
          proposees: const <int>[8, 10, 12, 14, 16, 17, 18, 19, 20, 21],
          min: 0,
          max: 23,
          affichage: (int v) => t.admin.regroupements.heure(heure: '$v'),
          valeurInitiale: _heure,
          onChange: (int? v) => setState(() => _heure = v ?? _heure),
        ),
        Ecart.vSm,
        SelecteurEntier(
          libelleChamp: l.date.minutes,
          proposees: const <int>[0, 15, 30, 45],
          min: 0,
          max: 59,
          affichage: (int v) => v.toString().padLeft(2, '0'),
          valeurInitiale: _minute,
          onChange: (int? v) => setState(() => _minute = v ?? _minute),
        ),
      ],
      apercu: <LigneApercu>[
        LigneApercu(TonApercu.fait, l.date.apercuSeance(quand: quand)),
        LigneApercu(
          TonApercu.fait,
          l.date.apercuPrevenus(n: '${d.eleves.length}'),
        ),
        LigneApercu(TonApercu.info, l.date.apercuFamilles),
        LigneApercu(TonApercu.info, l.date.apercuServeur),
      ],
      valider: () => report == null ? l.date.plusARepro : null,
      appeler: (WidgetRef r, String motif, String cle) async {
        final FuseauVu? f = await r.read(fuseauVuProvider(fuseau).future);
        final DateTime? instant = f == null
            ? null
            : instantDeMurale(
                f,
                DateTime.utc(
                  _jour!.year,
                  _jour!.month,
                  _jour!.day,
                  _heure!,
                  _minute,
                ),
              );
        if (instant == null) throw const GesteRefuse('date_invalide');
        return r
            .read(portGestesClasseProvider)
            .fixerDate(
              widget.reportId,
              instant,
              motif: motif.isEmpty ? null : motif,
              cle: cle,
            );
      },
      apres: (BuildContext ctx, WidgetRef r, _) => versLeDossier(
        ctx,
        r,
        id,
        l.date.fait(classe: nomDossier(d), quand: quand),
      ),
    );
  }
}

/// Designer le remplacant d'une seance a venir.
class GesteDesignerRemplacant extends ConsumerStatefulWidget {
  /// Cree la page ; [seanceId] : la seance a venir qui a besoin d'un
  /// remplacant.
  const GesteDesignerRemplacant({
    required this.dossier,
    required this.seanceId,
    super.key,
  });

  /// Le dossier de la classe.
  final DossierClasse dossier;

  /// La seance.
  final String seanceId;

  @override
  ConsumerState<GesteDesignerRemplacant> createState() => _RemplacantEtat();
}

class _RemplacantEtat extends ConsumerState<GesteDesignerRemplacant> {
  String? _choix;

  @override
  Widget build(BuildContext context) {
    final l = t.ge.classes.geste;
    final DossierClasse d = widget.dossier;
    final String id = d.classe.id;
    final SeanceDossierClasse? seance = d.aVenir
        .where((SeanceDossierClasse s) => s.id == widget.seanceId)
        .firstOrNull;
    final AsyncValue<PageCurseur<Conseil>> lu = ref.watch(
      enseignantsConseillesClasseProvider(id),
    );
    final List<Conseil> candidats = <Conseil>[
      for (final Conseil c in lu.value?.lignes ?? const <Conseil>[])
        if (c.cible is CibleEnseignant && c.cible.id != d.enseignant?.id) c,
    ];
    String? nomChoisi;
    for (final Conseil c in candidats) {
      final CibleConseil cible = c.cible;
      if (cible.id == _choix && cible is CibleEnseignant) {
        nomChoisi = '${cible.prenom} ${cible.nom}'.trim();
      }
    }
    final String nom = nomChoisi ?? l.leRemplacant;
    return PageGesteClasse(
      titre: l.remplacant.titre,
      libelleRetour: l.classeNommee(nom: nomDossier(d)),
      adresseRetour: RoutesGestionEleves.classePour(id),
      contexte: seance == null
          ? null
          : l.remplacant.contexte(
              classe: nomDossier(d),
              date: dateHeureEnMots(seance.debut),
            ),
      motif: ModeMotif.facultatif,
      numeroMotif: 2,
      libelleBouton: l.remplacant.bouton,
      etat: seance == null
          ? EmptyState(
              message: l.remplacant.seanceAbsente,
              icone: AppIcons.rienAAfficher,
            )
          : null,
      formulaire: <Widget>[
        TitreChampGeste(titre: l.remplacant.champ, aide: l.remplacant.aide),
        ListeOptionsGeste(
          etat: lu,
          vide: l.remplacant.aucun,
          onReessayer: () =>
              ref.invalidate(enseignantsConseillesClasseProvider(id)),
          options: () => <Widget>[
            for (final Conseil c in candidats)
              if (c.cible is CibleEnseignant)
                OptionCarteGeste(
                  cle: ValueKey<String>('remplacant-${c.cible.id}'),
                  titre:
                      '${(c.cible as CibleEnseignant).prenom} ${(c.cible as CibleEnseignant).nom}'
                          .trim(),
                  raisons: c.raisons,
                  bande: c.conforme ? l.conseille : l.neConvientPasBande,
                  choisissable: c.conforme,
                  retenue: _choix == c.cible.id,
                  onChoix: () => setState(() => _choix = c.cible.id),
                ),
          ],
        ),
      ],
      apercu: <LigneApercu>[
        LigneApercu(TonApercu.fait, l.remplacant.apercuSeance(nom: nom)),
        LigneApercu(
          TonApercu.fait,
          l.remplacant.apercuPrevenus(n: '${d.eleves.length}'),
        ),
        LigneApercu(TonApercu.info, l.remplacant.apercuRegle),
      ],
      valider: () => _choix == null ? l.remplacant.choisir : null,
      appeler: (WidgetRef r, String motif, String cle) => r
          .read(portGestesClasseProvider)
          .designerRemplacant(
            widget.seanceId,
            _choix!,
            motif: motif.isEmpty ? null : motif,
            cle: cle,
          ),
      apres: (BuildContext ctx, WidgetRef r, _) => versLeDossier(
        ctx,
        r,
        id,
        l.remplacant.fait(nom: nom, classe: nomDossier(d)),
      ),
    );
  }
}
