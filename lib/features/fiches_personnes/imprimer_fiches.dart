// « Imprimer les fiches » de personnes choisies : un seul PDF, une page par
// personne. L'attente dit ou elle en est, et a la fin qui n'a pas pu etre
// imprime. Rien n'est envoye a personne.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/contrats/contrats.dart';
import '../../core/documents/habillage_papier.dart';
import '../../core/documents/liste_imprimee.dart';
import '../../core/documents/sortie_papier.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/partage_offre/lien_offre.dart' show sitePublicParDefaut;
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../carte_membre/dessin_carte.dart' show StylesCarte;
import '../carte_membre/textes_carte.dart' show mentionCarte;
import 'dessin_fiche.dart';
import 'lecture_fiches.dart';
import 'modele_fiche.dart';

export 'modele_fiche.dart' show TypeFiche;

/// Prepare et enregistre le PDF des fiches [type] des personnes [ids] (au plus
/// [plafondListe]). Les identifiants sont ceux des listes de la direction : le
/// profil pour un eleve et l'equipe, la candidature pour un enseignant, le
/// foyer pour une famille.
Future<void> imprimerFiches(
  BuildContext context,
  WidgetRef ref, {
  required TypeFiche type,
  required List<String> ids,
}) async {
  if (ids.isEmpty) return;
  await AppBottomSheet.ouvrir<void>(
    context,
    titre: t.papiers.impression.titre,
    libelleFermer: t.papiers.impression.fermer,
    constructeur: (BuildContext _) =>
        ImpressionFiches(type: type, ids: ids.take(plafondListe).toList()),
  );
}

/// Le signataire de la direction : celui du dernier contrat mis en vigueur, la
/// seule source ecrite ; aucun nom sinon.
Future<String?> _signataire(WidgetRef ref) async {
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

/// L'habillage d'une fiche : son service, la signature, le site au QR.
EnveloppePapier enveloppeFiche(
  FichePersonne f, {
  required DateTime date,
  required String? signataire,
}) {
  final p = t.papiers;
  final String jour = dateDuPapier(date);
  final String delivre = signataire == null
      ? p.leDate(date: jour)
      : p.responsableLe(nom: signataire, date: jour);
  return EnveloppePapier(
    service: f.service.nom(t),
    titre: f.nom,
    etiquette: f.etiquette,
    signature: '${p.directionGenerale} · $delivre',
    mention: mentionCarte(t),
    site: Uri.parse(sitePublicParDefaut).host,
    // Une fiche n'a pas de code de verification : le QR mene au site et le
    // dit.
    lien: Uri.parse(sitePublicParDefaut),
    legendeQr: p.qrSite,
    arabe: t.$meta.locale == AppLocale.ar,
  );
}

/// La page d'une fiche.
Widget pageFiche(
  FichePersonne f, {
  required DateTime date,
  required String? signataire,
}) {
  final EnveloppePapier e = enveloppeFiche(
    f,
    date: date,
    signataire: signataire,
  );
  final StylesPapier s = StylesPapier(
    arabe: e.arabe,
    base: StylesCarte(arabe: e.arabe),
  );
  return PagePapier(
    enveloppe: e,
    styles: s,
    corps: CorpsFiche(fiche: f, styles: s),
  );
}

/// La feuille d'attente et de compte rendu.
class ImpressionFiches extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const ImpressionFiches({
    required this.type,
    required this.ids,
    this.horloge = DateTime.now,
    super.key,
  });

  /// Le type.
  final TypeFiche type;

  /// Les personnes.
  final List<String> ids;

  /// L'instant courant.
  final DateTime Function() horloge;

  @override
  ConsumerState<ImpressionFiches> createState() => _ImpressionFichesState();
}

class _ImpressionFichesState extends ConsumerState<ImpressionFiches> {
  int _lues = 0;
  int _page = 0;
  int _pages = 0;
  bool _fini = false;
  bool _echec = false;
  final List<(String, RaisonRefus)> _manquees = <(String, RaisonRefus)>[];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_faire()));
  }

  Future<FichePersonne> _lire(String id) {
    final DateTime maintenant = widget.horloge();
    return switch (widget.type) {
      TypeFiche.eleve => lireFicheEleve(ref, id, maintenant: maintenant),
      TypeFiche.enseignant => lireFicheEnseignant(
        ref,
        id,
        maintenant: maintenant,
      ),
      // Famille et equipe : lot suivant.
      TypeFiche.famille ||
      TypeFiche.equipe => throw const RefusImpression(RaisonRefus.serveur),
    };
  }

  /// Note l'impression au journal du serveur, comme les listes.
  Future<void> _noter() async {
    final TypeListe? type = switch (widget.type) {
      TypeFiche.eleve => TypeListe.eleves,
      TypeFiche.enseignant => TypeListe.enseignants,
      TypeFiche.equipe => TypeListe.equipe,
      TypeFiche.famille => null,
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

  Future<void> _faire() async {
    final List<FichePersonne> fiches = <FichePersonne>[];
    try {
      await _noter();
      for (final (int i, String id) in widget.ids.indexed) {
        if (!mounted) return;
        try {
          fiches.add(await _lire(id));
        } on RefusImpression catch (r) {
          _manquees.add((
            r.nom ?? t.papiers.impression.rang(rang: i + 1),
            r.raison,
          ));
        } on Object {
          _manquees.add((
            t.papiers.impression.rang(rang: i + 1),
            RaisonRefus.lecture,
          ));
        }
        if (!mounted) return;
        setState(() => _lues = i + 1);
      }
      if (fiches.isNotEmpty) {
        final String? signataire = await _signataire(ref);
        if (!mounted) return;
        final DateTime date = widget.horloge();
        setState(() => _pages = fiches.length);
        await enregistrerEnPdf(
          ref,
          PapierASortir(
            pages: fiches.length,
            page: (int i) =>
                pageFiche(fiches[i], date: date, signataire: signataire),
            format: formatPapier,
            titre: t.papiers.impression.titre,
            langue: t.$meta.locale.languageCode,
            creeLe: date,
          ),
          nom: 'fiches-rewayah.pdf',
          onPage: (int p) {
            if (mounted) setState(() => _page = p);
          },
        );
      }
    } on Object {
      _echec = true;
    } finally {
      for (final FichePersonne f in fiches) {
        f.photo?.dispose();
      }
      _faites = fiches.length;
      if (mounted) setState(() => _fini = true);
    }
  }

  int _faites = 0;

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
    };
  }

  @override
  Widget build(BuildContext context) {
    final k = t.papiers.impression;
    final TextTheme textes = Theme.of(context).textTheme;
    final String phrase = !_fini
        ? (_page > 0
              ? k.ecriture(page: _page, total: _pages)
              : k.preparation(
                  fait: (_lues + 1).clamp(1, widget.ids.length),
                  total: widget.ids.length,
                ))
        : _echec
        ? k.echec
        : _faites == 0
        ? k.aucune
        : k.pret(n: _faites);
    return Column(
      key: const ValueKey<String>('impression-fiches'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Semantics(
          liveRegion: true,
          child: Text(phrase, style: textes.bodyLarge),
        ),
        if (!_fini) ...<Widget>[
          Ecart.vMd,
          LinearProgressIndicator(
            value: _page > 0 ? (_page - 1) / _pages : _lues / widget.ids.length,
          ),
        ],
        if (_fini && _manquees.isNotEmpty) ...<Widget>[
          Ecart.vLg,
          Text(k.manquees, style: textes.titleSmall),
          Ecart.vSm,
          for (final (String nom, RaisonRefus r) in _manquees)
            Text('$nom · ${_raison(r)}', style: textes.bodyMedium),
        ],
      ],
    );
  }
}
