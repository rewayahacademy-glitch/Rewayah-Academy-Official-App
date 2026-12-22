// Le numero WhatsApp officiel de l'academie (directeur, 22/12/2026). Une seule
// ecriture pour l'aide, les papiers et l'ouverture de la conversation ; les
// courriels ont la leur (`supabase/functions/_shared/courriel/gabarit.ts`).
//
// Le directeur craint les spams : les familles et les enseignants admis le
// voient, jamais un candidat, ni un ecran ouvert sans compte, ni une image a
// partager.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../admin/whatsapp_direction.dart';

/// Comment joindre l'academie.
abstract final class ContactAcademie {
  /// Le numero, d'un seul tenant.
  static const String whatsapp = '+44\u00a020\u00a04620\u00a06465';

  /// Le meme, lu de gauche a droite dans un texte arabe.
  static const String whatsappIsole = '\u2066$whatsapp\u2069';

  /// Le site public.
  static const String site = 'rewayahacademy.com';

  /// L'adresse electronique.
  static const String courriel = 'contact@rewayahacademy.com';
}

/// Ouvre la conversation avec l'academie, dans le WhatsApp de la personne.
final Provider<Future<void> Function()> ouvrirWhatsappAcademieProvider =
    Provider<Future<void> Function()>(
      (Ref ref) =>
          () => ref.read(ouvreurWhatsappProvider)(
            ContactAcademie.whatsapp,
            professionnel: false,
          ),
    );
