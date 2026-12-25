// Les vraies reponses du serveur pour les versements.
//
// `reponses_serveur.json` vient d'une base locale portant les migrations
// 20261226390520 à 20261226390630 : chaque reponse y est celle que la fonction
// rend, noms inventes.

import 'dart:convert';
import 'dart:io';

/// Les reponses, par cas.
final Map<String, dynamic> reponsesVersements = jsonDecode(
  File('test/support/versements/reponses_serveur.json').readAsStringSync(),
) as Map<String, dynamic>;
