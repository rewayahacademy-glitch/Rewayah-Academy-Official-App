// « Exporter » : un seul bouton, une seule feuille, les memes gestes partout
// (EXPORTABLES-2027-01-02). Voir, telecharger, imprimer, partager ; la
// direction a en plus « Envoyer dans l'application », qui n'est pas encore
// branche et le dit. Exporter n'ecrit rien, hors la note au journal des
// impressions de la direction.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/contrats/contrats.dart';
import '../../core/documents/habillage_papier.dart';
import '../../core/documents/impression.dart';
import '../../core/documents/liste_imprimee.dart';
import '../../core/documents/rendu_hors_ecran.dart';
import '../../core/documents/sortie_papier.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/partage_offre/port_partage_offre.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/filter_pill.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/rangee_filtres.dart';
import '../fiches_personnes/imprimer_fiches.dart';
import '../fiches_personnes/lecture_fiches.dart';
import '../fiches_personnes/modele_fiche.dart';
import '../listes_imprimees/feuille_liste.dart' show ouvrirFeuilleListe;
import 'catalogue.dart';

export 'catalogue.dart' show PapierExport, SujetExport;

/// Une personne cochee dont on sait deja que rien ne sortira.
typedef ExclueExport = ({String nom, String raison});

/// Ouvre la feuille « Exporter » de [sujet] pour [ids] (vide : toute la liste
/// filtree, portee par [liste]). [exclues] : les personnes cochees que
/// l'ecran sait deja sans papier, nommees avec leur raison.
Future<void> ouvrirExporter(
  BuildContext context,
  WidgetRef ref, {
  required SujetExport sujet,
  required List<String> ids,
  SourceListe? liste,
  List<ExclueExport> exclues = const <ExclueExport>[],
}) => AppBottomSheet.ouvrir<void>(
  context,
  titre: t.exporter.titre,
  libelleFermer: t.commun.fermer,
  constructeur: (BuildContext _) => FeuilleExporter(
    sujet: sujet,
    ids: ids.take(plafondListe).toList(),
    liste: liste,
    exclues: exclues,
  ),
);

/// Le bouton « Exporter » en haut de la page d'un sujet.
class BoutonExporter extends ConsumerWidget {
  /// Cree le bouton.
  const BoutonExporter({required this.sujet, required this.id, super.key});

  /// Le sujet de la page.
  final SujetExport sujet;

  /// Son identifiant.
  final String id;

  /// La cle du bouton.
  static const Key cle = ValueKey<String>('exporter');

  @override
  Widget build(BuildContext context, WidgetRef ref) => LienFleche(
    key: cle,
    libelle: t.exporter.titre,
    onPress: () => unawaited(
      ouvrirExporter(context, ref, sujet: sujet, ids: <String>[id]),
    ),
  );
}

enum _Geste { voir, telecharger, imprimer, partager }

/// Le corps de la feuille.
class FeuilleExporter extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleExporter({
    required this.sujet,
    required this.ids,
    this.liste,
    this.exclues = const <ExclueExport>[],
    this.horloge = DateTime.now,
    super.key,
  });

  /// Le sujet.
  final SujetExport sujet;

  /// Les identifiants.
  final List<String> ids;

  /// La liste, quand la feuille s'ouvre depuis une liste.
  final SourceListe? liste;

  /// Les exclues.
  final List<ExclueExport> exclues;

  /// L'instant courant.
  final DateTime Function() horloge;

  @override
  ConsumerState<FeuilleExporter> createState() => _FeuilleExporterState();
}

class _FeuilleExporterState extends ConsumerState<FeuilleExporter> {
  late PapierExport? _papier = widget.ids.isEmpty
      ? null
      : PapierExport.pour(widget.sujet).firstOrNull;
  _Geste? _enCours;
  int _fait = 0;
  String? _phrase;
  bool _envoi = false;
  final List<(String, String)> _manquees = <(String, String)>[];
  final List<Uint8List> _apercus = <Uint8List>[];

  Future<FichePersonne> _lire(PapierExport p, String id) async {
    final DateTime m = widget.horloge();
    return switch (p) {
      PapierExport.ficheEleve => await lireFicheEleve(ref, id, maintenant: m),
      PapierExport.emploiEleve => emploiDuTemps(
        await lireFicheEleve(ref, id, maintenant: m),
      ),
      PapierExport.votreEnseignant => await lireVotreEnseignant(
        ref,
        id,
        maintenant: m,
      ),
      PapierExport.nouvelEleve => await lireNouvelEleve(ref, id, maintenant: m),
      PapierExport.ficheEnseignant => await lireFicheEnseignant(
        ref,
        id,
        maintenant: m,
      ),
      PapierExport.emploiEnseignant => emploiDuTemps(
        await lireFicheEnseignant(ref, id, maintenant: m),
      ),
    };
  }

  /// Note au journal du serveur, comme les listes.
  Future<void> _noter() async {
    final TypeListe? type = switch (widget.sujet) {
      SujetExport.eleve => TypeListe.eleves,
      SujetExport.enseignant => TypeListe.enseignants,
      _ => null,
    };
    final PortListeImprimee? port = ref.read(portListeImprimeeProvider);
    if (type == null || port == null) return;
    await port.preparer(
      type: type,
      ids: widget.ids,
      donnees: const <String>[],
      forme: FormeListe.pdf,
    );
  }

  String _raison(RaisonRefus r) {
    final k = t.papiers.impression.raison;
    return switch (r) {
      RaisonRefus.introuvable => k.introuvable,
      RaisonRefus.masque => k.masque,
      RaisonRefus.parti => k.parti,
      RaisonRefus.situation => k.situation,
      RaisonRefus.lecture => k.lecture,
      RaisonRefus.serveur => k.serveur,
      RaisonRefus.sansCompte => k.sansCompte,
      RaisonRefus.sansCours => k.sansCours,
    };
  }

  Future<List<FichePersonne>> _preparer(PapierExport p) async {
    final List<FichePersonne> fiches = <FichePersonne>[];
    _manquees.clear();
    for (final (int i, String id) in widget.ids.indexed) {
      if (!mounted) break;
      try {
        fiches.add(await _lire(p, id));
      } on RefusImpression catch (r) {
        _manquees.add((
          r.nom ?? t.papiers.impression.rang(rang: i + 1),
          _raison(r.raison),
        ));
      } on Object {
        _manquees.add((
          t.papiers.impression.rang(rang: i + 1),
          _raison(RaisonRefus.lecture),
        ));
      }
      if (mounted) setState(() => _fait = i + 1);
    }
    return fiches;
  }

  Future<void> _faire(_Geste geste) async {
    final PapierExport? p = _papier;
    if (p == null || _enCours != null) return;
    setState(() {
      _enCours = geste;
      _fait = 0;
      _phrase = null;
      _envoi = false;
      _apercus.clear();
    });
    String? phrase;
    try {
      if (geste != _Geste.voir) await _noter();
      final List<FichePersonne> fiches = await _preparer(p);
      if (!mounted) return;
      if (fiches.isEmpty) {
        phrase = t.papiers.impression.aucune;
      } else {
        phrase = await _sortir(geste, p, fiches);
      }
    } on Object {
      phrase = t.papiers.impression.echec;
    }
    if (!mounted) return;
    setState(() {
      _enCours = null;
      _phrase = phrase;
    });
  }

  Future<String?> _sortir(
    _Geste geste,
    PapierExport p,
    List<FichePersonne> fiches,
  ) async {
    final String? signataire = await _signataire();
    if (!mounted) return null;
    final DateTime date = widget.horloge();
    final PapierASortir papier = PapierASortir(
      pages: fiches.length,
      page: (int i) => pageFiche(fiches[i], date: date, signataire: signataire),
      format: formatPapier,
      titre: p.nom(t),
      langue: t.$meta.locale.languageCode,
      creeLe: date,
    );
    switch (geste) {
      case _Geste.telecharger:
        final bool parti = await enregistrerEnPdf(
          ref,
          papier,
          nom: 'rewayah-${p.name}.pdf',
        );
        return parti ? t.papiers.impression.pret(n: fiches.length) : null;
      case _Geste.imprimer:
        await imprimerPapier(ref, papier);
        return t.exporter.impressionOuverte;
      case _Geste.voir:
      case _Geste.partager:
        final int combien = geste == _Geste.partager ? 1 : fiches.length;
        final PeindrePage peindre = ref.read(peindrePageProvider);
        final List<Uint8List> images = <Uint8List>[];
        for (int i = 0; i < combien; i++) {
          await WidgetsBinding.instance.endOfFrame;
          final PagePeinte page = await peindre(
            papier.page(i),
            taille: formatPapier.taille,
            echelle: formatPapier.echellePour(geste == _Geste.voir ? 100 : 200),
            sens: TextDirection.ltr,
          );
          images.add(await page.enPng());
          page.fermer();
        }
        if (!mounted) return null;
        if (geste == _Geste.voir) {
          _apercus.addAll(images);
          return null;
        }
        final IssuePartage issue = await ref
            .read(portPartageOffreProvider)
            .partager(
              png: images.first,
              nomFichier: 'rewayah-${p.name}.png',
              titre: p.nom(t),
              texte: p.nom(t),
              lien: null,
            );
        return issue == IssuePartage.partage ? t.exporter.partage : null;
    }
  }

  /// Le signataire du dernier contrat mis en vigueur, la seule source ecrite.
  Future<String?> _signataire() async {
    try {
      final ContratsDirection? vue = await ref
          .read(portContratsDirectionProvider)
          ?.lire();
      VersionContratComplet? derniere;
      for (final VersionContratComplet v
          in vue?.versions ?? const <VersionContratComplet>[]) {
        final DateTime? le = v.enVigueurLe;
        if (le == null || v.remplacee || (v.signataire ?? '').isEmpty) continue;
        if (derniere == null || le.isAfter(derniere.enVigueurLe!)) derniere = v;
      }
      return derniere?.signataire;
    } on Object {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final k = t.exporter;
    final List<PapierExport> papiers = widget.ids.isEmpty
        ? const <PapierExport>[]
        : PapierExport.pour(widget.sujet);
    final PapierExport? papier = _papier;
    final SourceListe? liste = widget.liste;
    final bool imprimable = ref.watch(imprimerPagesProvider) != null;
    final bool partageable =
        widget.ids.length == 1 &&
        ref.watch(portPartageOffreProvider).niveau == NiveauPartage.image;
    final _Geste? enCours = _enCours;

    Widget bouton(_Geste g, String libelle, {bool principal = false}) =>
        ActionPrincipale(
          key: ValueKey<String>('exporter-${g.name}'),
          libelle: libelle,
          niveau: principal ? NiveauAction.principale : NiveauAction.secondaire,
          affirmee: principal,
          enCours: enCours == g,
          onPress: () => unawaited(_faire(g)),
        );

    return Column(
      key: const ValueKey<String>('feuille-exporter'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (papiers.isNotEmpty)
          RangeeFiltres(
            replier: false,
            filtres: <Widget>[
              for (final PapierExport p in papiers)
                FilterPill(
                  key: ValueKey<String>('exporter-papier-${p.name}'),
                  libelle: p.nom(t),
                  retenue: p == papier,
                  onPress: () => setState(() {
                    _papier = p;
                    _phrase = null;
                    _manquees.clear();
                    _apercus.clear();
                  }),
                ),
            ],
          ),
        if (papier != null) ...<Widget>[
          Ecart.vSm,
          Text(papier.service.nom(t), style: textes.bodyMedium),
          Ecart.vMd,
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.sm,
            children: <Widget>[
              bouton(_Geste.telecharger, k.telecharger, principal: true),
              bouton(_Geste.voir, k.voir),
              if (imprimable) bouton(_Geste.imprimer, k.imprimer),
              if (partageable) bouton(_Geste.partager, k.partager),
              ActionPrincipale(
                key: const ValueKey<String>('exporter-envoyer'),
                libelle: k.envoyer,
                niveau: NiveauAction.tertiaire,
                onPress: () => setState(() => _envoi = true),
              ),
            ],
          ),
        ],
        if (_envoi) ...<Widget>[
          Ecart.vSm,
          // Aucun envoi n'est branche : la feuille le dit, rien ne part.
          Text(k.envoiPasBranche, style: textes.bodyMedium),
        ],
        if (liste != null) ...<Widget>[
          Ecart.vMd,
          LienFleche(
            key: const ValueKey<String>('exporter-liste'),
            libelle: k.liste,
            onPress: () => unawaited(ouvrirFeuilleListe(context, liste)),
          ),
        ],
        if (enCours != null) ...<Widget>[
          Ecart.vMd,
          Text(
            t.papiers.impression.preparation(
              fait: (_fait + 1).clamp(1, widget.ids.length),
              total: widget.ids.length,
            ),
            style: textes.bodyMedium,
          ),
          Ecart.vXs,
          LinearProgressIndicator(
            value: widget.ids.isEmpty ? null : _fait / widget.ids.length,
          ),
        ],
        if (_phrase case final String p) ...<Widget>[
          Ecart.vMd,
          Semantics(liveRegion: true, child: Text(p, style: textes.bodyLarge)),
        ],
        if (_manquees.isNotEmpty || widget.exclues.isNotEmpty) ...<Widget>[
          Ecart.vMd,
          Text(t.papiers.impression.manquees, style: textes.titleSmall),
          Ecart.vXs,
          for (final ExclueExport e in widget.exclues)
            Text('${e.nom} · ${e.raison}', style: textes.bodyMedium),
          for (final (String nom, String raison) in _manquees)
            Text('$nom · $raison', style: textes.bodyMedium),
        ],
        for (final Uint8List image in _apercus) ...<Widget>[
          Ecart.vMd,
          Image.memory(image),
        ],
        Ecart.vLg,
        Text(
          k.pasEncore(liste: papiersAVenir(t, widget.sujet).join(', ')),
          style: textes.bodySmall,
        ),
      ],
    );
  }
}
