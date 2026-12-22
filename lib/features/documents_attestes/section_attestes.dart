// « Autres documents », sous la carte de membre : les engagements signes de la
// personne et le certificat d'inscription d'un eleve (lui-meme s'il est adulte,
// son tuteur, la direction). Rien ne s'affiche quand il n'y a rien a imprimer.
// La meme feuille sert au recu d'un paiement, depuis la page Paiements.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/capacites/port_paiements_foyer.dart' show PaiementFoyer;
import '../../core/documents/carte_membre.dart';
import '../../core/documents/documents_attestes.dart';
import '../../core/documents/impression.dart';
import '../../core/documents/sortie_papier.dart';
import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/tc_bibliotheque/contenu_arabe.dart' show contientArabe;
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/controle_segmente.dart';
import '../../core/widgets/groupe_reglages.dart';
import '../../core/widgets/section_header.dart';
import '../carte_membre/preparation_carte.dart' show motsCarteProvider;
import '../carte_membre/textes_carte.dart' show dateCarte;
// Le dessin (portes, QR, mise en pages) ne se charge qu'au moment de creer un
// document : la page Paiements et les fiches n'en portent pas le poids.
import 'dessin_attestes.dart' deferred as dessin;
import 'textes_attestes.dart';

/// Les cles de la section, pour les tests.
abstract final class ClesAttestes {
  /// La ligne de la fiche de l'eleve.
  static const Key fiche = ValueKey<String>('atteste-fiche');

  /// La ligne du certificat.
  static const Key certificat = ValueKey<String>('atteste-certificat');

  /// La ligne d'un engagement.
  static Key engagement(String sorte, String version) =>
      ValueKey<String>('atteste-$sorte-$version');

  /// « Télécharger le PDF ».
  static const Key pdf = ValueKey<String>('atteste-pdf');

  /// « Imprimer ».
  static const Key imprimer = ValueKey<String>('atteste-imprimer');
}

void _ouvrirFeuille(
  BuildContext context,
  String titre,
  List<LangueCarte> langues,
  Future<DocumentAtteste> Function(LangueCarte langue) emettre,
) => unawaited(
  AppBottomSheet.ouvrir<void>(
    context,
    titre: titre,
    gardeSaisie: false,
    constructeur: (BuildContext _) =>
        _FeuilleDocument(titre: titre, langues: langues, emettre: emettre),
  ),
);

/// Ce qui ouvre le recu de [paiement] ; `null` quand le serveur n'en a pas.
VoidCallback? ouvertureDuRecu(
  BuildContext context,
  WidgetRef ref,
  PaiementFoyer paiement,
) {
  final PortDocumentsAttestes? port = ref.watch(portDocumentsAttestesProvider);
  if (port == null || !paiement.justificatifDisponible) return null;
  return () => _ouvrirFeuille(
    context,
    t.documentsAttestes.recu.titre,
    LangueCarte.values,
    (LangueCarte l) => port.recu(paiementId: paiement.id, langue: l),
  );
}

/// Les autres documents de [personneId] ; [demandee] est nulle pour soi.
class SectionDocumentsAttestes extends ConsumerWidget {
  /// Cree la section.
  const SectionDocumentsAttestes({
    required this.personneId,
    required this.demandee,
    this.fiche,
    super.key,
  });

  /// Ouvre la fiche de l'eleve, pour la direction ; `null` ailleurs.
  final VoidCallback? fiche;

  /// La personne.
  final String personneId;

  /// Ce que la page a demande au serveur.
  final String? demandee;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DocumentsPersonne? d = ref
        .watch(documentsPersonneProvider(demandee))
        .value;
    final PortDocumentsAttestes? port = ref.watch(
      portDocumentsAttestesProvider,
    );
    final bool attestes = d != null && port != null && !d.estVide;
    if (!attestes && fiche == null) return const SizedBox.shrink();
    final k = t.documentsAttestes;
    void ouvrir(
      String titre,
      List<LangueCarte> langues,
      Future<DocumentAtteste> Function(LangueCarte langue) emettre,
    ) => _ouvrirFeuille(context, titre, langues, emettre);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.section),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SectionHeader(titre: k.section),
          Ecart.vMd,
          GroupeReglages(
            lignes: <LigneRubrique>[
              if (fiche case final VoidCallback ouvrirFiche)
                LigneRubrique(
                  cle: ClesAttestes.fiche,
                  icone: AppIcons.personne,
                  libelle: t.fichePartage.ligne,
                  legende: t.fichePartage.ligneDetail,
                  onPress: ouvrirFiche,
                ),
              if (attestes && d.certificat)
                if (d.classe case final String classe)
                  LigneRubrique(
                    cle: ClesAttestes.certificat,
                    icone: AppIcons.dossiers,
                    libelle: k.certificat.titre,
                    legende: k.certificat.detail(classe: classe),
                    onPress: () => ouvrir(
                      k.certificat.titre,
                      LangueCarte.values,
                      (LangueCarte l) =>
                          port.certificat(eleveId: personneId, langue: l),
                    ),
                  )
                else
                  // Une ligne qui informe : rien a presser, rien de grise.
                  LigneRubrique(
                    cle: ClesAttestes.certificat,
                    icone: AppIcons.dossiers,
                    libelle: k.certificat.titre,
                    legende: k.certificat.sansClasse,
                  ),
              if (attestes)
                for (final EngagementSigne e in d.engagements)
                  _ligneEngagement(e, port, ouvrir),
            ],
          ),
        ],
      ),
    );
  }

  LigneRubrique _ligneEngagement(
    EngagementSigne e,
    PortDocumentsAttestes port,
    void Function(
      String titre,
      List<LangueCarte> langues,
      Future<DocumentAtteste> Function(LangueCarte langue) emettre,
    )
    ouvrir,
  ) {
    final k = t.documentsAttestes.engagement;
    final String titre = titreEngagement(t, e.sorte);
    final String date = dateCarte(t, e.signeLe.toLocal());
    if (e.langues.isEmpty) {
      return LigneRubrique(
        cle: ClesAttestes.engagement(e.sorte, e.version),
        icone: AppIcons.fichierPdf,
        libelle: titre,
        legende: k.sansTexte(date: date, version: e.version),
      );
    }
    return LigneRubrique(
      cle: ClesAttestes.engagement(e.sorte, e.version),
      icone: AppIcons.fichierPdf,
      libelle: titre,
      legende: k.detail(date: date, version: e.version),
      onPress: () => ouvrir(
        titre,
        e.langues,
        (LangueCarte l) => port.engagement(
          personneId: personneId,
          sorte: e.sorte,
          version: e.version,
          langue: l,
        ),
      ),
    );
  }
}

/// La langue du document, puis le PDF ou l'imprimante.
class _FeuilleDocument extends ConsumerStatefulWidget {
  const _FeuilleDocument({
    required this.titre,
    required this.langues,
    required this.emettre,
  });

  final String titre;
  final List<LangueCarte> langues;
  final Future<DocumentAtteste> Function(LangueCarte langue) emettre;

  @override
  ConsumerState<_FeuilleDocument> createState() => _EtatFeuilleDocument();
}

class _EtatFeuilleDocument extends ConsumerState<_FeuilleDocument> {
  late LangueCarte _langue = widget.langues.firstWhere(
    (LangueCarte l) => l.name == LocaleSettings.currentLocale.languageCode,
    orElse: () => widget.langues.first,
  );
  Key? _enCours;

  Future<void> _sortir(Key geste) async {
    if (_enCours != null) return;
    setState(() => _enCours = geste);
    final AvisEphemereControleur avis = ref.read(avisEphemereProvider.notifier);
    final k = t.documentsAttestes;
    try {
      final DocumentAtteste d = await widget.emettre(_langue);
      final Traductions mots = await ref.read(
        motsCarteProvider((
          langue: d.langue,
          arabe:
              d.langue == LangueCarte.ar ||
              contientArabe('${d.nomComplet} ${d.texte ?? ''}'),
        )).future,
      );
      if (!mounted) return;
      await dessin.loadLibrary();
      if (!mounted) return;
      final PapierASortir papier = dessin.papierDe(
        d,
        mots,
        titre: '${widget.titre}, ${d.nomComplet}',
      );
      if (geste == ClesAttestes.pdf) {
        final bool fait = await enregistrerEnPdf(
          ref,
          papier,
          nom: 'rewayah-${d.fait('matricule')}-${d.codeLisible}.pdf',
        );
        if (fait) avis.reussite(k.fait.pdf);
      } else {
        await imprimerPapier(ref, papier);
        avis.reussite(k.fait.impression);
      }
    } on Object catch (e) {
      avis.echec(switch (e) {
        CarteRefusee(raison: RefusCarte.acces) => k.echec.acces,
        CarteRefusee(raison: RefusCarte.pasMembre) => k.echec.introuvable,
        CarteRefusee(raison: RefusCarte.tropDeCartes) => k.echec.trop,
        _ => k.echec.panne,
      });
    } finally {
      if (mounted) setState(() => _enCours = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = t.documentsAttestes;
    final TextTheme textes = Theme.of(context).textTheme;
    final langues = t.carteMembre.langues;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (widget.langues.length > 1) ...<Widget>[
          Text(k.langue, style: textes.titleSmall),
          Ecart.vSm,
          ControleSegmente<LangueCarte>(
            rectangle: true,
            valeur: _langue,
            segments: <Segment<LangueCarte>>[
              for (final LangueCarte l in widget.langues)
                Segment<LangueCarte>(
                  valeur: l,
                  libelle: switch (l) {
                    LangueCarte.fr => langues.fr,
                    LangueCarte.en => langues.en,
                    LangueCarte.ar => langues.ar,
                  },
                ),
            ],
            onChange: (LangueCarte l) => setState(() => _langue = l),
          ),
          Ecart.vXl,
        ],
        ActionPrincipale(
          key: ClesAttestes.pdf,
          libelle: k.pdf,
          enCours: _enCours == ClesAttestes.pdf,
          onPress: () => unawaited(_sortir(ClesAttestes.pdf)),
        ),
        if (ref.watch(imprimerPagesProvider) != null) ...<Widget>[
          Ecart.vMd,
          ActionPrincipale(
            key: ClesAttestes.imprimer,
            libelle: k.imprimer,
            niveau: NiveauAction.secondaire,
            enCours: _enCours == ClesAttestes.imprimer,
            onPress: () => unawaited(_sortir(ClesAttestes.imprimer)),
          ),
        ],
        Ecart.vLg,
        Text(
          k.code,
          style: AppPalette.of(context).inkMuted
              .applyTo(textes.bodyMedium ?? const TextStyle()),
        ),
      ],
    );
  }
}
