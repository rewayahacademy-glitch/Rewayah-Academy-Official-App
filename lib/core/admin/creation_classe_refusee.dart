/// Le conflit d'horaire que le serveur decrit dans le DETAIL d'un refus : la
/// classe et l'heure deja prises. Le texte SQL n'est jamais montre.
library;

import 'dart:convert' show jsonDecode;

import 'package:flutter/foundation.dart';

/// C1 / UX-020 (02/11/2026) : la classe et l'heure en conflit, lues dans le
/// DETAIL du refus de chevauchement (migration 20261105200000). Rien n'est
/// invente : un champ absent du DETAIL reste nul.
@immutable
class ConflitHoraire {
  /// Cree le conflit.
  const ConflitHoraire({
    required this.jour,
    required this.heure,
    this.classe,
    this.minute = 0,
    this.fuseau,
    this.date,
  });

  /// Le nom de la classe en conflit ; nul pour un eleve suivi seul ou une
  /// seance hors classe.
  final String? classe;

  /// Le jour ISO (1 = lundi, 7 = dimanche), dans [fuseau].
  final int jour;

  /// L'heure (0-23), dans [fuseau].
  final int heure;

  /// Les minutes (0 pour un creneau d'une heure pleine).
  final int minute;

  /// Le fuseau IANA de la classe en conflit.
  final String? fuseau;

  /// La date locale d'une seance datee ; nulle pour un horaire recurrent.
  final String? date;

  @override
  bool operator ==(Object other) =>
      other is ConflitHoraire &&
      other.classe == classe &&
      other.jour == jour &&
      other.heure == heure &&
      other.minute == minute &&
      other.fuseau == fuseau &&
      other.date == date;

  @override
  int get hashCode => Object.hash(classe, jour, heure, minute, fuseau, date);
}

/// Le JSON pose a la fin du DETAIL d'un refus de chevauchement, ou `null` :
/// pas de DETAIL, pas d'objet, ou un objet illisible (jamais d'exception).
Map<String, dynamic>? jsonDuDetail(String? detail) {
  if (detail == null) return null;
  final int debut = detail.indexOf('{');
  if (debut < 0) return null;
  try {
    final Object? lu = jsonDecode(detail.substring(debut));
    return lu is Map<String, dynamic> ? lu : null;
  } on FormatException {
    return null;
  }
}

/// Le conflit decrit par le DETAIL [detail], ou `null` s'il n'en decrit pas
/// (jour ou heure absents ou hors bornes).
ConflitHoraire? conflitDuDetail(String? detail) {
  final Map<String, dynamic>? json = jsonDuDetail(detail);
  if (json == null) return null;
  final Object? jour = json['jour'];
  final Object? heure = json['heure'];
  if (jour is! num || heure is! num) return null;
  if (jour < 1 || jour > 7 || heure < 0 || heure > 23) return null;
  final Object? minute = json['minute'];
  final Object? classe = json['classe'];
  final Object? fuseau = json['fuseau'];
  final Object? date = json['date'];
  return ConflitHoraire(
    classe: classe is String && classe.trim().isNotEmpty ? classe.trim() : null,
    jour: jour.toInt(),
    heure: heure.toInt(),
    minute: minute is num && minute >= 0 && minute < 60 ? minute.toInt() : 0,
    fuseau: fuseau is String && fuseau.isNotEmpty ? fuseau : null,
    date: date is String && date.isNotEmpty ? date : null,
  );
}
