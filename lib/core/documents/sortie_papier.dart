// Du dessin au papier : peindre les pages une a une, puis les ecrire en PDF ou
// les envoyer a l'imprimante. Une seule marche pour les listes et les documents
// attestes.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../tc_telechargement/port_enregistrement_fichier.dart';
import 'ecrivain_pdf.dart';
import 'format_page.dart';
import 'impression.dart';
import 'rendu_hors_ecran.dart';

/// Les pages a sortir.
@immutable
class PapierASortir {
  /// Cree le papier.
  const PapierASortir({
    required this.pages,
    required this.page,
    required this.format,
    required this.titre,
    required this.langue,
    required this.creeLe,
  });

  /// Leur nombre.
  final int pages;

  /// La page [i], a partir de 0. Ses images sont decodees, ses polices pretes.
  final Widget Function(int i) page;

  /// Leur taille.
  final FormatPage format;

  /// Le titre du fichier et de la fenetre d'impression.
  final String titre;

  /// La langue des mots (`fr`).
  final String langue;

  /// La date ecrite dans le fichier.
  final DateTime creeLe;
}

/// Ecrit [papier] en PDF sous le nom [nom]. Vrai si le fichier est parti ; faux
/// si la personne a ferme la boite d'enregistrement. [onPage] dit la page en
/// preparation, a partir de 1.
Future<bool> enregistrerEnPdf(
  WidgetRef ref,
  PapierASortir papier, {
  required String nom,
  ValueChanged<int>? onPage,
}) async {
  final PeindrePage peindre = ref.read(peindrePageProvider);
  final PortEnregistrementFichier fichiers = ref.read(
    portEnregistrementFichierProvider,
  );
  final Uint8List pdf = await ecrirePdfPageParPage(
    nombre: papier.pages,
    page: (int i) async {
      final PagePeinte p = await _peindre(peindre, papier, i, onPage);
      final Uint8List rvb = await p.enRvb();
      final PagePdf page = PagePdf(
        largeurMm: papier.format.largeurMm,
        hauteurMm: papier.format.hauteurMm,
        largeur: p.largeur,
        hauteur: p.hauteur,
        rvb: rvb,
      );
      p.fermer();
      return page;
    },
    titre: papier.titre,
    langue: papier.langue,
    creeLe: papier.creeLe,
  );
  final String? place = await fichiers.enregistrerCopie(
    octets: pdf,
    nomFichierPropose: nom,
    typeMime: 'application/pdf',
  );
  // Hors du web, `null` est la fermeture de la boite : aucun message.
  return place != null || kIsWeb;
}

/// Ouvre la fenetre d'impression sur [papier].
Future<void> imprimerPapier(
  WidgetRef ref,
  PapierASortir papier, {
  ValueChanged<int>? onPage,
}) async {
  final PeindrePage peindre = ref.read(peindrePageProvider);
  final ImprimerPages imprimer = ref.read(imprimerPagesProvider)!;
  final List<PageImprimee> feuilles = <PageImprimee>[];
  for (int i = 0; i < papier.pages; i++) {
    final PagePeinte p = await _peindre(peindre, papier, i, onPage);
    feuilles.add(PageImprimee(png: await p.enPng(), format: papier.format));
    p.fermer();
  }
  await imprimer(feuilles, papier.titre);
}

Future<PagePeinte> _peindre(
  PeindrePage peindre,
  PapierASortir papier,
  int i,
  ValueChanged<int>? onPage,
) async {
  onPage?.call(i + 1);
  // Laisse l'attente paraitre avant le calcul.
  await WidgetsBinding.instance.endOfFrame;
  return peindre(
    papier.page(i),
    taille: papier.format.taille,
    echelle: papier.format.echellePour(200),
    // Chaque page porte son propre sens de lecture.
    sens: TextDirection.ltr,
  );
}
