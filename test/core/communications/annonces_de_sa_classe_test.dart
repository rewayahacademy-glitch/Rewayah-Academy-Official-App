// La page d'une Classe ne montre que SES annonces (directeur, 24/12/2026 :
// « dis-moi pourquoi les annonces ici ? »). Faux client d'un tuteur : deux
// Classes, une annonce par Classe, et une annonce de toute l'academie que le
// serveur rendrait si on la lui demandait. Elle a sa place, la cloche.

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/communications/communications_supabase.dart';
import 'package:rewayah_academy/core/communications/modeles_communication.dart';
import 'package:rewayah_academy/features/com_annonces/annonces_supabase.dart';
import 'package:rewayah_academy/features/com_annonces/port_annonces.dart';

const String _classe1 = '66666666-6666-4666-8666-666666666661';
const String _classe2 = '66666666-6666-4666-8666-666666666662';
const String _generale = '77777777-7777-4777-8777-777777777770';
const String _b1 = '77777777-7777-4777-8777-777777777771';
const String _b2 = '77777777-7777-4777-8777-777777777772';

Map<String, dynamic> _annonce(
  String id,
  String le, {
  required String? classeId,
  required String libelle,
}) => <String, dynamic>{
  'id': id,
  'titre': 'Titre $id',
  'texte': 'Texte',
  'publiee_le': le,
  'classe': classeId == null
      ? null
      : <String, dynamic>{'id': classeId, 'libelle': libelle},
  'auteur': <String, dynamic>{
    'id': 'administration',
    'nature': 'equipe',
    'fonction': 'administration',
  },
  'lue': false,
};

class _Libelles implements LibellesCommunication {
  const _Libelles();
  @override
  String classe(String libelle) => 'Classe $libelle';
  @override
  String administration() => 'Administration';
  @override
  String famille() => 'Famille';
  @override
  String enseignant({required String prenom, String? nom, String? titre}) =>
      prenom;
  @override
  String objet(TypeObjetLie type) => type.name;
  @override
  String publicAnnonce(String code) => 'public:$code';
}

void main() {
  // Le compteur dit quels appels partent.
  late List<String> appels;
  Future<Object?> serveur(String f, Map<String, dynamic> p) async {
    appels.add('$f ${p['p_groupe_id']}');
    if (f == 'com_annonces_classe_page') {
      final bool c1 = p['p_groupe_id'] == _classe1;
      return <String, dynamic>{
        'lignes': <Object>[
          c1
              ? _annonce(
                  _b1,
                  '2026-10-15T08:00:00Z',
                  classeId: _classe1,
                  libelle: 'An-Nour',
                )
              : _annonce(
                  _b2,
                  '2026-10-14T08:00:00Z',
                  classeId: _classe2,
                  libelle: 'Al-Fatiha',
                ),
        ],
        'total': 1,
        'suivant': null,
        'taille': 3,
        'peut_publier': false,
      };
    }
    // com_annonces_academie : A deux fois, dans le contexte de la Classe
    // demandee.
    final String? contexte = p['p_groupe_id'] as String?;
    final String libelle = contexte == _classe1 ? 'An-Nour' : 'Al-Fatiha';
    return <String, dynamic>{
      'annonces': <Object>[
        _annonce(
          _generale,
          '2026-10-16T08:00:00Z',
          classeId: contexte,
          libelle: libelle,
        ),
        _annonce(
          _generale,
          '2026-10-16T08:00:00Z',
          classeId: contexte,
          libelle: libelle,
        ),
      ],
    };
  }

  setUp(() => appels = <String>[]);

  test('deux Classes : chacune montre ses annonces, jamais celle de toute '
      'l academie', () async {
    final AnnoncesSupabase port = AnnoncesSupabase(
      serveur,
      libelles: const _Libelles(),
    );
    final AnnoncesDeLaClasse premiere = await port.annoncesDeClasse(_classe1);
    final AnnoncesDeLaClasse seconde = await port.annoncesDeClasse(_classe2);
    expect(premiere.lignes.map((AnnonceClasse a) => a.id), <String>[_b1]);
    expect(seconde.lignes.map((AnnonceClasse a) => a.id), <String>[_b2]);
    expect(premiere.lignes.single.classe.id, _classe1);
    expect(seconde.lignes.single.classe.id, _classe2);
  });

  test('une seule lecture par Classe, celle de la Classe', () async {
    await AnnoncesSupabase(
      serveur,
      libelles: const _Libelles(),
    ).annoncesDeClasse(_classe1);
    expect(appels, <String>['com_annonces_classe_page $_classe1']);
  });
}
