// V1-E-ELEVES-FAMILLES-B : les notes internes d'un eleve (DECISIONS C3 :
// direction seulement, jamais d'information medicale, effacees avec le compte).
//
// Fonctions serveur de la PR #743 (`ajouter_note_eleve`, `lister_notes_eleve`,
// `retirer_note_eleve`), reponse uniforme : `lister_notes_eleve` rend
// `donnees: {notes: [{id, texte, auteur: {id, nom}, creeLe, retirable}],
// curseur}` ; ecrire exige `eleves.noter`, lire exige `eleves.voir` et
// `eleves.noter`. Le serveur ne peut pas verifier l'absence d'information
// medicale : l'ecran le dit sous le champ.
//
// LOT 5A (14/12/2026, ligne 19 de l'inventaire) : un contact fait hors de
// l'application (appel, WhatsApp, courriel, rencontre, autre) se note avec
// `noter_contact_eleve` ; la note porte son canal et son jour (`contact:
// {canal, le}`), l'auteur et l'heure d'ecriture comme toute note.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'reponse_geste.dart';

/// Une note interne.
class NoteEleve {
  /// Cree une note.
  const NoteEleve({
    required this.id,
    required this.texte,
    required this.retirable,
    this.auteur,
    this.creeLe,
    this.contactCanal,
    this.contactLe,
  });

  /// Lit une note du serveur ; nulle si elle n'a pas d'identifiant.
  static NoteEleve? depuisJson(Object? json) {
    if (json is! Map || json['id'] is! String) return null;
    final Object? a = json['auteur'];
    final Object? c = json['contact'];
    return NoteEleve(
      id: json['id'] as String,
      texte: (json['texte'] as String?) ?? '',
      retirable: json['retirable'] == true,
      auteur: a is Map ? a['nom'] as String? : null,
      creeLe: DateTime.tryParse((json['creeLe'] as String?) ?? ''),
      contactCanal: c is Map ? c['canal'] as String? : null,
      contactLe: c is Map
          ? DateTime.tryParse((c['le'] as String?) ?? '')
          : null,
    );
  }

  /// L'identifiant.
  final String id;

  /// Le texte.
  final String texte;

  /// Vrai si la personne connectee peut la retirer (son auteur).
  final bool retirable;

  /// Le nom de l'auteur.
  final String? auteur;

  /// La date d'ecriture.
  final DateTime? creeLe;

  /// Pour un contact hors de l'application : son canal (`appel`, `whatsapp`,
  /// `courriel`, `rencontre`, `autre`) ; nul pour une note.
  final String? contactCanal;

  /// Pour un contact : quand il a eu lieu.
  final DateTime? contactLe;
}

/// Les canaux d'un contact hors de l'application, dans l'ordre du choix.
const List<String> canauxContact = <String>[
  'appel',
  'whatsapp',
  'courriel',
  'rencontre',
  'autre',
];

/// Une page de notes.
class PageNotes {
  /// Cree une page.
  const PageNotes({required this.notes, this.curseur});

  /// Les notes, la plus recente d'abord (l'ordre du serveur).
  final List<NoteEleve> notes;

  /// Le curseur de la page suivante, nul a la fin.
  final String? curseur;
}

/// Les notes internes.
abstract interface class PortNotesEleve {
  /// Une page de notes (`lister_notes_eleve`).
  Future<PageNotes> lister(String eleveId, {String? curseur});

  /// `ajouter_note_eleve` ; leve [GesteRefuse] ou [CapaciteManquante].
  Future<ReponseGeste> ajouter(
    String eleveId,
    String texte, {
    required String cle,
  });

  /// `noter_contact_eleve` : un contact fait hors de l'application ([canal]
  /// parmi [canauxContact], [le] : quand) ; leve [GesteRefuse] ou
  /// [CapaciteManquante].
  Future<ReponseGeste> noterContact(
    String eleveId, {
    required String canal,
    required String texte,
    required DateTime le,
    required String cle,
  });

  /// `retirer_note_eleve` ; leve [GesteRefuse] (`non_auteur`, `introuvable`,
  /// `motif_requis`...) ou [CapaciteManquante].
  Future<ReponseGeste> retirer(
    String noteId, {
    required String motif,
    required String cle,
  });
}

/// L'adaptateur Supabase.
class NotesEleveSupabase implements PortNotesEleve {
  /// Cree l'adaptateur.
  const NotesEleveSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<PageNotes> lister(String eleveId, {String? curseur}) async {
    final ReponseGeste r = await appelerGeste(
      _client,
      'lister_notes_eleve',
      <String, Object?>{
        'p_eleve': eleveId,
        'p_curseur': curseur,
        'p_taille': 20,
      },
      // Une lecture : aucune relecture des listes (ligne 53, lot 2).
      signaler: false,
    );
    final Object? l = r.donnees['notes'];
    return PageNotes(
      notes: <NoteEleve>[
        if (l is List)
          for (final Object? n in l) ?NoteEleve.depuisJson(n),
      ],
      curseur: r.donnees['curseur'] as String?,
    );
  }

  @override
  Future<ReponseGeste> ajouter(
    String eleveId,
    String texte, {
    required String cle,
  }) => appelerGeste(_client, 'ajouter_note_eleve', <String, Object?>{
    'p_eleve': eleveId,
    'p_texte': texte,
    'p_cle_idempotence': cle,
  });

  @override
  Future<ReponseGeste> noterContact(
    String eleveId, {
    required String canal,
    required String texte,
    required DateTime le,
    required String cle,
  }) => appelerGeste(_client, 'noter_contact_eleve', <String, Object?>{
    'p_eleve': eleveId,
    'p_canal': canal,
    'p_texte': texte,
    'p_contact_le': le.toUtc().toIso8601String(),
    'p_cle_idempotence': cle,
  });

  @override
  Future<ReponseGeste> retirer(
    String noteId, {
    required String motif,
    required String cle,
  }) => appelerGeste(_client, 'retirer_note_eleve', <String, Object?>{
    'p_note': noteId,
    'p_motif': motif,
    'p_cle_idempotence': cle,
  });
}

/// Le port des notes internes.
final Provider<PortNotesEleve> portNotesEleveProvider =
    Provider<PortNotesEleve>(
      (Ref ref) => NotesEleveSupabase(Supabase.instance.client),
    );
