// Les couvertures dessinees de l'academie, « Le jardin », choisies par le
// directeur le 23/12/2026 : six livres, une image chacun, la meme dans toutes
// les langues et dans les deux themes. L'image porte le titre arabe orne et une
// bande vide ; l'application y ecrit le nom du livre dans la langue de la
// personne. Consigne : `outils/couvertures/POUR-L-APPLICATION.md`.
//
// Les images sont des fichiers du site (`web/livres/couvertures/`), comme le
// texte du Coran. Leur nom porte leur empreinte : une image refaite change de
// nom. Un nom se corrige dans les textes, sans refaire l'image.

import '../i18n/strings.g.dart';
import '../livres/plateforme_livres_autre.dart'
    if (dart.library.js_interop) '../livres/plateforme_livres_web.dart'
    as plateforme;
import 'couverture_ressource.dart';
import 'library_resource.dart';

/// Un livre qui a sa couverture dessinee.
enum CouvertureLivre {
  /// Le Coran, le mushaf entier.
  moushaf('moushaf-3d88a922.webp'),

  /// Juz 'Amma en grands mots.
  amma('amma-e2b6e8ee.webp', numero: 1),

  /// Apprendre a lire.
  apprendre('apprendre-31dbdb83.webp', numero: 2),

  /// Les ablutions.
  ablutions('ablutions-f0f461c1.webp', numero: 3),

  /// La priere.
  priere('priere-f0fb8e40.webp', numero: 4),

  /// Les invocations quotidiennes.
  invocations('invocations-abeee9ac.webp', numero: 5);

  const CouvertureLivre(this.fichier, {this.numero});

  /// Le fichier de l'image, sous `web/livres/couvertures/`.
  final String fichier;

  /// Le rang du livre de classe dans ses identifiants (`c1a55e00-...`) ; `null`
  /// pour le Coran, qui se reconnait a son type.
  final int? numero;

  static const String _racine = 'c1a55e00-0000-4000-8000-';

  /// La couverture du document [id], ou `null` s'il n'est pas l'un des six.
  static CouvertureLivre? de({
    required String id,
    required TypeRessource type,
  }) {
    if (type == TypeRessource.quran) return moushaf;
    for (final CouvertureLivre c in values) {
      final int? n = c.numero;
      if (n != null && id == '$_racine${'$n'.padLeft(12, '0')}') return c;
    }
    return null;
  }

  /// Le chemin de l'image, sous `web/livres/`.
  String get image => 'couvertures/$fichier';

  /// Vrai quand la bande est claire : le nom s'y ecrit en violet.
  bool get bandeClaire => this == amma;

  /// Le nom dans la langue de la personne ; en arabe, une courte precision (le
  /// titre arabe est deja dans l'image).
  String get nom {
    final c = t.tc.bibliotheque.couvertures;
    return switch (this) {
      moushaf => c.moushaf,
      amma => c.amma,
      apprendre => c.apprendre,
      ablutions => c.ablutions,
      priere => c.priere,
      invocations => c.invocations,
    };
  }
}

/// L'adresse d'une image du site, sous `web/livres/`, ou `null` quand
/// l'application ne connait pas son site.
Uri? adresseImageDuSite(String chemin) =>
    plateforme.adresseFichierWeb('livres/$chemin');

/// Le cadre d'un document de sorte [sorte] : celui des livres, a sa couleur, un
/// medaillon vide, aucun mot (`outils/couvertures-documents/cadres.cjs`, sur la
/// branche claude/supports-vivants). Le nom du fichier porte son empreinte.
String cadreDocument(SorteDocument sorte) =>
    'cadres/${switch (sorte) {
      SorteDocument.document => 'document-f162e365.webp',
      SorteDocument.image => 'image-e949785b.webp',
      SorteDocument.audio => 'audio-53c1b4fd.webp',
      SorteDocument.video => 'video-fb9fe826.webp',
      SorteDocument.lien => 'lien-64b10989.webp',
    }}';

/// Les mots d'un document, dans la langue de la personne. Le serveur ne les
/// porte qu'en francais, ou la direction les ecrit : ils y priment. En anglais
/// et en arabe, les six livres de l'academie ont les leurs ; tout autre document
/// garde les siens. Le Coran se dit partout comme dans l'espace de l'eleve (son
/// edition).
typedef MotsDocument = ({
  String titre,
  String? description,

  /// Vrai quand ces mots sont ceux de l'application, pas un contenu depose.
  bool deLApplication,
});

/// Les mots du document [id].
MotsDocument motsDuDocument({
  required String id,
  required TypeRessource type,
  required String titre,
  String? description,
}) {
  final CouvertureLivre? livre = CouvertureLivre.de(id: id, type: type);
  if (LocaleSettings.currentLocale == AppLocale.fr) {
    return (
      titre: titre,
      description: livre == CouvertureLivre.moushaf
          ? t.apprendre.bibliotheque.coran.edition
          : description,
      deLApplication: false,
    );
  }
  final noms = t.livresClasse.titres;
  final textes = t.livresClasse.descriptions;
  final coran = t.apprendre.bibliotheque.coran;
  final (String, String?)? mots = switch (livre) {
    null => null,
    CouvertureLivre.moushaf => (coran.titre, coran.edition),
    CouvertureLivre.amma => (noms.coran, textes.coran),
    CouvertureLivre.apprendre => (noms.apprendre, textes.apprendre),
    CouvertureLivre.ablutions => (noms.ablutions, textes.ablutions),
    CouvertureLivre.priere => (noms.priere, textes.priere),
    CouvertureLivre.invocations => (noms.invocations, textes.invocations),
  };
  return (
    titre: mots?.$1 ?? titre,
    description: mots == null ? description : mots.$2,
    deLApplication: mots != null,
  );
}
