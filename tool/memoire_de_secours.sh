#!/usr/bin/env bash
# Prete du disque a la compilation Web sur la machine de GitHub.
#
# Depot prive : la machine n'a que 8 Go de memoire et 14 Go de disque libre au
# plus ; la compilation Web demande davantage de memoire que ca. On retire les
# outils livres avec la machine que l'application n'emploie jamais (Android,
# .NET, Haskell, CodeQL), puis on ouvre 6 Go de memoire sur le disque.
#
# Seulement pour la cible Web : la cible Android a besoin de son outillage.
set -euo pipefail

df -h / | tail -1
sudo rm -rf /usr/local/lib/android /usr/share/dotnet /opt/ghc /usr/local/.ghcup \
  /opt/hostedtoolcache/CodeQL /usr/share/swift
df -h / | tail -1

sudo fallocate -l 6G /memoire.img
sudo chmod 600 /memoire.img
sudo mkswap /memoire.img
sudo swapon /memoire.img
free -m
