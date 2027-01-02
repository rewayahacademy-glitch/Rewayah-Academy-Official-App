// La progression d'un eleve invente, telle que `ma_progression` la rend.
import 'package:rewayah_academy/core/suivi/ma_progression.dart';

/// Les 17 sourates des bases, dans l'ordre du programme.
const List<(int, String, String)> _bases = <(int, String, String)>[
  (1, 'Al-Fatiha', 'الفاتحة'),
  (114, 'An-Nas', 'الناس'),
  (113, 'Al-Falaq', 'الفلق'),
  (112, 'Al-Ikhlas', 'الإخلاص'),
  (111, 'Al-Masad', 'المسد'),
  (110, 'An-Nasr', 'النصر'),
  (109, 'Al-Kafirun', 'الكافرون'),
  (108, 'Al-Kawthar', 'الكوثر'),
  (107, 'Al-Maun', 'الماعون'),
  (106, 'Quraych', 'قريش'),
  (105, 'Al-Fil', 'الفيل'),
  (104, 'Al-Humazah', 'الهمزة'),
  (103, 'Al-Asr', 'العصر'),
  (102, 'At-Takathur', 'التكاثر'),
  (101, 'Al-Qariah', 'القارعة'),
  (100, 'Al-Adiyat', 'العاديات'),
  (99, 'Az-Zalzalah', 'الزلزلة'),
];

const List<String> _etapes = <String>[
  'Les lettres',
  'Lire avec les voyelles',
  'Lire dans le Coran',
  "Les sourates courtes, d'Al-Masad à Az-Zalzalah",
];

/// La reponse du serveur : [validees] sourates sur 17, l'etape de rang [rang]
/// (0 a 3), et la page ou la classe reprend.
MaProgression progressionFactice({
  required int validees,
  int rang = 3,
  int? page = 602,
  bool nomsBruts = false,
  String? cohorte = 'enfant_6_9',
}) => MaProgression.depuisJson(<String, Object?>{
  'etape': <String, Object?>{
    'code': 'BASES-${rang + 1}',
    'nom': _etapes[rang],
    'ordre': rang + 1,
    'objectifs': <String>[],
    'page_reprise': page,
  },
  'niveau': <String, Object?>{'nom': 'Les bases', 'cohorte': cohorte},
  'eleve_voit_dates': true,
  'etapes_du_cycle': <Object?>[
    for (final (int i, String nom) in _etapes.indexed)
      <String, Object?>{
        'ordre': i + 1,
        'nom': nom,
        'statut': i < rang
            ? 'franchie'
            : i == rang
            ? 'en_cours'
            : 'a_venir',
        'objectifs': <String>[],
      },
  ],
  'sourates': <String, Object?>{
    'sourates_validees': validees,
    'sourates_total': _bases.length,
    'sourates': <Object?>[
      for (final (int i, (int, String, String) s) in _bases.indexed)
        <String, Object?>{
          'ordre': i + 1,
          'numero': s.$1,
          // Le nom que la production donne vraiment a la premiere sourate.
          'nom': nomsBruts && s.$1 == 1 ? 'Al-Faatiha' : s.$2,
          'nom_arabe': s.$3,
          'validee': i < validees,
        },
    ],
  },
})!;
