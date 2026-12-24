import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../coran/service_coran.dart';
import '../livres/chargeur_livres.dart' show EchecLivre;
import 'port_corpus_coran.dart';
import 'recherche_au_son.dart';
import 'recherche_texte_coran.dart';

/// Le nombre de juz du mushaf.
const int nombreDeJuz = 30;

/// Le nombre de sourates du Coran.
const int nombreDeSourates = 114;

/// L'adaptateur LECTURE SEULE au-dessus de `ServiceCoran`.
///
/// **Il n'ouvre aucune seconde voie vers le corpus.** Tout passe par le service
/// existant, qui est PROTECTED : ce fichier traduit ses types en types de
/// contrat et rien d'autre. Un `SupabaseClient` n'apparait pas ici, et ne doit
/// jamais y apparaitre -- ce serait le second service de lecture du Coran que
/// `TEACHING_CORE_EXISTING_MAPPING.md` section 9.3 interdit.
class CorpusDepuisServiceCoran implements PortCorpusCoran {
  /// Cree l'adaptateur.
  CorpusDepuisServiceCoran(this._service);

  final ServiceCoran _service;

  /// Les sourates, resolues une fois : la liste ne change jamais en cours
  /// d'usage, et la recherche par nom la relit a chaque frappe.
  List<SourateVM>? _souratesEnCache;

  @override
  Future<List<SourateVM>> sourates() async {
    final List<SourateVM>? deja = _souratesEnCache;
    if (deja != null) {
      return deja;
    }
    final List<Sourate>? lues = await _service.sourates();
    if (lues == null) {
      // `null` cote service veut dire « je ne sais pas », pas « aucune
      // sourate ». Le contrat de port rend une liste non nullable : la seule
      // traduction honnete de l'ignorance est donc l'exception.
      throw const EchecCorpusCoran('liste des sourates illisible');
    }
    final List<SourateVM> converties = lues
        .map(
          (Sourate s) => SourateVM(
            numero: s.numero,
            nomArabe: s.nomArabe,
            nomTranslittere: s.nomTranslittere,
            mecquoise: s.mecquoise,
            nombreVersets: s.nombreVersets,
          ),
        )
        .toList(growable: false);
    _souratesEnCache = converties;
    return converties;
  }

  @override
  Future<PageCorpus?> page(int numeroPage) async {
    if (numeroPage < 1 || numeroPage > pagesMushafMedine) {
      return null;
    }
    final PageCoran? lue;
    try {
      lue = await _service.page(numeroPage);
    } on EchecLivre catch (erreur) {
      // La cause suit l'echec jusqu'a l'ecran.
      throw EchecCorpusCoran(
        'page $numeroPage illisible : ${erreur.raison}',
        cause: erreur.motif,
        statut: erreur.statut,
      );
    }
    if (lue == null) {
      throw EchecCorpusCoran('page $numeroPage illisible');
    }
    return _convertir(lue);
  }

  @override
  Future<PageCorpus?> pageDeAyah({
    required int sourate,
    required int ayah,
  }) async {
    final int? numero = await _service.pageDe(sourate, ayah);
    if (numero == null) {
      return null;
    }
    return page(numero);
  }

  @override
  Future<int?> pageDeDebutDeSourate(int sourate) {
    if (sourate < 1 || sourate > 114) {
      return Future<int?>.value();
    }
    // La page de debut d'une sourate, c'est la page de son premier verset.
    // Elle se LIT dans le corpus ; aucune formule ne la donne.
    return _service.pageDe(sourate, 1);
  }

  @override
  Future<int?> pageDeDebutDeJuz(int juz) async {
    // Un juz hors bornes n'a simplement aucune ligne : `null` traverse
    // naturellement.
    final ({int sourate, int verset})? debut = await _service.debutDeJuz(juz);
    if (debut == null) {
      return null;
    }
    return _service.pageDe(debut.sourate, debut.verset);
  }

  @override
  Future<List<ResultatRechercheCoran>> rechercher(String requete) async {
    final String propre = _chiffresLatins(requete.trim());
    if (propre.isEmpty) {
      return const <ResultatRechercheCoran>[];
    }

    final List<ResultatRechercheCoran> resultats = <ResultatRechercheCoran>[];

    final ({int sourate, int ayah})? reference =
        lireReference(propre) ??
        lireReference(propre.replaceFirst(_avantReference, '')) ??
        await _referenceParNom(propre);
    if (reference != null) {
      final int? page = await _service.pageDe(
        reference.sourate,
        reference.ayah,
      );
      if (page != null) {
        resultats.add(
          ResultatRechercheCoran(
            type: TypeResultatRecherche.reference,
            page: page,
            libelle: '${reference.sourate}:${reference.ayah}',
            sourate: reference.sourate,
            ayah: reference.ayah,
          ),
        );
      }
      return resultats;
    }

    final int? juz =
        lireNombreApresMot(propre, 'juz') ??
        _nombreAvecMot(propre, _motJuz) ??
        _juzParSonNom(propre);
    if (juz != null) {
      // « juz 40 » : il n'existe pas, et ce n'est pas un mot a chercher.
      if (juz < 1 || juz > nombreDeJuz) return resultats;
      final int? page = await pageDeDebutDeJuz(juz);
      if (page != null) {
        resultats.add(
          ResultatRechercheCoran(
            type: TypeResultatRecherche.juz,
            page: page,
            libelle: 'Juz $juz',
            juz: juz,
          ),
        );
      }
      return resultats;
    }

    final int? pageDemandee =
        lireNombreApresMot(propre, 'page') ?? _nombreAvecMot(propre, _motPage);
    if (pageDemandee != null) {
      if (pageDemandee >= 1 && pageDemandee <= pagesMushafMedine) {
        resultats.add(
          ResultatRechercheCoran(
            type: TypeResultatRecherche.page,
            page: pageDemandee,
            libelle: 'Page $pageDemandee',
          ),
        );
      }
      return resultats;
    }

    // « sourate 18 » ne laisse aucun doute : la sourate, et pas la page 18.
    final RegExpMatch? titre = _titrePuisNombre.firstMatch(propre);
    final int? nombre = int.tryParse(titre?.group(1) ?? propre);
    if (nombre != null) {
      // Un nombre nu est ambigu : « 18 » peut vouloir dire la sourate 18 ou la
      // page 18. On propose les deux plutot que de choisir a la place du
      // lecteur, dans l'ordre ou il les cherche le plus souvent.
      if (nombre >= 1 && nombre <= 114) {
        final int? page = await pageDeDebutDeSourate(nombre);
        final List<SourateVM> toutes = await sourates();
        final SourateVM? sourate = _sourateParNumero(toutes, nombre);
        if (page != null && sourate != null) {
          resultats.add(
            ResultatRechercheCoran(
              type: TypeResultatRecherche.sourate,
              page: page,
              libelle: '${sourate.numero}. ${sourate.nomTranslittere}',
              sourate: sourate.numero,
            ),
          );
        }
      }
      if (titre == null && nombre >= 1 && nombre <= pagesMushafMedine) {
        resultats.add(
          ResultatRechercheCoran(
            type: TypeResultatRecherche.page,
            page: nombre,
            libelle: 'Page $nombre',
          ),
        );
      }
      return resultats;
    }

    // Le nom d'une sourate, puis le texte : en lettres arabes, les deux.
    final List<SourateVM> nommees = await _souratesNommees(propre);
    for (final SourateVM s in nommees.take(_maxResultats)) {
      final int? page = await pageDeDebutDeSourate(s.numero);
      if (page == null) {
        continue;
      }
      resultats.add(
        ResultatRechercheCoran(
          type: TypeResultatRecherche.sourate,
          page: page,
          libelle: '${s.numero}. ${s.nomTranslittere}',
          sourate: s.numero,
        ),
      );
    }
    if (!_titreSourate.hasMatch(propre)) {
      final bool arabe = _lettreArabe.hasMatch(propre);
      if (_ayatAlKursi.contains(CleArabe.proche(propre)) ||
          _ayatAlKursiLatin.hasMatch(propre)) {
        final int? page = await _service.pageDe(2, 255);
        if (page != null) {
          resultats.add(
            ResultatRechercheCoran(
              type: TypeResultatRecherche.reference,
              page: page,
              libelle: '2:255',
              sourate: 2,
              ayah: 255,
            ),
          );
        }
        return resultats;
      }
      final RechercheTexteCoran index = await _indexTexte();
      final VersetsTrouves trouves = await (arabe
          ? index.chercher(propre)
          : index.chercherAuSon(propre));
      for (final (VersetCorpus v, bool approchant) in <(VersetCorpus, bool)>[
        for (final VersetCorpus v in trouves.exacts) (v, false),
        for (final VersetCorpus v in trouves.proches) (v, true),
      ]) {
        resultats.add(
          ResultatRechercheCoran(
            type: TypeResultatRecherche.texte,
            page: v.pageNumero,
            libelle: v.reference,
            sourate: v.sourate,
            ayah: v.numero,
            texte: v.texte,
            approchant: approchant,
          ),
        );
      }
    }
    return resultats;
  }

  /// L'index du texte, construit a la premiere recherche dans le texte. Un
  /// echec n'est pas garde : la recherche suivante relit.
  Future<RechercheTexteCoran>? _index;

  Future<RechercheTexteCoran> _indexTexte() => _index ??=
      RechercheTexteCoran.depuis(
        (int premiere, int derniere) => Future.wait(<Future<PageCorpus?>>[
          for (int p = premiere; p <= derniere; p++) page(p),
        ]),
        nombrePages: pagesMushafMedine,
      ).onError<Object>((Object erreur, StackTrace trace) {
        _index = null;
        Error.throwWithStackTrace(erreur, trace);
      });

  /// Les sourates que [requete] nomme, en arabe ou en lettres latines ; celle
  /// dont le nom est exactement celui-la d'abord.
  Future<List<SourateVM>> _souratesNommees(String requete) async {
    final List<SourateVM> toutes = await sourates();
    if (_lettreArabe.hasMatch(requete)) {
      final String cle = CleArabe.proche(
        requete.replaceFirst(_titreSourate, ''),
      );
      final List<SourateVM> proches = _parNom(
        toutes,
        cle,
        (SourateVM s) => CleArabe.proche(s.nomArabe),
        3,
      );
      return proches.isNotEmpty
          ? proches
          : _parNom(
              toutes,
              CleArabe.large(cle),
              (SourateVM s) => CleArabe.large(CleArabe.proche(s.nomArabe)),
              3,
            );
    }
    return (_noms ??= NomsDesSourates(toutes)).chercher(requete);
  }

  NomsDesSourates? _noms;

  /// Le nom entier d'abord, puis ceux qui contiennent [cle] ; un bout de moins
  /// de [lettres] lettres designerait trop de sourates.
  static List<SourateVM> _parNom(
    List<SourateVM> toutes,
    String cle,
    String Function(SourateVM) nom,
    int lettres,
  ) => cle.isEmpty
      ? const <SourateVM>[]
      : <SourateVM>[
          for (final SourateVM s in toutes)
            if (nom(s) == cle) s,
          if (cle.length >= lettres)
            for (final SourateVM s in toutes)
              if (nom(s) != cle && nom(s).contains(cle)) s,
        ];

  /// « Al-Baqara 255 » : un seul nom de sourate, puis un verset.
  Future<({int sourate, int ayah})?> _referenceParNom(String requete) async {
    final RegExpMatch? m = _nomPuisNombre.firstMatch(requete);
    if (m == null || _nombreAvecMot(requete, _motJuz) != null) return null;
    final String nom = m.group(1)!.trim().replaceFirst(_motVerset, '');
    if (_motsDeNavigation.contains(normaliser(nom)) ||
        _motPage.hasMatch(nom) ||
        _seulTitre.hasMatch(nom)) {
      return null;
    }
    final List<SourateVM> nommees = await _souratesNommees(nom);
    if (nommees.isEmpty) return null;
    return (sourate: nommees.first.numero, ayah: int.parse(m.group(2)!));
  }

  /// « juz amma », « juz tabarak » : les deux juz qu'on appelle par leur nom.
  static int? _juzParSonNom(String requete) {
    final RegExpMatch? m = _juzNomme.firstMatch(requete);
    if (m == null) return null;
    final String nom = m.group(1)!;
    if (RegExp(r'^(3amma|amma|عم)$', caseSensitive: false).hasMatch(nom)) {
      return 30;
    }
    return RegExp(r'^(tabarak|تبارك)$', caseSensitive: false).hasMatch(nom)
        ? 29
        : null;
  }

  static final RegExp _juzNomme = RegExp(
    r"^(?:d?jo?uz|جز[ءؤئ])\W*\s+['’‘`]?(\S+)$",
    caseSensitive: false,
  );

  /// Vrai pour « sourate 200 » : un numero de sourate qui n'existe pas.
  static bool sourateHorsBornes(String requete) {
    final RegExpMatch? m = _titrePuisNombre.firstMatch(
      _chiffresLatins(requete.trim()),
    );
    final int? numero = int.tryParse(m?.group(1) ?? '');
    return numero != null && (numero < 1 || numero > nombreDeSourates);
  }

  static int? _nombreAvecMot(String requete, RegExp mot) {
    if (!mot.hasMatch(requete)) return null;
    final RegExpMatch? m = _premierNombre.firstMatch(requete);
    return m == null ? null : int.tryParse(m.group(1)!);
  }

  /// Les chiffres arabes deviennent « 2:255 » comme les autres.
  static String _chiffresLatins(String valeur) => valeur.replaceAllMapped(
    RegExp('[\u0660-\u0669]'),
    (Match m) => '${m[0]!.codeUnitAt(0) - 0x0660}',
  );

  static final RegExp _lettreArabe = RegExp('[\u0621-\u064A\u0671]');
  static final RegExp _titreSourate = RegExp(
    r'^\s*(سور[ةه]|sourate|surate|surah|surat|sourat|sura)\s+',
    caseSensitive: false,
  );
  static final RegExp _seulTitre = RegExp(
    r'^(سور[ةه]|sourate|surate|surah|sourat|sura)$',
    caseSensitive: false,
  );
  static final RegExp _titrePuisNombre = RegExp(
    r'^(?:سور[ةه]|sourate|surate|surah|sourat|sura)\s*(\d{1,3})$',
    caseSensitive: false,
  );
  static final RegExp _motPage = RegExp('صفح[ةه]');
  static final RegExp _motJuz = RegExp('جز[ءؤئ]');
  // Un separateur avant le nombre : dans « al fat7 », le 7 est une lettre. Une
  // lettre arabe n'est jamais suivie d'un chiffre qui en serait une.
  static final RegExp _nomPuisNombre = RegExp(
    r'^(\D+?)(?:\s*[:،,]\s*|\s+|(?<=[\u0621-\u064A]))(\d{1,3})$',
  );

  /// « baqara verset 255 », « سورة البقرة آية 255 ».
  static final RegExp _motVerset = RegExp(
    r'[\s،,]+(versets?|verses?|ayat?|ayah|ال[آا]ي[ةه]|[آا]ي[ةه])$',
    caseSensitive: false,
  );

  /// « baqara 2:255 », « verset 2:255 » : la reference suffit.
  static final RegExp _avantReference = RegExp(
    r'^\D+\s(?=\d{1,3}(?:\s*:\s*|\s+)\d{1,3}$)',
  );
  static const Set<String> _motsDeNavigation = <String>{
    'page', 'p', 'juz', 'hizb', 'verset', 'verse', 'ayah', 'aya', //
  };

  static final RegExp _ayatAlKursiLatin = RegExp(
    r'^(ayat?|ayatu|ayatoul|verset)\W*(al|ul|el|du|oul)?\W*k(ou|u)rs[iy]y?$',
    caseSensitive: false,
  );

  /// « آية الكرسي » se cherche par son nom, qui n'est pas dans le texte.
  static const Set<String> _ayatAlKursi = <String>{
    'ءايه الكرسي',
    'ايه الكرسي',
    'الكرسي',
  };

  /// Au dela, la liste cesse d'aider et devient une seconde navigation.
  static const int _maxResultats = 12;

  static SourateVM? _sourateParNumero(List<SourateVM> toutes, int numero) {
    for (final SourateVM s in toutes) {
      if (s.numero == numero) {
        return s;
      }
    }
    return null;
  }

  static PageCorpus _convertir(PageCoran page) => PageCorpus(
    numero: page.numero,
    juzNumero: page.juzNumero,
    versets: page.versets
        .map(
          (VersetCoran v) => VersetCorpus(
            sourate: v.sourateNumero,
            numero: v.numero,
            texte: v.texte,
            pageNumero: v.pageNumero,
          ),
        )
        .toList(growable: false),
  );

  /// Lit une reference « 2:255 », « 2 255 » ou « 2.255 ».
  ///
  /// Publique parce qu'elle se teste seule : c'est la seule partie de la
  /// recherche qui n'a besoin ni de reseau ni de corpus.
  static ({int sourate, int ayah})? lireReference(String requete) {
    final RegExpMatch? m = _reference.firstMatch(requete.trim());
    if (m == null) {
      return null;
    }
    final int? sourate = int.tryParse(m.group(1) ?? '');
    final int? ayah = int.tryParse(m.group(2) ?? '');
    if (sourate == null || ayah == null) {
      return null;
    }
    if (sourate < 1 || sourate > 114 || ayah < 1) {
      return null;
    }
    return (sourate: sourate, ayah: ayah);
  }

  /// Lit « page 300 » ou « juz 5 », dans les deux ordres.
  static int? lireNombreApresMot(String requete, String mot) {
    final String cle = normaliser(requete);
    final String motNormalise = normaliser(mot);
    if (!cle.contains(motNormalise)) {
      return null;
    }
    final RegExpMatch? m = _premierNombre.firstMatch(cle);
    return m == null ? null : int.tryParse(m.group(1) ?? '');
  }

  /// Reduit une chaine a ses lettres et ses chiffres.
  ///
  /// Les noms translitteres du corpus viennent de `quran-data.xml` (Tanzil) et
  /// n'emploient que l'alphabet latin sans accent, des tirets et des
  /// apostrophes : retirer la ponctuation suffit, et une table d'accents
  /// n'aurait rien a faire. « al-faatiha », « Al Faatiha » et « ALFAATIHA »
  /// donnent donc la meme cle.
  static String normaliser(String valeur) =>
      valeur.toLowerCase().replaceAll(_nonAlphanumerique, '');

  static final RegExp _reference = RegExp(r'^(\d{1,3})\s*[:.\s]\s*(\d{1,3})$');
  static final RegExp _premierNombre = RegExp(r'(\d{1,3})');
  static final RegExp _nonAlphanumerique = RegExp('[^a-z0-9]');
}

/// L'acces au corpus employe par le moteur Coran.
final Provider<PortCorpusCoran> portCorpusCoranProvider =
    Provider<PortCorpusCoran>(
      (Ref ref) => CorpusDepuisServiceCoran(ref.watch(serviceCoranProvider)),
    );
