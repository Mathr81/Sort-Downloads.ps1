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
```

---

## 🚀 Utilisation

Ouvrez un terminal PowerShell (PowerShell 7+ recommandé) et utilisez les commandes suivantes :

### Options de commande

| Paramètre | Rôle |
|---|---|
| `-Watch` | Démarre la surveillance continue en arrière-plan. |
| `-DryRun` | Simule l'opération de tri (affiche ce qui serait fait sans déplacer de fichiers). |
| `-Undo` | Annule la dernière action de tri à l'aide de l'historique de log. |
| `-GraceDays <int>` | Nombre de jours avant qu'un fichier soit trié (valeur par défaut : `3`). Utilisez `0` pour un tri immédiat. |
| `-ExcludePatterns <string[]>` | Liste de masques de noms à ignorer complètement lors du tri. |

### Exemples d'exécution

* **Tri manuel standard (avec Inbox de 3 jours) :**
  ```powershell
  .\Sort-Downloads.ps1
  ```

* **Tri manuel immédiat (ignorer l'Inbox de 3 jours) :**
  ```powershell
  .\Sort-Downloads.ps1 -GraceDays 0
  ```

* **Simulation (Dry Run) pour vérifier ce qui va être déplacé :**
  ```powershell
  .\Sort-Downloads.ps1 -DryRun
  ```

* **Lancer la surveillance active en excluant certains fichiers :**
  ```powershell
  .\Sort-Downloads.ps1 -Watch -ExcludePatterns "Projet_En_Cours*", "CV-*.pdf"
  ```

* **Annuler le dernier tri effectué :**
  ```powershell
  .\Sort-Downloads.ps1 -Undo
  ```

---

## 🛠️ Installation et configuration de base

1. **Cloner ou télécharger le dépôt** :
   Récupérez le fichier `Sort-Downloads.ps1`.
2. **Déplacer le script** :
   Pour éviter que le script ne s'auto-classe dans la catégorie *Code*, placez-le en dehors de votre dossier `Téléchargements` (par exemple dans `C:\Users\VotreNom\Documents\Scripts\`).
3. **Autoriser l'exécution des scripts PowerShell (si nécessaire)** :
   Si Windows bloque l'exécution, lancez cette commande dans votre console en tant qu'administrateur :
   ```powershell
   Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser
   ```

---

## 🔄 Automatisation : Lancement au démarrage de Windows

Pour que la surveillance en arrière-plan fonctionne de manière autonome et invisible (sans ouvrir de fenêtre de terminal à l'écran), vous pouvez créer une tâche planifiée à l'aide de PowerShell.

Ouvrez une console **PowerShell en tant qu'administrateur** et exécutez les lignes suivantes (pensez à adapter `$ScriptPath` avec l'emplacement réel de votre fichier) :

```powershell
# 1. Définissez le chemin réel de votre script
$ScriptPath = "$env:USERPROFILE\Documents\Scripts\Sort-Downloads.ps1"

# 2. Configurez l'action en appelant conhost avec le paramètre --headless
$Action = New-ScheduledTaskAction -Execute "C:\Windows\System32\conhost.exe" -Argument "--headless pwsh.exe -NoProfile -File `"$ScriptPath`" -Watch -GraceDays 3"

# 3. Configurez le déclencheur à l'ouverture de votre session
$Trigger = New-ScheduledTaskTrigger -AtLogOn

# 4. Autoriser l'exécution sur batterie (PC portables)
$Settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries

# 5. Enregistrez la tâche (cela va écraser la tâche précédente)
Register-ScheduledTask -TaskName "Sort-Downloads-Watcher" -Action $Action -Trigger $Trigger -Settings $Settings -Description "Surveillance et tri en arrière-plan du dossier Téléchargements (Invisible)" -Force
```

*Pour supprimer la tâche planifiée plus tard, utilisez simplement la commande :*
```powershell
Unregister-ScheduledTask -TaskName "Sort-Downloads-Watcher" -Confirm:$false
```

---

## 📝 Personnalisation

Le dictionnaire `$Categories` au début du script est facilement éditable. Si vous souhaitez créer une nouvelle catégorie ou associer de nouvelles extensions à une catégorie existante, modifiez simplement cette structure ordonnée :

```powershell
$Categories = [ordered]@{
    "MaNouvelleCategorie" = @(".ext1", ".ext2")
    "Images"              = @(".jpg", ".png", ...)
    # ...
}
```

## ⚖️ Licence

Ce projet est distribué sous la licence [MIT](LICENSE). Vous pouvez librement l'utiliser, le modifier et le distribuer.