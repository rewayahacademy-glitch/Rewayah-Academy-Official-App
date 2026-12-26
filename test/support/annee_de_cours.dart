// Un an de cours et trois enfants : l'epreuve de l'historique (« apres 1 mois
// ou 2, on devra scroller des dizaines de pages », directeur, 25/12/2026).
// Prenoms inventes, aucune photo, aucune donnee reelle.

import 'package:rewayah_academy/core/appairage/service_appairage.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/point_seance/port_point_seance.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/core/seance_annulee/motif_annulation.dart';

/// Un enfant, ses jours de cours, l'heure et sa classe.
class EnfantEssai {
  /// Cree l'enfant.
  const EnfantEssai(this.eleve, this.jours, this.heure, this.classe);

  /// Son profil.
  final EleveDuFoyer eleve;

  /// Ses jours de cours (1 = lundi).
  final List<int> jours;

  /// L'heure du cours.
  final int heure;

  /// Sa classe : identifiant et nom.
  final (String, String) classe;
}

EnfantEssai _enfant(
  String id,
  String prenom,
  List<int> jours,
  int heure,
  (String, String) classe,
) => EnfantEssai(
  EleveDuFoyer(
    id: id,
    prenom: prenom,
    identifiantImmuable: 'STUD-$id',
    mode: InterfaceMode.standard,
    camera: CameraPolicy.allowed,
  ),
  jours,
  heure,
  classe,
);

/// Ce qui s'est passe au cours.
enum _Sort { present, renforcer, retard, partielle, absent, excuse, annule }

/// Fixe, jamais tire au hasard. Decembre du premier enfant montre chaque
/// signe ; les autres mois sont ordinaires.
_Sort _sort(int enfant, DateTime jour) {
  if (jour.year == 2026 && jour.month == 12 && enfant == 0) {
    return switch (jour.day) {
      2 || 7 => _Sort.renforcer,
      11 => _Sort.retard,
      16 => _Sort.absent,
      21 => _Sort.annule,
      _ => _Sort.present,
    };
  }
  final int n = jour.difference(DateTime(2026)).inDays + enfant * 5;
  if (n % 53 == 0) return _Sort.annule;
  if (n % 37 == 0) return _Sort.absent;
  if (n % 29 == 0) return _Sort.excuse;
  if (n % 23 == 0) return _Sort.partielle;
  if (n % 19 == 0) return _Sort.retard;
  if (n % 11 == 0) return _Sort.renforcer;
  return _Sort.present;
}

/// Un an de cours, tel que le serveur le connait. L'annee finit le 25 decembre
/// 2026 : le dernier cours de Yasmine est ce jour-la, a 9 h.
class AnneeDeCours {
  /// Remplit l'annee. [arabe] : les prenoms et les classes tels qu'une famille
  /// arabophone les a ecrits ; [premier] : l'identifiant du premier enfant.
  AnneeDeCours({this.arabe = false, String premier = 'essai-eleve-1'})
    : enfants = <EnfantEssai>[
        _enfant(
          premier,
          arabe ? 'ياسمين' : 'Yasmine',
          const <int>[1, 3, 5],
          9,
          ('essai-classe-1', arabe ? 'النور' : 'An-Nour'),
        ),
        _enfant(
          'essai-eleve-2',
          arabe ? 'إلياس' : 'Ilyes',
          const <int>[2, 4, 6],
          10,
          ('essai-classe-2', arabe ? 'الفجر' : 'Al-Fajr'),
        ),
        _enfant(
          'essai-eleve-3',
          arabe ? 'مريم' : 'Mariam',
          const <int>[1, 3, 6],
          11,
          ('essai-classe-3', arabe ? 'الضحى' : 'Ad-Duha'),
        ),
      ] {
    for (int recul = 0; recul < 356; recul++) {
      final DateTime jour = DateTime(2026, 12, 25 - recul);
      for (final (int i, EnfantEssai e) in enfants.indexed) {
        if (e.jours.contains(jour.weekday)) _ajouter(i, e, jour);
      }
    }
  }

  /// Vrai : une famille arabophone.
  final bool arabe;

  /// Les enfants.
  final List<EnfantEssai> enfants;

  /// Les cours, le plus recent d'abord.
  final List<Seance> seances = <Seance>[];

  /// Les presences.
  final List<PresenceParticipant> presences = <PresenceParticipant>[];

  /// Les points de fin de seance, le plus recent d'abord.
  final List<SeancePassee> points = <SeancePassee>[];

  /// Un matin de fin d'annee, une heure apres le dernier cours de Yasmine.
  static DateTime maintenant() => DateTime(2026, 12, 25, 11);

  void _ajouter(int i, EnfantEssai e, DateTime jour) {
    final DateTime debut = DateTime(jour.year, jour.month, jour.day, e.heure);
    final _Sort sort = _sort(i, jour);
    String deux(int n) => '$n'.padLeft(2, '0');
    final String id = 's-$i-${jour.year}-${deux(jour.month)}-${deux(jour.day)}';
    seances.add(
      Seance(
        id: id,
        debut: debut,
        fin: debut.add(const Duration(hours: 1)),
        statut: sort == _Sort.annule
            ? StatutSeance.annulee
            : StatutSeance.terminee,
        eleveId: e.eleve.id,
        elevePrenom: e.eleve.prenom,
        eleveIdentifiant: e.eleve.identifiantImmuable,
        enseignantId: 'essai-enseignant',
        enseignantPrenom: arabe ? 'إدريس' : 'Idriss',
        enseignantIdentifiant: 'TEACH-ES-000001',
        groupeId: e.classe.$1,
        classeNom: e.classe.$2,
        motifAnnulation: sort == _Sort.annule
            ? MotifAnnulation(
                texte: arabe
                    ? 'المعلم متعب اليوم. ستصلكم المواعيد الجديدة قريبًا.'
                    : "L'enseignant est souffrant. Une nouvelle date vous "
                          'sera proposée.',
              )
            : null,
      ),
    );
    if (sort == _Sort.annule) return;
    final bool present = sort != _Sort.absent && sort != _Sort.excuse;
    presences.add(
      PresenceParticipant(
        seanceId: id,
        profilId: e.eleve.id,
        role: 'student',
        prenom: e.eleve.prenom,
        identifiantImmuable: e.eleve.identifiantImmuable,
        etat: switch (sort) {
          _Sort.absent => EtatPresence.absente,
          _Sort.excuse => EtatPresence.excusee,
          _ => EtatPresence.sortie,
        },
        consolide: true,
        debutSeance: debut,
        entreLe: present
            ? debut.add(Duration(minutes: sort == _Sort.retard ? 8 : 1))
            : null,
        minutesConnectees: switch (sort) {
          _Sort.absent || _Sort.excuse => 0,
          _Sort.partielle => 23,
          _Sort.retard => 52,
          _ => 59,
        },
        minutesPrevues: 60,
        retardMinutes: sort == _Sort.retard ? 8 : null,
        presenceTemps: switch (sort) {
          _Sort.absent => PresenceTemps.absente,
          _Sort.excuse => PresenceTemps.excusee,
          _Sort.partielle => PresenceTemps.partielle,
          _ => PresenceTemps.presente,
        },
      ),
    );
    points.add(
      SeancePassee(
        seanceId: id,
        debut: debut,
        presence: switch (sort) {
          _Sort.absent => PresencePoint.absente,
          _Sort.excuse => PresencePoint.excusee,
          _Sort.partielle => PresencePoint.partielle,
          _ => PresencePoint.presente,
        },
        reponse: !present
            ? null
            : sort == _Sort.renforcer
            ? ReponsePoint.aRenforcer
            : ReponsePoint.aSuivi,
        pageArret: present
            ? 582 - DateTime(2027).difference(jour).inDays ~/ 7
            : null,
      ),
    );
  }

  /// Ce que le serveur dit des derniers cours de [eleveId] (30 au plus).
  HistoriqueSeances historique(String eleveId) {
    final Set<String> siennes = <String>{
      for (final Seance s in seances)
        if (s.eleveId == eleveId) s.id,
    };
    final List<SeancePassee> siens = <SeancePassee>[
      for (final SeancePassee p in points)
        if (siennes.contains(p.seanceId)) p,
    ];
    return HistoriqueSeances(
      etape: 'Lire avec les voyelles',
      points: siens.length,
      acquis: 18,
      aRenforcer: siens.firstOrNull?.reponse == ReponsePoint.aRenforcer,
      aRenforcerDepuis: siens.firstOrNull?.debut,
      travail: siens.firstOrNull?.reponse == ReponsePoint.aRenforcer
          ? TravailPoint.cible
          : TravailPoint.relire,
      seances: siens.take(30).toList(),
    );
  }
}
