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

import '../../core/admin/fiche_eleve_direction.dart';
import '../../core/contrats/contrats.dart';
import '../../core/documents/ecrivain_pdf.dart';
import '../../core/documents/habillage_papier.dart';
import '../../core/documents/impression.dart';
import '../../core/documents/liste_imprimee.dart';
import '../../core/documents/rendu_hors_ecran.dart';
import '../../core/documents/sortie_papier.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/partage_offre/port_partage_offre.dart';
import '../../core/tc_telechargement/port_enregistrement_fichier.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/choice_card_group.dart';
import '../../core/widgets/controle_segmente.dart';
import '../../core/widgets/lien_fleche.dart';
import '../fiches_personnes/imprimer_fiches.dart';
import '../fiches_personnes/lecture_fiches.dart';
import '../listes_imprimees/feuille_liste.dart' show ouvrirFeuilleListe;
import '../selection_personnes/actions_groupees.dart' show annoncerExclues;
import 'catalogue.dart';
import 'envoi_whatsapp.dart';
import 'papiers_prets.dart';

export 'catalogue.dart' show PapierExport, SujetExport;
export 'papiers_prets.dart';

/// Une personne cochee dont on sait deja que rien ne sortira.
typedef ExclueExport = ({String nom, String raison});

/// Ouvre la feuille « Exporter » de [sujet] pour [ids] (vide : toute la liste
/// filtree, portee par [liste]). [exclues] : les personnes cochees que
/// l'ecran sait deja sans papier, nommees avec leur raison. Une page qui n'est
/// pas de la direction donne ses propres [papiers], composes de ce qu'elle
/// montre, et ses [liens] vers les papiers qui ont leur page. [langue] : celle
/// du destinataire.
Future<void> ouvrirExporter(
  BuildContext context,
  WidgetRef ref, {
  required SujetExport sujet,
  required List<String> ids,
  SourceListe? liste,
  List<ExclueExport> exclues = const <ExclueExport>[],
  List<PapierPret> papiers = const <PapierPret>[],
  List<LienPapier> liens = const <LienPapier>[],
  AppLocale? langue,
}) async {
  // Rien d'autre que la liste a proposer (aucune case cochee, ou un sujet sans
  // papier par personne) : sa feuille s'ouvre tout de suite.
  if (liste != null &&
      papiers.isEmpty &&
      liens.isEmpty &&
      (ids.isEmpty || PapierExport.pour(sujet).isEmpty)) {
    final bool oui = await annoncerExclues(
      context,
      titre: t.exporter.titre,
      faisables: ids.isEmpty && exclues.isEmpty ? 1 : ids.length,
      exclues: exclues,
    );
    if (oui && context.mounted) await ouvrirFeuilleListe(context, liste);
    return;
  }
  await AppBottomSheet.ouvrir<void>(
    context,
    titre: t.exporter.titre,
    libelleFermer: t.commun.fermer,
    constructeur: (BuildContext _) => FeuilleExporter(
      sujet: sujet,
      ids: ids.take(plafondListe).toList(),
      liste: liste,
      exclues: exclues,
      papiers: papiers,
      liens: liens,
      langue: langue,
    ),
  );
}

/// Le bouton « Exporter » en haut de la page d'un sujet.
class BoutonExporter extends ConsumerWidget {
  /// Le bouton d'une page de la direction : les papiers du catalogue.
  const BoutonExporter({
    required this.sujet,
    required this.id,
    this.liens = const <LienPapier>[],
    super.key,
  }) : papiers = const <PapierPret>[],
       libelle = null;

  /// Le bouton d'une page qui donne ses propres papiers.
  const BoutonExporter.papiers({
    required this.papiers,
    this.liens = const <LienPapier>[],
    this.libelle,
    super.key,
  }) : sujet = SujetExport.eleve,
       id = null;

  /// Le sujet de la page.
  final SujetExport sujet;

  /// Son identifiant.
  final String? id;

  /// Les papiers de la page.
  final List<PapierPret> papiers;

  /// Les liens de la page.
  final List<LienPapier> liens;

  /// Le nom du bouton quand la page en dit un plus precis qu'« Exporter ».
  final String? libelle;

  /// La cle du bouton.
  static const Key cle = ValueKey<String>('exporter');

  @override
  Widget build(BuildContext context, WidgetRef ref) => LienFleche(
    key: cle,
    libelle: libelle ?? t.exporter.titre,
    onPress: () => unawaited(
      ouvrirExporter(
        context,
        ref,
        sujet: sujet,
        ids: <String>[?id],
        papiers: papiers,
        liens: liens,
      ),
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
    this.papiers = const <PapierPret>[],
    this.liens = const <LienPapier>[],
    this.langue,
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

  /// Les papiers de la page.
  final List<PapierPret> papiers;

  /// Les liens de la page.
  final List<LienPapier> liens;

  /// La langue proposee d'abord.
  final AppLocale? langue;

  /// L'instant courant.
  final DateTime Function() horloge;

  @override
  ConsumerState<FeuilleExporter> createState() => _FeuilleExporterState();
}

class _FeuilleExporterState extends ConsumerState<FeuilleExporter> {
  late final List<PapierPret> _papiers = widget.papiers.isNotEmpty
      ? widget.papiers
      : widget.ids.isEmpty
      ? const <PapierPret>[]
      : <PapierPret>[
          for (final PapierExport p in PapierExport.pour(widget.sujet))
            PapierPret(
              cle: p.name,
              nom: p.nom,
              service: p.service,
              preparer: () => _preparer(p),
            ),
        ];
  late PapierPret? _papier = _papiers.firstOrNull;

  /// La langue touchee dans la feuille ; sinon celle du destinataire quand
  /// elle est connue, sinon celle de l'ecran.
  AppLocale? _choisie;
  AppLocale? _duDestinataire;
  AppLocale get _langue =>
      _choisie ??
      widget.langue ??
      _duDestinataire ??
      LocaleSettings.currentLocale;
  _Geste? _enCours;
  int _fait = 0;
  String? _phrase;
  final List<(String, String)> _manquees = <(String, String)>[];
  final List<Uint8List> _apercus = <Uint8List>[];

  Future<FicheLue> _lire(PapierExport p, String id) async {
    final DateTime m = widget.horloge();
    switch (p) {
      case PapierExport.ficheEleve:
        return lireFicheEleve(ref, id, maintenant: m);
      case PapierExport.emploiEleve:
        final FicheLue f = await lireFicheEleve(ref, id, maintenant: m);
        emploiDuTemps(f());
        return () => emploiDuTemps(f());
      case PapierExport.votreEnseignant:
        return lireVotreEnseignant(ref, id, maintenant: m);
      case PapierExport.nouvelEleve:
        return lireNouvelEleve(ref, id, maintenant: m);
      case PapierExport.ficheEnseignant:
        return lireFicheEnseignant(ref, id, maintenant: m);
      case PapierExport.emploiEnseignant:
        final FicheLue f = await lireFicheEnseignant(ref, id, maintenant: m);
        emploiDuTemps(f());
        return () => emploiDuTemps(f());
    }
  }

  /// Les fiches de la direction, une page par personne ; les manquees sont
  /// nommees.
  Future<PagesPapier> _preparer(PapierExport p) async {
    final List<FicheLue> fiches = <FicheLue>[];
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
    final String? signataire = await _signataire();
    final DateTime date = widget.horloge();
    return <Widget Function()>[
      for (final FicheLue f in fiches)
        () => pageFiche(f(), date: date, signataire: signataire),
    ];
  }

  /// La feuille de la fiche de [eleve], pour l'envoi a sa famille.
  Future<Uint8List> _imageFiche(String eleve) async {
    await _langue.build();
    final FicheLue f = await _lire(PapierExport.ficheEleve, eleve);
    final String? signataire = await _signataire();
    final DateTime date = widget.horloge();
    final PagePeinte peinte = await _peindre(
      () => pageFiche(f(), date: date, signataire: signataire),
      200,
    );
    final Uint8List png = await peinte.enPng();
    peinte.fermer();
    return png;
  }

  /// Note au journal du serveur, comme les listes.
  Future<void> _noter() async {
    if (widget.papiers.isNotEmpty) return;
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

  /// Peint [page] dans la langue choisie. La page se compose et se met en page
  /// sans rendre la main : la langue de l'ecran est remise aussitot, il ne
  /// change pas.
  Future<PagePeinte> _peindre(Widget Function() page, double ppp) async {
    final PeindrePage peindre = ref.read(peindrePageProvider);
    await WidgetsBinding.instance.endOfFrame;
    final AppLocale ecran = LocaleSettings.currentLocale;
    final Future<PagePeinte> fin;
    LocaleSettings.setLocaleSync(_langue);
    try {
      fin = peindre(
        page(),
        taille: formatPapier.taille,
        echelle: formatPapier.echellePour(ppp),
        sens: TextDirection.ltr,
      );
    } finally {
      LocaleSettings.setLocaleSync(ecran);
    }
    return fin;
  }

  Future<void> _faire(_Geste geste) async {
    final PapierPret? p = _papier;
    if (p == null || _enCours != null) return;
    setState(() {
      _enCours = geste;
      _fait = 0;
      _phrase = null;
      _apercus.clear();
      _manquees.clear();
    });
    String? phrase;
    try {
      if (geste != _Geste.voir) await _noter();
      // La langue choisie est chargee avant la composition.
      await _langue.build();
      if (p.fichier case final fichier?) {
        final f = await fichier();
        if (!mounted) return;
        if (await enregistrerEnPdf(ref, f.papier, nom: f.nom)) {
          phrase = t.papiers.impression.pret(n: f.papier.pages);
        }
      } else {
        final PagesPapier pages = await p.preparer();
        if (!mounted) return;
        phrase = pages.isEmpty
            ? t.papiers.impression.aucune
            : await _sortir(geste, p, pages);
      }
    } on PapierImpossible catch (e) {
      phrase = e.raison();
    } on RefusImpression catch (r) {
      phrase = <String>[?r.nom, _raison(r.raison)].join(t.exporter.separateur);
    } on Object {
      phrase = t.papiers.impression.echec;
    }
    if (!mounted) return;
    setState(() {
      _enCours = null;
      _phrase = phrase;
    });
  }

  Future<String?> _sortir(_Geste geste, PapierPret p, PagesPapier pages) async {
    final String titre = p.nom(t);
    switch (geste) {
      case _Geste.telecharger:
        final Uint8List pdf = await ecrirePdfPageParPage(
          nombre: pages.length,
          page: (int i) async {
            final PagePeinte peinte = await _peindre(pages[i], 200);
            final PagePdf page = PagePdf(
              largeurMm: formatPapier.largeurMm,
              hauteurMm: formatPapier.hauteurMm,
              largeur: peinte.largeur,
              hauteur: peinte.hauteur,
              rvb: await peinte.enRvb(),
            );
            peinte.fermer();
            return page;
          },
          titre: titre,
          langue: _langue.languageCode,
          creeLe: widget.horloge(),
        );
        final String? place = await ref
            .read(portEnregistrementFichierProvider)
            .enregistrerCopie(
              octets: pdf,
              nomFichierPropose: 'rewayah-${p.cle}.pdf',
              typeMime: 'application/pdf',
            );
        return place != null || kIsWeb
            ? t.papiers.impression.pret(n: pages.length)
            : null;
      case _Geste.imprimer:
        final List<PageImprimee> feuilles = <PageImprimee>[];
        for (final Widget Function() page in pages) {
          final PagePeinte peinte = await _peindre(page, 200);
          feuilles.add(
            PageImprimee(png: await peinte.enPng(), format: formatPapier),
          );
          peinte.fermer();
        }
        await ref.read(imprimerPagesProvider)!(feuilles, titre);
        return t.exporter.impressionOuverte;
      case _Geste.voir:
        for (final Widget Function() page in pages) {
          final PagePeinte peinte = await _peindre(page, 100);
          _apercus.add(await peinte.enPng());
          peinte.fermer();
        }
        return null;
      case _Geste.partager:
        final PagePeinte peinte = await _peindre(pages.first, 200);
        final Uint8List png = await peinte.enPng();
        peinte.fermer();
        final IssuePartage issue = await ref
            .read(portPartageOffreProvider)
            .partager(
              png: png,
              nomFichier: 'rewayah-${p.cle}.png',
              titre: titre,
              texte: titre,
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
    final PapierPret? papier = _papier;
    final SourceListe? liste = widget.liste;
    final bool imprimable = ref.watch(imprimerPagesProvider) != null;
    final bool partageable =
        widget.ids.length <= 1 &&
        ref.watch(portPartageOffreProvider).niveau == NiveauPartage.image;
    final _Geste? enCours = _enCours;
    final int total = widget.ids.isEmpty ? 1 : widget.ids.length;
    // La fiche d'un seul eleve, ouverte depuis sa page : ce papier va a sa
    // famille (sauf « Votre nouvel eleve », qui va a l'enseignant).
    final String? eleve =
        widget.papiers.isEmpty &&
            widget.sujet == SujetExport.eleve &&
            widget.ids.length == 1
        ? widget.ids.single
        : null;
    _duDestinataire =
        eleve == null || papier?.cle == PapierExport.nouvelEleve.name
        ? null
        : langueDuDestinataire(
            ref
                .watch(ficheEleveDirectionProvider(eleve))
                .value
                ?.langueCommunication,
          );

    Widget bouton(_Geste g, String libelle, {bool principal = false}) =>
        ActionPrincipale(
          key: ValueKey<String>('exporter-${g.name}'),
          libelle: libelle,
          niveau: principal ? NiveauAction.principale : NiveauAction.secondaire,
          affirmee: principal,
          enCours: enCours == g,
          onPress: () => unawaited(_faire(g)),
        );

    void changer(VoidCallback c) => setState(() {
      c();
      _phrase = null;
      _manquees.clear();
      _apercus.clear();
    });

    return Column(
      key: const ValueKey<String>('feuille-exporter'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (_papiers.isNotEmpty)
          // Tous les papiers se voient, l'un sous l'autre : rien a faire
          // defiler de cote pour en trouver un.
          ChoiceCardGroup(
            autoriserSaisieLibre: false,
            compacte: true,
            valeurInitiale: ReponseChoix(valeurs: <String>{?papier?.cle}),
            options: <OptionChoix>[
              for (final PapierPret p in _papiers)
                OptionChoix(
                  cle: ValueKey<String>('exporter-papier-${p.cle}'),
                  valeur: p.cle,
                  libelle: p.nom(t),
                ),
            ],
            onChange: (ReponseChoix r) {
              for (final PapierPret p in _papiers) {
                if (r.valeurs.contains(p.cle)) changer(() => _papier = p);
              }
            },
          ),
        if (papier?.fichier != null) ...<Widget>[
          Ecart.vSm,
          Text(papier!.service.nom(t), style: textes.bodyMedium),
          Ecart.vMd,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: bouton(_Geste.telecharger, k.telecharger, principal: true),
          ),
        ] else if (papier != null) ...<Widget>[
          Ecart.vSm,
          Text(papier.service.nom(t), style: textes.bodyMedium),
          Ecart.vSm,
          // La langue du papier, celle du destinataire d'abord.
          ControleSegmente<AppLocale>(
            rectangle: true,
            valeur: _langue,
            segments: <Segment<AppLocale>>[
              for (final (AppLocale l, String nom) in <(AppLocale, String)>[
                (AppLocale.fr, t.commun.langue.francais),
                (AppLocale.ar, t.commun.langue.arabe),
                (AppLocale.en, t.commun.langue.anglais),
              ])
                Segment<AppLocale>(
                  cle: ValueKey<String>('exporter-langue-${l.languageCode}'),
                  valeur: l,
                  libelle: nom,
                ),
            ],
            onChange: (AppLocale l) => changer(() => _choisie = l),
          ),
          Ecart.vMd,
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.sm,
            children: <Widget>[
              bouton(_Geste.telecharger, k.telecharger, principal: true),
              bouton(_Geste.voir, k.voir),
              if (imprimable) bouton(_Geste.imprimer, k.imprimer),
              if (partageable) bouton(_Geste.partager, k.partager),
            ],
          ),
          if (eleve != null && papier.cle == PapierExport.ficheEleve.name)
            EnvoiWhatsappPapier(
              key: ValueKey<String>('whatsapp-${_langue.languageCode}'),
              eleveId: eleve,
              image: () => _imageFiche(eleve),
            ),
        ],
        if (liste != null) ...<Widget>[
          Ecart.vMd,
          LienFleche(
            key: const ValueKey<String>('exporter-liste'),
            libelle: k.liste,
            onPress: () => unawaited(ouvrirFeuilleListe(context, liste)),
          ),
        ],
        for (final LienPapier l in widget.liens) ...<Widget>[
          Ecart.vSm,
          LienFleche(
            key: ValueKey<String>('exporter-lien-${l.cle}'),
            libelle: l.libelle,
            onPress: () {
              Navigator.of(context).pop();
              l.ouvrir();
            },
          ),
        ],
        if (enCours != null) ...<Widget>[
          Ecart.vMd,
          Text(
            t.papiers.impression.preparation(
              fait: (_fait + 1).clamp(1, total),
              total: total,
            ),
            style: textes.bodyMedium,
          ),
          Ecart.vXs,
          LinearProgressIndicator(
            value: widget.ids.length > 1 ? _fait / total : null,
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
        if (widget.papiers.isEmpty && widget.ids.isNotEmpty) ...<Widget>[
          Ecart.vLg,
          Text(
            k.pasEncore(liste: papiersAVenir(t, widget.sujet).join(', ')),
            style: textes.bodySmall,
          ),
        ],
      ],
    );
  }
}
