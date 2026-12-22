part of 'liens_page.dart';

/// Ce que la page fait quand la feuille d'un lien se ferme sur un geste.
enum _SuiteLien { nommer, range }

/// Un lien : son QR, son adresse, ses chiffres.
class _FeuilleLien extends ConsumerStatefulWidget {
  const _FeuilleLien({required this.lien});

  final LienPromotion lien;

  @override
  ConsumerState<_FeuilleLien> createState() => _FeuilleLienEtat();
}

class _FeuilleLienEtat extends ConsumerState<_FeuilleLien> {
  Uint8List? _image;
  bool _imageDemandee = false;
  bool _enregistre = false;
  bool _range = false;

  LienPromotion get lien => widget.lien;

  AvisEphemereControleur get _avis => ref.read(avisEphemereProvider.notifier);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_imageDemandee) return;
    _imageDemandee = true;
    // Prête avant le toucher : Safari refuse un partage qui attend un calcul.
    unawaited(
      imageQr(lien.adresse, AppPalette.of(context).contenuQr).then((
        Uint8List png,
      ) {
        if (mounted) setState(() => _image = png);
      }, onError: (Object _) {}),
    );
  }

  Future<void> _copier() async {
    final l = t.admin.liensPromotion.lien;
    try {
      await Clipboard.setData(ClipboardData(text: '${lien.adresse}'));
      _avis.reussite(l.copie);
    } on Object {
      _avis.echec(l.copieEchec);
    }
  }

  Future<void> _telecharger(Uint8List png) async {
    final l = t.admin.liensPromotion.lien;
    setState(() => _enregistre = true);
    try {
      await ref
          .read(portEnregistrementFichierProvider)
          .enregistrerCopie(
            octets: png,
            nomFichierPropose: 'rewayah-qr-${lien.fin}.png',
            typeMime: 'image/png',
          );
    } on Object {
      _avis.echec(l.qrEchec);
    } finally {
      if (mounted) setState(() => _enregistre = false);
    }
  }

  Future<void> _partager(Uint8List png) async {
    try {
      await ref
          .read(portPartageOffreProvider)
          .partager(
            png: png,
            nomFichier: 'rewayah-qr-${lien.fin}.png',
            titre: t.admin.liensPromotion.lien.partageTitre,
            texte: t.admin.liensPromotion.lien.partageTitre,
            lien: lien.adresse,
          );
    } on Object {
      _avis.echec(t.admin.liensPromotion.lien.partageEchec);
    }
  }

  Future<void> _ranger() async {
    final l = t.admin.liensPromotion.lien;
    setState(() => _range = true);
    try {
      await ref
          .read(portLiensPromotionProvider)
          .ranger(lien.fin, ranger: !lien.range);
      if (mounted) Navigator.of(context).pop(_SuiteLien.range);
    } on Object {
      _avis.echec(l.rangerEchec);
      if (mounted) setState(() => _range = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = t.admin.liensPromotion;
    final l = p.lien;
    final TextTheme textes = Theme.of(context).textTheme;
    final Uint8List? png = _image;
    final bool partage =
        ref.watch(portPartageOffreProvider).niveau != NiveauPartage.aucun;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Center(
          child: QrLien(lien: '${lien.adresse}', libelle: l.qr),
        ),
        Ecart.vLg,
        Directionality(
          textDirection: TextDirection.ltr,
          child: Text(
            lien.adresse.toString().replaceFirst('https://', ''),
            key: const ValueKey<String>('lien-adresse'),
            style: textes.titleMedium,
            textAlign: TextAlign.center,
          ),
        ),
        Ecart.vLg,
        ActionPrincipale(
          key: const ValueKey<String>('lien-copier'),
          libelle: l.copier,
          onPress: () => unawaited(_copier()),
        ),
        if (partage && png != null) ...<Widget>[
          Ecart.vSm,
          ActionPrincipale(
            key: const ValueKey<String>('lien-partager'),
            libelle: l.partager,
            niveau: NiveauAction.secondaire,
            onPress: () => unawaited(_partager(png)),
          ),
        ],
        Ecart.vSm,
        ActionPrincipale(
          key: const ValueKey<String>('lien-qr'),
          libelle: l.telecharger,
          niveau: NiveauAction.secondaire,
          enCours: _enregistre || png == null,
          onPress: () {
            if (png != null) unawaited(_telecharger(png));
          },
        ),
        Ecart.vXl,
        for (final (String cle, int n) in <(String, int)>[
          for (final (String titre, int Function(LienPromotion) valeur)
              in _chiffres)
            (titre, valeur(lien)),
          (l.eleves, lien.eleves),
          if (lien.candidats > 0) (l.candidats, lien.candidats),
        ]) ...<Widget>[
          LigneCleValeur(cle: cle, valeur: '$n', chiffres: true),
          Ecart.vSm,
        ],
        LigneCleValeur(cle: p.formulaire.page, valeur: _libellePage(lien.page)),
        if (lien.promotion case final String promotion) ...<Widget>[
          Ecart.vSm,
          LigneCleValeur(
            cle: p.formulaire.promotion,
            valeur: isolerSens(promotion),
          ),
        ],
        Ecart.vLg,
        if (lien.nom == null)
          ActionPrincipale(
            libelle: p.nommer,
            niveau: NiveauAction.tertiaire,
            onPress: () => Navigator.of(context).pop(_SuiteLien.nommer),
          )
        else ...<Widget>[
          ActionPrincipale(
            key: const ValueKey<String>('lien-ranger'),
            libelle: lien.range ? l.remettre : l.ranger,
            niveau: NiveauAction.tertiaire,
            enCours: _range,
            onPress: () => unawaited(_ranger()),
          ),
          if (!lien.range)
            Text(
              l.rangerDetail,
              style: textes.bodySmall,
              textAlign: TextAlign.center,
            ),
        ],
      ],
    );
  }
}

String _libellePage(PageLien p) {
  final n = t.admin.liensPromotion.pages;
  return switch (p) {
    PageLien.accueil => n.accueil,
    PageLien.familles => n.familles,
    PageLien.tarifs => n.tarifs,
    PageLien.inscription => n.inscription,
    PageLien.recrutement => n.recrutement,
  };
}

/// Créer un lien, ou nommer une fin d'adresse déjà partagée ([fin]).
class _FeuilleCreation extends ConsumerStatefulWidget {
  const _FeuilleCreation({this.fin, this.promotion});

  final String? fin;

  /// La promotion filtrée sur la page, proposée d'office.
  final String? promotion;

  @override
  ConsumerState<_FeuilleCreation> createState() => _FeuilleCreationEtat();
}

class _FeuilleCreationEtat extends ConsumerState<_FeuilleCreation> {
  final TextEditingController _nom = TextEditingController();
  late final TextEditingController _fin = TextEditingController(
    text: widget.fin,
  );

  late final TextEditingController _promotion = TextEditingController(
    text: widget.promotion,
  );

  /// Vrai : un nom par ligne, un lien par nom.
  bool _plusieurs = false;

  /// Vrai dès que la fin est écrite à la main : le nom ne la change plus.
  late bool _finChoisie = widget.fin != null;
  SourceLien? _source;
  PageLien _page = PageLien.accueil;
  String _langue = 'fr';
  bool _envoi = false;
  String? _erreur;

  /// Les langues du site, chacune dans la sienne.
  static const Map<String, String> _langues = <String, String>{
    'fr': 'Français',
    'ar': 'العربية',
    'en': 'English',
    'es': 'Español',
    'pt': 'Português',
  };

  @override
  void dispose() {
    _nom.dispose();
    _fin.dispose();
    _promotion.dispose();
    super.dispose();
  }

  void _maj(VoidCallback changement) => setState(() {
    changement();
    _erreur = null;
  });

  void _nomChange(String nom) => _maj(() {
    if (!_finChoisie) _fin.text = finLienDepuis(nom);
  });

  /// Les noms écrits, un par ligne, sans ligne vide.
  List<String> get _noms => <String>[
    for (final String n in _nom.text.split('\n'))
      if (n.trim().isNotEmpty) n.trim(),
  ];

  String? _manque(List<String> noms) {
    final f = t.admin.liensPromotion.formulaire;
    if (noms.isEmpty) return f.manqueNom;
    if (noms.length > 100) return f.tropDeNoms;
    if (noms.any((String n) => n.length > 80)) return f.nomTropLong;
    if (_source == null) return f.manqueSource;
    if (!_plusieurs && !formeFinLien.hasMatch(_fin.text)) return f.finInvalide;
    return null;
  }

  Future<void> _creer() async {
    final f = t.admin.liensPromotion.formulaire;
    final List<String> noms = _plusieurs ? _noms : _noms.take(1).toList();
    final String? manque = _manque(noms);
    final SourceLien? source = _source;
    if (manque != null || source == null) {
      setState(() => _erreur = manque);
      return;
    }
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    final String promotion = _promotion.text.trim();
    try {
      final List<String> fins = await ref
          .read(portLiensPromotionProvider)
          .creer(
            <({String fin, String nom})>[
              for (final String nom in noms)
                (fin: _plusieurs ? _finDe(nom, source) : _fin.text, nom: nom),
            ],
            source: source,
            page: _page,
            langue: _langue,
            promotion: promotion.isEmpty ? null : promotion,
          );
      if (!mounted) return;
      Navigator.of(context).pop(<LienPromotion>[
        for (final (int i, String fin) in fins.indexed)
          LienPromotion(
            fin: fin,
            nom: noms[i],
            source: source,
            page: _page,
            langue: _langue,
          ),
      ]);
    } on FinLienPrise {
      if (mounted) setState(() => _erreur = f.finPrise);
    } on Object {
      if (mounted) setState(() => _erreur = f.echec);
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  /// La fin d'un nom dans une liste ; un nom sans lettre latine prend celle de
  /// son endroit, que le serveur numérote.
  String _finDe(String nom, SourceLien source) {
    final String fin = finLienDepuis(nom);
    return fin.isEmpty ? source.name : fin;
  }

  @override
  Widget build(BuildContext context) {
    final f = t.admin.liensPromotion.formulaire;
    final TextTheme textes = Theme.of(context).textTheme;
    final String fin = _fin.text;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ChampEtiquete(
          key: const ValueKey<String>('lien-nom'),
          libelle: _plusieurs ? f.noms : f.nom,
          aide: _plusieurs ? f.nomsAide : f.nomAide,
          controller: _nom,
          obligatoire: true,
          maxLines: _plusieurs ? 6 : 1,
          textCapitalization: TextCapitalization.sentences,
          onChanged: _nomChange,
        ),
        if (widget.fin == null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: LienFleche(
              key: const ValueKey<String>('lien-plusieurs'),
              libelle: _plusieurs ? f.unSeul : f.plusieurs,
              onPress: () => _maj(() => _plusieurs = !_plusieurs),
            ),
          ),
        Ecart.vLg,
        Text(f.source, style: textes.labelLarge),
        Ecart.vSm,
        RangeePuces(
          libelles: <String>[
            for (final SourceLien s in SourceLien.values) libelleSourceLien(s),
          ],
          cles: <Key>[
            for (final SourceLien s in SourceLien.values)
              ValueKey<String>('lien-source-${s.name}'),
          ],
          retenue: _source?.index,
          onChoix: (int i) => _maj(() => _source = SourceLien.values[i]),
        ),
        Ecart.vLg,
        Text(f.page, style: textes.labelLarge),
        Ecart.vSm,
        // Deux menus : un choix de formulaire, pas des filtres.
        Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.md,
          children: <Widget>[
            MenuFiltre<PageLien>(
              key: const ValueKey<String>('lien-page'),
              libelle: f.page,
              valeur: _page,
              entrees: <EntreeFiltre<PageLien>>[
                for (final PageLien p in PageLien.values)
                  EntreeFiltre<PageLien>(valeur: p, libelle: _libellePage(p)),
              ],
              onChoix: (PageLien? p) => _maj(() => _page = p ?? _page),
            ),
            MenuFiltre<String>(
              key: const ValueKey<String>('lien-langue'),
              libelle: f.langue,
              valeur: _langue,
              entrees: <EntreeFiltre<String>>[
                for (final MapEntry<String, String> l in _langues.entries)
                  EntreeFiltre<String>(valeur: l.key, libelle: l.value),
              ],
              onChoix: (String? l) => _maj(() => _langue = l ?? _langue),
            ),
          ],
        ),
        Ecart.vLg,
        ChampEtiquete(
          key: const ValueKey<String>('lien-promotion'),
          libelle: f.promotion,
          aide: f.promotionAide,
          controller: _promotion,
          textCapitalization: TextCapitalization.sentences,
          inputFormatters: <TextInputFormatter>[
            LengthLimitingTextInputFormatter(60),
          ],
          onChanged: (String _) => _maj(() {}),
        ),
        if (!_plusieurs) ...<Widget>[
          Ecart.vLg,
          ChampEtiquete(
            key: const ValueKey<String>('lien-fin'),
            libelle: f.fin,
            aide: f.finAide,
            controller: _fin,
            obligatoire: true,
            lectureSeule: widget.fin != null,
            autocorrection: false,
            directionTexte: TextDirection.ltr,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.allow(RegExp('[a-z0-9-]')),
              LengthLimitingTextInputFormatter(48),
            ],
            onChanged: (String v) => _maj(() => _finChoisie = v.isNotEmpty),
          ),
          if (formeFinLien.hasMatch(fin)) ...<Widget>[
            Ecart.vSm,
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                adresseLien(
                  fin,
                  page: _page,
                  langue: _langue,
                ).toString().replaceFirst('https://', ''),
                key: const ValueKey<String>('lien-apercu'),
                style: textes.bodyMedium,
              ),
            ),
          ],
        ],
        if (_erreur case final String erreur) ...<Widget>[
          Ecart.vMd,
          MessageAlerte(erreur),
        ],
        Ecart.vXxl,
        BasDeFeuille(
          libelle: _plusieurs && _noms.length > 1
              ? f.envoyerPlusieurs(n: _noms.length)
              : f.envoyer,
          enCours: _envoi,
          horsLigne: f.horsLigne,
          onPress: _creer,
        ),
      ],
    );
  }
}
