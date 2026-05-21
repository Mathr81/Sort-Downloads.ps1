# Sort-Downloads.ps1

[![PowerShell](https://img.shields.io/badge/PowerShell-7.0+-5391FE.svg?style=flat-square&logo=powershell)](https://microsoft.com/powershell)
[![Platform](https://img.shields.io/badge/Platform-Windows-0078D6.svg?style=flat-square&logo=windows)](https://microsoft.com/windows)
[![License](https://img.shields.io/badge/License-MIT-green.svg?style=flat-square)](LICENSE)

Un script PowerShell robuste, léger et configurable conçu pour organiser et désencombrer automatiquement votre dossier `Downloads` (Téléchargements) en triant les fichiers et dossiers par catégories logiques.

---

## ✨ Fonctionnalités clés

- **🗂️ Tri par Catégories** : Répartit automatiquement vos fichiers parmi plus de 15 catégories prédéfinies (Images, Documents, Code, Modèles 3D, Playlists, Sauvegardes de jeux, etc.).
- **📥 Concept d'Inbox (Période de grâce)** : Les nouveaux téléchargements restent à la racine pendant une période configurable (par défaut `3` jours). Cela vous permet d'accéder rapidement à vos fichiers récents avant qu'ils ne soient archivés.
- **👁️ Mode Surveillance en temps réel (`-Watch`)** : Écoute les événements du système de fichiers pour trier les fichiers à la volée. Un balayage périodique (toutes les 30 minutes) s'occupe de déplacer les éléments qui ont dépassé leur période de grâce.
- **📂 Regroupement des Dossiers (`Folders`)** : Les sous-dossiers créés manuellement ou issus de décompressions à la racine de vos téléchargements sont isolés dans un répertoire parent unique nommé `Folders`.
- **🗑️ Détection intelligente des doublons exacts** : Si un fichier identique (même taille, même contenu SHA256) existe déjà dans sa catégorie cible, la nouvelle copie à la racine est automatiquement supprimée au lieu d'être renommée inutilement.
- **🔒 Protection des fichiers verrouillés** : Le script détecte les fichiers en cours d'utilisation (téléchargement par le navigateur ou partage actif via client Torrent) et reporte leur tri pour éviter de corrompre vos transferts.
- **🔄 Option d'annulation (`-Undo`)** : Permet de restaurer les fichiers déplacés lors de la dernière session de tri à leur emplacement d'origine en cas d'erreur.
- **🚫 Masques d'exclusions personnalisés** : Ignorez certains fichiers ou dossiers spécifiques grâce à des jokers (`*IMPORTANT*`, `Projet_Temp*`).

---

## 📂 Structure du tri cible

Une fois le script exécuté, la racine de votre dossier `Téléchargements` se structure de la manière suivante :

```text
Downloads/
├── .sort-log.json       # Historique pour la fonction d'annulation
├── 3D/                  # .stl, .step, .gcode, .blend, dxf...
├── Apps/                # .apk, .ipa, .aab, .jar...
├── Archives/            # .zip, .rar, .7z, .iso, .dmg...
├── Audio/               # .mp3, .wav, .flac...
├── Config/              # .conf, .ovpn, .key, .pem, .rmskin...
├── Documents/           # .pdf, .docx, .xlsx, .txt, .log...
├── Folders/             # Dossiers et répertoires physiques triés
├── Images/              # .jpg, .png, .svg, .icns...
├── Installers/          # .exe, .msi, .msix, .appx...
├── Misc/                # Fichiers sans extension ou non reconnus (.pgn, .lottie...)
├── Playlists/           # .m3u, .m3u8, .xspf...
├── SaveGames/           # .sav...
├── Torrents/            # .torrent, .magnet...
└── Videos/              # .mp4, .mkv, .avi, .mpeg...