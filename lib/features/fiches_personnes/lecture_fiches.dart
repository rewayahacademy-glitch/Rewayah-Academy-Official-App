// La fiche d'une personne, lue par les memes lectures que son dossier : aucune
// donnee nouvelle, rien d'invente, une ligne sans donnee ne s'imprime pas. Les
// heures sont dites chez l'eleve et chez l'enseignant.
library;

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/admin/fiche_eleve_direction.dart';
import '../../core/capacites/port_partage_pedagogique.dart';
import '../../core/documents/service_papier.dart';
import '../../core/enseignant/modeles_enseignant.dart';
import '../../core/enseignant/service_enseignant.dart';
import '../../core/fiche_partage/fiche_partage.dart';
import '../../core/fiches_personnes/port_fiche_enseignant.dart';
import '../../core/gestion_eleves/modeles_eleves_familles.dart';
import '../../core/gestion_eleves/modeles_personnes.dart';
import '../../core/gestion_eleves/port_eleves.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/pays_iso.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/i18n/villes_fuseau.dart';
import '../../core/offres/offre_horaire.dart';
import '../../core/photos/photo_personne.dart';
import '../../core/planning/service_planning.dart';
import '../../core/tc_horloge/creneau_chez_moi.dart';
import '../../core/tc_horloge/fuseaux_interlocuteurs.dart';
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/tc_horloge/port_interlocuteurs.dart';
import '../admin_admissions/reponses_admission.dart';
import '../candidature/libelles_parcours.dart' show nomDeLangue;
import '../carte_membre/textes_carte.dart' show dateCarte;
import '../fiche_partage/textes_fiche.dart';
import '../nos_enseignants/libelles_nos_enseignants.dart';
import '../nos_enseignants/port_nos_enseignants.dart';
import '../parcours_offres/libelles_parcours.dart';
import 'modele_fiche.dart';

/// Pourquoi une fiche n'a pas pu etre faite.
enum RaisonRefus {
  /// Le dossier n'existe pas.
  introuvable,

  /// Le nom n'est pas lisible avec les droits du lecteur.
  masque,

  /// La personne a quitte l'academie.
  parti,

  /// La situation n'est pas connue.
  situation,

  /// Une lecture a echoue.
  lecture,

  /// Le serveur n'a pas encore la fonction.
  serveur,

  /// Pas encore de compte enseignant.
  sansCompte,

  /// Pas de cours : ni emploi du temps ni affectation.
  sansCours,
}

/// Une fiche refusee, avec le nom quand il est connu.
class RefusImpression implements Exception {
  /// Cree.
  const RefusImpression(this.raison, [this.nom]);

  /// La raison.
  final RaisonRefus raison;

  /// Le nom, ou aucun.
  final String? nom;
}

/// Ouvre l'image d'une photo a partir de son adresse ; nul si elle ne vient pas.
typedef DecoderPhoto = Future<ui.Image?> Function(String url);

Future<ui.Image?> _decoder(String url) async {
  final Completer<ui.Image?> fin = Completer<ui.Image?>();
  final ImageStream flux = NetworkImage(url).resolve(ImageConfiguration.empty);
  late final ImageStreamListener ecoute;
  ecoute = ImageStreamListener(
    (ImageInfo info, bool _) {
      if (!fin.isCompleted) fin.complete(info.image.clone());
      info.dispose();
    },
    onError: (Object _, StackTrace? _) {
      if (!fin.isCompleted) fin.complete(null);
    },
  );
  flux.addListener(ecoute);
  try {
    return await fin.future.timeout(
      const Duration(seconds: 8),
      onTimeout: () => null,
    );
  } finally {
    flux.removeListener(ecoute);
  }
}

/// Le decodeur employe par l'application.
final Provider<DecoderPhoto> decoderPhotoFicheProvider = Provider<DecoderPhoto>(
  (Ref _) => _decoder,
);

/// Lit ce qu'il faut sans jamais faire echouer la fiche pour un detail.
Future<T?> _sansEchec<T>(Future<T?> Function() lire) async {
  try {
    return await lire();
  } on Object {
    return null;
  }
}

Future<ui.Image?> _photo(WidgetRef ref, String profilId) =>
    _sansEchec<ui.Image>(() async {
      final PortPhotos port = ref.read(portPhotosProvider);
      final SourcePhoto? source = (await port.sources(<String>[
        profilId,
      ]))[profilId];
      final String? cle = source?.cle;
      if (source == null || cle == null) return null;
      final String url = await port.urlSignee(source.seau, cle);
      return ref.read(decoderPhotoFicheProvider)(url);
    });

Future<FuseauVu?> _fuseau(WidgetRef ref, String? iana) async =>
    iana == null || iana.isEmpty
    ? null
    : await _sansEchec<FuseauVu>(
        () => ref.read(portFuseauVuProvider).lire(iana),
      );

/// « 16 h 30 » sur un papier en francais (le modele), « 16:30 » ailleurs.
String _hm(int h, int m) {
  final String mm = m.toString().padLeft(2, '0');
  return t.$meta.locale == AppLocale.fr
      ? '$h\u00A0h\u00A0$mm'
      : '${h.toString().padLeft(2, '0')}:$mm';
}

String _jour(int j) {
  final String n = t.disponibilites.joursLongs[j - 1];
  return n.isEmpty ? n : '${n[0].toUpperCase()}${n.substring(1)}';
}

/// La prochaine tenue d'un creneau de classe, lue dans le fuseau [chez].
DateTime? _murale({
  required int jour,
  required int heure,
  required int minute,
  required FuseauVu? classe,
  required FuseauVu? chez,
  required DateTime maintenant,
}) {
  if (classe == null || chez == null) return null;
  final DateTime? instant = prochainCoursUtc(
    jour: jour,
    heure: heure,
    minute: minute,
    fuseauCreneau: classe,
    maintenant: maintenant,
  );
  return instant == null ? null : chez.muraleA(instant);
}

String _ville(String iana) => iana == 'Asia/Riyadh'
    ? t.tc.groupe.horloges.laMecque
    : t.semaine.villes[cleVilleFuseau(iana)] ?? villeDuFuseauLibelle(iana);

/// Le compte rendu le plus recent que la famille de l'eleve peut lire.
Future<CompteRenduFamille?> _dernierCompteRendu(
  WidgetRef ref,
  String classeId,
  String eleveId,
) => _sansEchec<CompteRenduFamille>(() async {
  final PortPartagePedagogique port = ref.read(portPartagePedagogiqueProvider);
  final List<LigneCompteRendu> lignes = <LigneCompteRendu>[
    ...await port.comptesRendusEleve(classeId: classeId, eleveId: eleveId),
  ]..sort((a, b) => b.seanceLe.compareTo(a.seanceLe));
  for (final LigneCompteRendu l in lignes.take(3)) {
    final CompteRenduFamille c = await port.compteRenduFamille(
      seanceId: l.seanceId,
      eleveId: eleveId,
    );
    if (c.etat == EtatCompteRendu.partage && c.aDuContenu) return c;
  }
  return null;
});

/// Une fiche lue : la composer ne relit rien, et la dit dans la langue du
/// moment (celle du destinataire).
typedef FicheLue = FichePersonne Function();

/// La fiche d'un eleve.
Future<FicheLue> lireFicheEleve(
  WidgetRef ref,
  String eleveId, {
  required DateTime maintenant,
}) async {
  final PortFicheEleveDirection? port = ref.read(
    portFicheEleveDirectionProvider,
  );
  if (port == null) throw const RefusImpression(RaisonRefus.lecture);
  final FicheEleveDirection? f = await port.lire(eleveId);
  if (f == null) throw const RefusImpression(RaisonRefus.introuvable);
  final DossierEleve? dossier = await ref
      .read(portElevesProvider)
      .dossier(eleveId);
  final String nom = <String>[
    (f.prenom ?? '').trim(),
    (f.nom ?? '').trim(),
  ].where((String s) => s.isNotEmpty).join(' ');
  final PhaseEleve phase = dossier?.phase ?? PhaseEleve.inconnue;
  final RefusFiche? refus = FichePartage.refus(fiche: f, phase: phase);
  final FichePartage? p = FichePartage.depuis(
    fiche: f,
    phase: phase,
    anneeNaissance: dossier?.anneeNaissance,
    maintenant: maintenant,
  );
  if (refus != null || p == null) {
    throw RefusImpression(switch (refus) {
      RefusFiche.parti => RaisonRefus.parti,
      RefusFiche.prenomMasque => RaisonRefus.masque,
      _ => RaisonRefus.situation,
    }, nom.isEmpty ? null : nom);
  }

  final ClasseFiche? classe =
      p.situation == SituationFiche.sansClasse || f.classes.isEmpty
      ? null
      : f.classes.first;
  final Famille? famille = dossier?.famille == null
      ? null
      : await _sansEchec<Famille>(
          () => ref.read(portFamillesProvider).lire(dossier!.famille!.id),
        );
  final String? fuseauFamille = (dossier?.fuseauAConfirmer ?? false)
      ? null
      : famille?.fuseau ?? dossier?.fuseau;
  final InterlocuteursClasse? inter = classe == null
      ? null
      : await _sansEchec<InterlocuteursClasse>(
          () => ref.read(portInterlocuteursProvider).lire(classe.id),
        );
  final FuseauVu? zClasse = await _fuseau(ref, classe?.fuseau);
  final FuseauVu? zFamille = await _fuseau(ref, fuseauFamille);
  final FuseauVu? zEns = inter?.enseignant?.fuseau;
  // Le dernier compte rendu, tel que la famille le lit.
  final CompteRenduFamille? rendu = classe == null
      ? null
      : await _dernierCompteRendu(ref, classe.id, f.id);
  final ui.Image? photo = await _photo(ref, f.id);
  return () {
    final k = t.papiers.fiche;
    final String enseignant = <String>[
      (classe?.enseignantPrenom ?? '').trim(),
      (classe?.enseignantNom ?? '').trim(),
    ].where((String s) => s.isNotEmpty).join(' ');
    final String? prenomEns =
        inter?.enseignant?.prenom ?? classe?.enseignantPrenom;
    final String prenom = p.prenom;

    final List<CarteCours> cours = <CarteCours>[];
    for (final CreneauFiche c in classe?.creneaux ?? const <CreneauFiche>[]) {
      final int jour = c.jour.clamp(1, 7);
      DateTime? lire(FuseauVu? chez) => _murale(
        jour: jour,
        heure: c.heure,
        minute: c.minute,
        classe: zClasse,
        chez: chez,
        maintenant: maintenant,
      );
      final DateTime? chezEleve = lire(zFamille);
      final DateTime? chezEns = lire(zEns);
      // Sans fuseau sur de la famille : l'heure de la classe, sans dire
      // « chez » personne.
      final String grandLieu = chezEleve != null
          ? k.chezPersonne(nom: prenom, ville: _ville(fuseauFamille!))
          : _ville(classe!.fuseau);
      final String heure = chezEleve != null
          ? _hm(chezEleve.hour, chezEleve.minute)
          : _hm(c.heure, c.minute);
      final String? autre = chezEns == null || prenomEns == null
          ? null
          : _hm(chezEns.hour, chezEns.minute);
      cours.add(
        CarteCours(
          jour: _jour(chezEleve?.weekday ?? jour),
          heure: heure,
          lieu: grandLieu,
          autreHeure: autre,
          autreLieu: autre == null
              ? null
              : k.chezPersonne(nom: prenomEns!, ville: _ville(zEns!.fuseau)),
        ),
      );
    }

    final AdmissionFiche? a = f.admission;
    final NiveauDeclare? niveau = a == null
        ? null
        : NiveauDeclare.depuisSql(a.niveau);
    final ObjectifApprentissage? objectif = a == null
        ? null
        : ObjectifApprentissage.depuisSql(a.objectif);
    final List<int> durees = <int>[
      for (final CreneauFiche c in classe?.creneaux ?? const <CreneauFiche>[])
        ?c.dureeMinutes,
    ];
    final bool duree =
        durees.isNotEmpty &&
        durees.length == classe!.creneaux.length &&
        durees.toSet().length == 1;
    // Un enfant ne voit jamais d'argent : le paiement ne s'ecrit que sur la
    // fiche d'une personne sans tuteur.
    final String? paiement = f.tuteur == null && p.paiement != null
        ? libellePaiement(p.paiement!)
        : null;

    return FichePersonne(
      service: ServicePapier.planification,
      nom: nom,
      etiquette: p.feminin ?? false ? k.eleveFille : k.eleve,
      photo: photo,
      ouverture: photo == null ? null : classe?.libelle,
      sousOuverture: photo == null ? null : libelleSituation(p.situation),
      blocs: <BlocFaits>[
        BlocFaits.sansVides(prenom, <(String, String?)>[
          (k.matricule, f.matricule),
          (k.age, p.age == null ? null : k.ans(n: p.age!)),
          (k.ville, fuseauFamille == null ? null : _ville(fuseauFamille)),
          (
            k.langue,
            libelleLangueDemandee(a?.langue) ??
                libelleLangueDemandee(dossier?.langue),
          ),
          (k.lecture, libelleLectureReponse(a?.riwaya, a?.riwayaAutre)),
          (k.niveau, niveau == null ? null : libelleNiveau(niveau)),
          (k.objectif, objectif == null ? null : libelleObjectif(objectif)),
        ]),
        BlocFaits.sansVides(k.sesCours, <(String, String?)>[
          (k.classe, classe?.libelle),
          (k.enseignantDe, enseignant.isEmpty ? null : enseignant),
          (k.etape, p.niveau),
          (k.coursSemaine, cours.isEmpty ? null : '${cours.length}'),
          (k.duree, duree ? k.minutes(n: durees.first) : null),
          (
            k.depuis,
            classe?.depuis == null ? null : dateDuPapier(classe!.depuis!),
          ),
          (
            k.presence,
            p.seancesTotal == 0
                ? null
                : k.presenceValeur(
                    suivies: p.seancesSuivies,
                    total: p.seancesTotal,
                  ),
          ),
          (k.paiement, paiement),
        ]),
      ],
      titreCours: cours.isEmpty ? null : k.coursDe(dePrenom: deDevant(prenom)),
      cours: cours,
      sansCours: classe == null ? k.sansClasse : null,
      suivi: BlocFaits.sansVides(k.reprise, <(String, String?)>[
        (k.travaille, rendu?.travaille),
        (k.aReviser, rendu?.aRenforcer.join(', ')),
        (k.aPreparer, rendu?.aPreparer.join(', ')),
      ]),
      liste: BlocFaits(k.dernieres, <(String, String)>[
        for (final SeanceFichePartage s in p.dernieresSeances.take(4))
          (dateSeance(s.debut), libelleSeance(s, feminin: p.feminin)),
      ]),
    );
  };
}

/// La fiche d'un enseignant, designe par sa candidature.
Future<FicheLue> lireFicheEnseignant(
  WidgetRef ref,
  String candidatureId, {
  required DateTime maintenant,
}) async {
  final DonneesEnseignant? lu;
  try {
    lu = await ref.read(portFicheEnseignantProvider).lire(candidatureId);
  } on FicheEnseignantPasInstallee {
    throw const RefusImpression(RaisonRefus.serveur);
  }
  if (lu == null) throw const RefusImpression(RaisonRefus.sansCompte);
  final DonneesEnseignant d = lu;
  final String nom = <String?>[d.prenom, d.nom].nonNulls.join(' ');
  if (d.prenom == null) throw const RefusImpression(RaisonRefus.masque);
  final FuseauVu? chez = await _fuseau(ref, d.fuseau);

  final Map<String, FuseauVu?> zones = <String, FuseauVu?>{
    for (final ClasseEnseignant c in d.classes)
      c.id: await _fuseau(ref, c.fuseau),
  };
  final ui.Image? photo = await _photo(ref, d.profilId);
  return () {
    final k = t.papiers.fiche;
    final List<({int ordre, CarteCours carte})> cours =
        <({int ordre, CarteCours carte})>[];
    for (final ClasseEnseignant c in d.classes) {
      final FuseauVu? zClasse = zones[c.id];
      for (final CreneauEnseignant s in c.creneaux) {
        final int jour = s.jour.clamp(1, 7);
        final DateTime? m = _murale(
          jour: jour,
          heure: s.heure,
          minute: s.minute,
          classe: zClasse,
          chez: chez,
          maintenant: maintenant,
        );
        final int j = m?.weekday ?? jour;
        final int h = m?.hour ?? s.heure;
        final int min = m?.minute ?? s.minute;
        cours.add((
          ordre: j * 1440 + h * 60 + min,
          carte: CarteCours(
            jour: _jour(j),
            heure: _hm(h, min),
            lieu: m != null
                ? k.chezPersonne(nom: d.prenom!, ville: _ville(d.fuseau!))
                : _ville(c.fuseau),
            autreHeure: c.libelle.isEmpty ? null : c.libelle,
            autreLieu: '',
          ),
        ));
      }
    }
    cours.sort((a, b) => a.ordre.compareTo(b.ordre));

    final List<int?> durees = <int?>[
      for (final ClasseEnseignant c in d.classes)
        for (final CreneauEnseignant s in c.creneaux) s.duree,
    ];
    // Les heures ne se disent que si chaque creneau porte sa duree.
    final String? heures = durees.isEmpty || durees.contains(null)
        ? null
        : _heures(durees.nonNulls.fold<int>(0, (int a, int b) => a + b));
    final String langues = d.langues.map(nomDeLangue).nonNulls.join(', ');
    final String lectures = riwayatEnTable(d.riwayat)
        .map((LigneRiwaya r) => r.riwaya)
        .join(', ');

    final String? mot = d.mot == null ? null : '« ${d.mot} »';
    return FichePersonne(
      service: ServicePapier.enseignants,
      nom: nom,
      etiquette: d.genre == 'female' ? k.enseignante : k.enseignant,
      photo: photo,
      ouverture: mot,
      sousOuverture: mot == null ? null : d.prenom,
      blocs: <BlocFaits>[
        BlocFaits.sansVides(d.prenom!, <(String, String?)>[
          (k.origine, d.paysOrigine == null ? null : nomDuPays(d.paysOrigine!)),
          // Le meme pays ne s'ecrit pas deux fois.
          (
            k.pays,
            d.paysResidence == null || d.paysResidence == d.paysOrigine
                ? null
                : nomDuPays(d.paysResidence!),
          ),
          (k.langues, langues),
          (k.memorisation, memorisationEnLigne(d.memorisation)),
          (k.lecture, lectures),
          (k.reference, d.reference),
        ]),
        BlocFaits.sansVides(k.sesClasses, <(String, String?)>[
          (k.classes, d.classes.isEmpty ? null : '${d.classes.length}'),
          (
            k.eleves,
            d.classes.isEmpty
                ? null
                : '${d.classes.fold<int>(0, (int a, ClasseEnseignant c) => a + c.eleves)}',
          ),
          (k.coursSemaine, cours.isEmpty ? null : '${cours.length}'),
          (k.heures, heures),
        ]),
      ],
      titreCours: cours.isEmpty ? null : k.semaine,
      cours: <CarteCours>[for (final c in cours) c.carte],
      sansCours: d.classes.isEmpty ? k.sansClasse : null,
    );
  };
}

String _heures(int minutes) =>
    minutes % 60 == 0 ? '${minutes ~/ 60}' : _hm(minutes ~/ 60, minutes % 60);

/// La date de delivrance, ecrite.
String dateDuPapier(DateTime d) => dateCarte(t, d);

/// Le meme eleve ou enseignant, reduit a ses cours de la semaine.
FichePersonne emploiDuTemps(FichePersonne f) {
  if (f.cours.isEmpty) throw RefusImpression(RaisonRefus.sansCours, f.nom);
  return FichePersonne(
    service: f.service,
    nom: f.nom,
    etiquette: t.papiers.fiche.emploi,
    titreCours: f.titreCours,
    cours: f.cours,
  );
}

/// « Votre nouvel eleve », pour l'enseignant : le prenom seul, aucun contact,
/// aucun argent, son heure a lui en grand.
Future<FicheLue> lireNouvelEleve(
  WidgetRef ref,
  String eleveId, {
  required DateTime maintenant,
}) async {
  final FicheLue lue = await lireFicheEleve(
    ref,
    eleveId,
    maintenant: maintenant,
  );
  // Refus des maintenant, composition ensuite.
  final String nomLu = lue().blocs.first.titre;
  if (lue().cours.isEmpty) {
    throw RefusImpression(RaisonRefus.sansCours, nomLu);
  }
  return () {
    final FichePersonne f = lue();
    final String prenom = f.blocs.first.titre;
    final k = t.papiers.fiche;
    // Ce qui regarde l'enseignant : ni matricule, ni presence, ni paiement.
    final Set<String> tus = <String>{
      k.matricule,
      k.presence,
      k.paiement,
      k.enseignantDe,
      k.depuis,
    };
    BlocFaits garde(BlocFaits b) => BlocFaits(b.titre, <(String, String)>[
      for (final (String cle, String v) in b.lignes)
        if (!tus.contains(cle)) (cle, v),
    ]);
    return FichePersonne(
      service: ServicePapier.planification,
      nom: prenom,
      etiquette: k.nouvelEleve,
      photo: f.photo,
      ouverture: f.photo == null ? null : f.ouverture,
      blocs: <BlocFaits>[for (final BlocFaits b in f.blocs) garde(b)],
      titreCours: k.vosCours(prenom: prenom),
      cours: <CarteCours>[
        for (final CarteCours c in f.cours)
          c.autreHeure == null
              ? c
              : CarteCours(
                  jour: c.jour,
                  heure: c.autreHeure!,
                  lieu: c.autreLieu ?? '',
                  autreHeure: c.heure,
                  autreLieu: c.lieu,
                ),
      ],
      suivi: f.suivi,
    );
  };
}

/// « Votre enseignant », pour la famille : ce que « Nos enseignants » montre
/// deja (avec l'accord de la personne), et les cours de l'eleve. Sans accord,
/// ni photo ni parcours.
Future<FicheLue> lireVotreEnseignant(
  WidgetRef ref,
  String eleveId, {
  required DateTime maintenant,
}) async {
  final FicheLue lue = await lireFicheEleve(
    ref,
    eleveId,
    maintenant: maintenant,
  );
  final String prenom = lue().blocs.first.titre;
  final bool sansCours = lue().cours.isEmpty;
  final ClasseFiche? classe =
      (await ref.read(portFicheEleveDirectionProvider)?.lire(eleveId))
          ?.classes
          .firstOrNull;
  final String? id = classe?.enseignantId;
  if (id == null || sansCours) {
    throw RefusImpression(RaisonRefus.sansCours, prenom);
  }
  // Non nul ici : `id` vient de la classe.
  final ClasseFiche c = classe!;
  return _votreEnseignant(
    ref,
    id,
    prenom: prenom,
    prenomConnu: c.enseignantPrenom,
    suite: () {
      final FichePersonne f = lue();
      final k = t.papiers.fiche;
      final BlocFaits eleve = f.blocs.first;
      final BlocFaits cours = f.blocs.length > 1
          ? f.blocs[1]
          : BlocFaits(k.sesCours, const <(String, String)>[]);
      final Set<String> duCours = <String>{k.coursSemaine, k.duree};
      return (
        eleve: <(String, String)>[
          for (final (String cle, String valeur) in eleve.lignes)
            if (cle == k.age || cle == k.niveau) (cle, valeur),
          for (final (String cle, String valeur) in cours.lignes)
            if (duCours.contains(cle)) (cle, valeur),
        ],
        titreCours: f.titreCours,
        cours: f.cours,
      );
    },
  );
}

/// Ce que le papier dit de l'eleve, sous la fiche de son enseignant.
typedef _SuiteEleve = ({
  List<(String, String)> eleve,
  String? titreCours,
  List<CarteCours> cours,
});

Future<FicheLue> _votreEnseignant(
  WidgetRef ref,
  String id, {
  required String prenom,
  required String? prenomConnu,
  required _SuiteEleve Function() suite,
}) async {
  final FicheEnseignantVitrine? v = await _sansEchec<FicheEnseignantVitrine>(
    () => ref.read(portNosEnseignantsProvider).fiche(id),
  );
  final String ens = v?.personne.prenom ?? prenomConnu ?? '';
  if (ens.isEmpty) throw RefusImpression(RaisonRefus.masque, prenom);
  final ui.Image? photo = v == null || !v.personne.aPhoto
      ? null
      : await _photo(ref, id);
  return () {
    final _SuiteEleve e = suite();
    final k = t.papiers.fiche;
    final String? mot = v?.bio;
    final String? riwayat = v == null
        ? null
        : riwayatEnTable(v.parcours.riwayat)
              .map((LigneRiwaya r) => r.riwaya)
              .join(', ');
    return FichePersonne(
      service: ServicePapier.planification,
      nom: ens,
      etiquette: v?.personne.genre == 'female'
          ? k.enseignanteDe(dePrenom: deDevant(prenom))
          : k.enseignantDeEleve(dePrenom: deDevant(prenom)),
      photo: photo,
      ouverture: mot == null ? null : '« $mot »',
      sousOuverture: mot == null
          ? null
          : k.aLaFamille(nom: ens, dePrenom: deDevant(prenom)),
      blocs: <BlocFaits>[
        BlocFaits.sansVides(ens, <(String, String?)>[
          (k.langues, v?.personne.langues.map(nomDeLangue).nonNulls.join(', ')),
          (
            k.memorisation,
            v == null ? null : memorisationEnLigne(v.parcours.memorisation),
          ),
          (k.lecture, riwayat),
        ]),
        BlocFaits(prenom, e.eleve),
      ],
      titreCours: e.titreCours,
      cours: e.cours,
    );
  };
}

/// « Votre enseignant » depuis l'espace de la famille ou de l'eleve : la page
/// publique de l'enseignant et les seances que le serveur donne deja au foyer
/// (`mes_seances_v`). Ni dossier ni lecture de la direction.
Future<FicheLue> lireVotreEnseignantFamille(
  WidgetRef ref, {
  required String prenomEleve,
  required String enseignantId,
  required String prenomEnseignant,
  required List<Seance> seances,
  required DateTime maintenant,
  FuseauVu? zoneEnseignant,
}) async {
  final String? moi = fuseauChezMoi(maintenant);
  if (seances.isEmpty) {
    throw RefusImpression(RaisonRefus.sansCours, prenomEleve);
  }
  return _votreEnseignant(
    ref,
    enseignantId,
    prenom: prenomEleve,
    prenomConnu: prenomEnseignant,
    suite: () {
      final k = t.papiers.fiche;
      final Map<String, ({int ordre, CarteCours carte})> parCreneau =
          <String, ({int ordre, CarteCours carte})>{};
      final Set<int> durees = <int>{};
      for (final Seance s in seances) {
        final DateTime ici = chezMoi(s.debut);
        final DateTime? la = zoneEnseignant?.muraleA(s.debut.toUtc());
        durees.add(s.fin.difference(s.debut).inMinutes);
        final bool ailleurs =
            la != null && (la.hour != ici.hour || la.minute != ici.minute);
        parCreneau['${ici.weekday}:${ici.hour}:${ici.minute}'] = (
          ordre: ici.weekday * 1440 + ici.hour * 60 + ici.minute,
          carte: CarteCours(
            jour: _jour(ici.weekday),
            heure: _hm(ici.hour, ici.minute),
            lieu: _ville(moi!),
            autreHeure: ailleurs ? _hm(la.hour, la.minute) : null,
            autreLieu: ailleurs
                ? k.chezPersonne(
                    nom: prenomEnseignant,
                    ville: _ville(zoneEnseignant!.fuseau),
                  )
                : null,
          ),
        );
      }
      final List<({int ordre, CarteCours carte})> cours =
          parCreneau.values.toList()
            ..sort((a, b) => a.ordre.compareTo(b.ordre));
      return (
        eleve: <(String, String)>[
          (k.coursSemaine, '${cours.length}'),
          if (durees.length == 1)
            (k.duree, k.minutes(n: durees.single)),
        ],
        titreCours: k.coursDe(dePrenom: deDevant(prenomEleve)),
        cours: <CarteCours>[for (final c in cours) c.carte],
      );
    },
  );
}

/// « Votre nouvel eleve » depuis la classe de l'enseignant : ce que sa liste de
/// classe montre deja, et les seances de cette classe. Ni matricule, ni nom de
/// famille, ni paiement, ni coordonnees.
Future<FicheLue> lireVotreNouvelEleveEnseignant(
  WidgetRef ref, {
  required String eleveId,
  required String prenom,
  required String groupeId,
  required String classe,
  required DateTime maintenant,
  String? niveau,
  String? reprise,
  String? aPreparer,
}) async {
  final String? moi = fuseauChezMoi(maintenant);
  final List<SeanceEnseignant> seances = <SeanceEnseignant>[
    for (final SeanceEnseignant s in await ref.read(
      seancesEnseignantProvider.future,
    ))
      if (s.groupeId == groupeId && s.fin.isAfter(maintenant)) s,
  ];
  if (seances.isEmpty) throw RefusImpression(RaisonRefus.sansCours, prenom);
  final InterlocuteursClasse? inter = await _sansEchec<InterlocuteursClasse>(
    () => ref.read(portInterlocuteursProvider).lire(groupeId),
  );
  // Une seule ville chez les familles : son heure s'ecrit ; plusieurs : rien,
  // pour ne pas laisser croire qu'une vaut pour toutes.
  final Set<String> villes = <String>{
    for (final FamillesDuFuseau f in inter?.familles ?? <FamillesDuFuseau>[])
      ?f.fuseau?.fuseau,
  };
  final FuseauVu? familles = villes.length == 1
      ? inter!.familles.first.fuseau
      : null;
  final ui.Image? photo = await _photo(ref, eleveId);
  return () {
    final k = t.papiers.fiche;
    final Map<String, ({int ordre, CarteCours carte})> parCreneau =
        <String, ({int ordre, CarteCours carte})>{};
    for (final SeanceEnseignant s in seances) {
      final DateTime ici = chezMoi(s.debut);
      final DateTime? la = familles?.muraleA(s.debut.toUtc());
      final bool ailleurs =
          la != null && (la.hour != ici.hour || la.minute != ici.minute);
      parCreneau['${ici.weekday}:${ici.hour}:${ici.minute}'] = (
        ordre: ici.weekday * 1440 + ici.hour * 60 + ici.minute,
        carte: CarteCours(
          jour: _jour(ici.weekday),
          heure: _hm(ici.hour, ici.minute),
          lieu: _ville(moi!),
          autreHeure: ailleurs ? _hm(la.hour, la.minute) : null,
          autreLieu: ailleurs
              ? k.chezLaFamille(ville: _ville(familles!.fuseau))
              : null,
        ),
      );
    }
    final List<({int ordre, CarteCours carte})> cours =
        parCreneau.values.toList()..sort((a, b) => a.ordre.compareTo(b.ordre));
    return FichePersonne(
      service: ServicePapier.planification,
      nom: prenom,
      etiquette: k.nouvelEleve,
      photo: photo,
      blocs: <BlocFaits>[
        BlocFaits.sansVides(prenom, <(String, String?)>[
          (k.classe, classe),
          (k.niveau, niveau),
          (k.coursSemaine, '${cours.length}'),
        ]),
      ],
      titreCours: k.vosCours(prenom: prenom),
      cours: <CarteCours>[for (final c in cours) c.carte],
      suivi: BlocFaits.sansVides(k.reprise, <(String, String?)>[
        (k.travaille, reprise),
        (k.aPreparer, aPreparer),
      ]),
    );
  };
}
