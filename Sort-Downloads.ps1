# ============================================================
#  Sort-Downloads.ps1  —  Tri automatique du dossier Downloads
#  Usage : .\Sort-Downloads.ps1 [-Watch] [-DryRun] [-Undo] [-GraceDays 3]
# ============================================================

param(
    [switch]$Watch,                     # Lance la surveillance en temps réel
    [switch]$DryRun,                    # Simule sans déplacer les fichiers
    [switch]$Undo,                      # Annule le dernier tri (restaure les fichiers)
    [int]$GraceDays = 3,                # Nb de jours d'attente (Inbox) avant tri (0 = tri immédiat)
    [string[]]$ExcludePatterns = @()    # Masques d'exclusion (ex : @("Important*", "*A-garder*"))
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# ── Configuration ──────────────────────────────────────────
$Source  = "$env:USERPROFILE\Downloads"
$LogFile = "$env:USERPROFILE\Downloads\.sort-log.json"

$Categories = [ordered]@{
    "Images"     = @(".jpg",".jpeg",".png",".gif",".webp",".avif",".bmp",".svg",".tiff",".ico",".heic",".heif",".icns")
    "Videos"     = @(".mp4",".mkv",".mov",".avi",".wmv",".flv",".webm",".m4v",".ts",".vob",".mpeg")
    "Documents"  = @(".pdf",".docx",".doc",".xlsx",".xls",".pptx",".ppt",".txt",".csv",".odt",".odp",".rtf",".md",".epub",".log")
    "Audio"      = @(".mp3",".wav",".flac",".aac",".ogg",".m4a",".wma",".opus",".aiff")
    "Installers" = @(".exe",".msi",".msix",".appx")
    "Archives"   = @(".zip",".rar",".7z",".tar",".gz",".bz2",".xz",".iso",".dmg",".mrpack")
    "Code"       = @(".py",".js",".ts",".html",".css",".json",".xml",".yaml",".yml",".sh",".ps1",".bat",".c",".cpp",".java",".cs",".go",".rs",".php",".rb",".sql",".ahk",".ipynb",".ny")
    "Fonts"      = @(".ttf",".otf",".woff",".woff2",".eot")
    "3D"         = @(".stl",".obj",".fbx",".blend",".3mf",".gltf",".glb",".gcode",".blend1",".f3d",".step",".sldprt",".dxf")
    "Torrents"   = @(".torrent",".magnet")
    "Playlists"  = @(".m3u8",".m3u",".m4u",".xspf")
    "Apps"       = @(".apk",".ipa",".aab",".jar")
    "Config"     = @(".conf",".ovpn",".key",".pem",".rmskin")
    "SaveGames"  = @(".sav")
    "Misc"       = @(".pgn",".nwa",".lottie") # Fichiers inclassables d'office
}

# ── Helpers ────────────────────────────────────────────────
function Write-Log {
    param([string]$Message, [string]$Level = "INFO")
    $timestamp = Get-Date -Format "HH:mm:ss"
    $color = switch ($Level) {
        "OK"   { "Green"  }
        "SKIP" { "DarkGray" }
        "WARN" { "Yellow" }
        "DRY"  { "Cyan"   }
        "INFO" { "White"  }
        default{ "White"  }
    }
    Write-Host "[$timestamp] " -NoNewline -ForegroundColor DarkGray
    Write-Host $Message -ForegroundColor $color
}

function Get-CategoryForExt {
    param([string]$Ext)
    foreach ($cat in $Categories.Keys) {
        if ($Categories[$cat] -contains $Ext) { return $cat }
    }
    return $null
}

function Ensure-Dir {
    param([string]$Path)
    if (-not (Test-Path $Path)) {
        if (-not $DryRun) { New-Item -ItemType Directory -Path $Path | Out-Null }
    }
}

function Test-FileLocked {
    param([string]$Path)
    if (-not (Test-Path $Path)) { return $false }
    try {
        $stream = [System.IO.File]::Open($Path, 'Open', 'Write', 'None')
        if ($stream) {
            $stream.Close()
            return $false
        }
    } catch {
        return $true
    }
    return $false
}

function Test-Excluded {
    param([string]$Name)
    foreach ($pattern in $ExcludePatterns) {
        if ($Name -like $pattern) { return $true }
    }
    return $false
}

function Save-LogEntry {
    param([array]$Moves)
    $entry = @{
        Date  = (Get-Date -Format "yyyy-MM-dd HH:mm:ss")
        Moves = $Moves
    }
    $history = @()
    if (Test-Path $LogFile) {
        try { $history = (Get-Content $LogFile | ConvertFrom-Json) }
        catch { $history = @() }
        if ($history -isnot [array]) { $history = @($history) }
    }
    $history += $entry
    if ($history.Count -gt 500) { $history = $history[-500..-1] }
    $history | ConvertTo-Json -Depth 5 | Set-Content $LogFile
}

# ── Tri principal ───────────────────────────────────────────
function Sort-Downloads {
    param([switch]$Silent)

    $moves  = @()
    $counts = @{}
    $Categories.Keys | ForEach-Object { $counts[$_] = 0 }
    $counts["Folders"] = 0 # Compteur pour les dossiers déplacés

    # 1. Tri des fichiers
    $files = Get-ChildItem -Path $Source -File | Where-Object {
        ($_.Name -notmatch '^\.' ) -and
        ($_.Name -notmatch '~\$' ) -and
        ($_.Name -ne [System.IO.Path]::GetFileName($LogFile)) -and
        ($_.Extension -ne ".tmp") -and
        ($_.Extension -ne ".crdownload") -and
        ($_.Extension -ne ".part") -and
        (-not (Test-Excluded -Name $_.Name))
    }

    foreach ($file in $files) {
        # Gestion de l'Inbox (Période de grâce)
        $fileAge = (Get-Date) - $file.LastWriteTime
        if ($GraceDays -gt 0 -and $fileAge.TotalDays -lt $GraceDays) {
            if (-not $Silent) {
                $daysRemaining = [Math]::Round($GraceDays - $fileAge.TotalDays, 1)
                Write-Log "Inbox (récent)  : $($file.Name) (tri prévu dans $daysRemaining jour(s))" "SKIP"
            }
            continue
        }

        # Ignore si le fichier est en cours d'utilisation/téléchargement
        if (Test-FileLocked -Path $file.FullName) {
            if (-not $Silent) { Write-Log "Fichier occupé  : $($file.Name) (en cours de transfert/écriture)" "SKIP" }
            continue
        }

        $ext = $file.Extension.ToLower()
        $cat = Get-CategoryForExt -Ext $ext
        if (-not $cat) {
            $cat = "Misc" # Les fichiers non gérés vont dans Misc par défaut
        }

        $destDir  = Join-Path $Source $cat
        $destFile = Join-Path $destDir $file.Name

        Ensure-Dir -Path $destDir

        # Gestion des conflits de nom et détection intelligente de doublon
        if (Test-Path $destFile) {
            # Si la taille concorde, calcul et comparaison du SHA256 pour éviter la duplication inutile
            if ($file.Length -eq (Get-Item $destFile).Length) {
                $sourceHash = (Get-FileHash -Path $file.FullName -Algorithm SHA256).Hash
                $destHash   = (Get-FileHash -Path $destFile -Algorithm SHA256).Hash
                if ($sourceHash -eq $destHash) {
                    if ($DryRun) {
                        Write-Log "[DRY-RUN] Doublon identique détecté : $($file.Name) (sera supprimé)" "DRY"
                    } else {
                        Remove-Item -Path $file.FullName -Force
                        if (-not $Silent) { Write-Log "Doublon supprimé : $($file.Name) (déjà présent dans $cat)" "WARN" }
                    }
                    continue
                }
            }
            
            if ($destFile -ne $file.FullName) {
                $base    = [System.IO.Path]::GetFileNameWithoutExtension($file.Name)
                $stamp   = Get-Date -Format "yyyyMMdd-HHmmss"
                $newName = "${base}_${stamp}${ext}"
                $destFile = Join-Path $destDir $newName
            }
        }

        if ($DryRun) {
            Write-Log "[DRY-RUN]  $($file.Name)  →  $cat" "DRY"
        } else {
            Move-Item -Path $file.FullName -Destination $destFile -Force
            $moves += @{ From = $file.FullName; To = $destFile }
            $counts[$cat]++
            if (-not $Silent) { Write-Log "Déplacé        : $($file.Name)  →  $cat" "OK" }
        }
    }

    # 2. Tri des dossiers physiques (hors dossiers de catégories et masqués)
    $excludedFolders = $Categories.Keys + "Folders"
    $dirs = Get-ChildItem -Path $Source -Directory | Where-Object {
        ($_.Name -notmatch '^\.') -and
        ($_.Name -notin $excludedFolders) -and
        (-not (Test-Excluded -Name $_.Name))
    }

    foreach ($dir in $dirs) {
        # Gestion de l'Inbox pour les dossiers
        $dirAge = (Get-Date) - $dir.LastWriteTime
        if ($GraceDays -gt 0 -and $dirAge.TotalDays -lt $GraceDays) {
            if (-not $Silent) {
                $daysRemaining = [Math]::Round($GraceDays - $dirAge.TotalDays, 1)
                Write-Log "Inbox (Dossier) : $($dir.Name) (tri prévu dans $daysRemaining jour(s))" "SKIP"
            }
            continue
        }

        $destDirParent = Join-Path $Source "Folders"
        $destDir       = Join-Path $destDirParent $dir.Name

        Ensure-Dir -Path $destDirParent

        # Conflit de nom pour un dossier
        if (Test-Path $destDir) {
            if ($destDir -ne $dir.FullName) {
                $stamp   = Get-Date -Format "yyyyMMdd-HHmmss"
                $destDir = Join-Path $destDirParent "$($dir.Name)_$stamp"
            }
        }

        if ($DryRun) {
            Write-Log "[DRY-RUN] Dossier: $($dir.Name)  →  Folders" "DRY"
        } else {
            Move-Item -Path $dir.FullName -Destination $destDir -Force
            $moves += @{ From = $dir.FullName; To = $destDir }
            $counts["Folders"]++
            if (-not $Silent) { Write-Log "Dossier déplacé: $($dir.Name)  →  Folders" "OK" }
        }
    }

    if (-not $DryRun -and $moves.Count -gt 0) {
        Save-LogEntry -Moves $moves
    }

    # Résumé global
    if (-not $Silent -or $moves.Count -gt 0) {
        Write-Host ""
        Write-Host "──────────────────────────────" -ForegroundColor DarkGray
        if ($DryRun) {
            Write-Host " [DRY-RUN] Aucun élément déplacé." -ForegroundColor Cyan
        } else {
            $total = ($counts.Values | Measure-Object -Sum).Sum
            Write-Host " Tri terminé — $total élément(s) traité(s)" -ForegroundColor Green
            foreach ($cat in $counts.Keys) {
                if ($counts[$cat] -gt 0) {
                    Write-Host "   $cat : $($counts[$cat])" -ForegroundColor DarkCyan
                }
            }
        }
        Write-Host "──────────────────────────────" -ForegroundColor DarkGray
    }
}

# ── Annulation ─────────────────────────────────────────────
function Undo-LastSort {
    if (-not (Test-Path $LogFile)) {
        Write-Log "Aucun historique trouvé." "WARN"
        return
    }

    $history = Get-Content $LogFile | ConvertFrom-Json
    if ($history -isnot [array]) { $history = @($history) }
    if ($history.Count -eq 0) {
        Write-Log "L'historique est vide." "WARN"
        return
    }

    $last = $history[-1]
    Write-Host ""
    Write-Host " Annulation du tri du $($last.Date)" -ForegroundColor Yellow
    Write-Host " $($last.Moves.Count) élément(s) à restaurer" -ForegroundColor Yellow
    Write-Host ""

    $restored = 0
    foreach ($move in $last.Moves) {
        if (Test-Path $move.To) {
            $dir = [System.IO.Path]::GetDirectoryName($move.From)
            if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
            Move-Item -Path $move.To -Destination $move.From -Force
            Write-Log "Restauré   : $(Split-Path $move.To -Leaf)" "OK"
            $restored++
        } else {
            Write-Log "Introuvable: $(Split-Path $move.To -Leaf)" "WARN"
        }
    }

    $history = $history[0..($history.Count - 2)]
    if ($history.Count -gt 0) {
        $history | ConvertTo-Json -Depth 5 | Set-Content $LogFile
    } else {
        Remove-Item $LogFile -Force
    }

    Write-Host ""
    Write-Host " $restored élément(s) restauré(s)." -ForegroundColor Green
}

# ── Watcher temps réel ──────────────────────────────────────
function Start-Watcher {
    Write-Host ""
    Write-Host " Surveillance active sur : $Source" -ForegroundColor Cyan
    if ($GraceDays -gt 0) {
        Write-Host " Mode Inbox activé : les éléments restent à la racine pendant $GraceDays jour(s)." -ForegroundColor Yellow
    }
    Write-Host " Ctrl+C pour arrêter." -ForegroundColor DarkGray
    Write-Host ""

    Sort-Downloads

    $watcher = [System.IO.FileSystemWatcher]::new($Source)
    $watcher.NotifyFilter        = [System.IO.NotifyFilters]::FileName -bor [System.IO.NotifyFilters]::DirectoryName
    $watcher.EnableRaisingEvents = $true

    $msgData = @{
        Categories      = $Categories
        Source          = $Source
        LogFile         = $LogFile
        GraceDays       = $GraceDays
        ExcludePatterns = $ExcludePatterns
    }

    $action = {
        $cfg = $Event.MessageData
        if ($cfg.GraceDays -gt 0) { return } # Les nouveaux éléments attendent le balayage périodique

        Start-Sleep -Seconds 3

        $filePath = $Event.SourceEventArgs.FullPath
        $fileName = [System.IO.Path]::GetFileName($filePath)

        if ($fileName -match '^\.' -or $fileName -match '~\$') { return }
        
        # Vérification locale des exclusions
        $isExcluded = $false
        foreach ($pattern in $cfg.ExcludePatterns) {
            if ($fileName -like $pattern) { $isExcluded = $true; break }
        }
        if ($isExcluded) { return }

        if (-not (Test-Path $filePath)) { return }

        $isDir = [System.IO.Directory]::Exists($filePath)
        $excludedFolders = $cfg.Categories.Keys + "Folders"

        if ($isDir) {
            # Éviter de trier nos propres dossiers de catégories créés à la volée
            if ($fileName -in $excludedFolders) { return }
            $cat = "Folders"
            $ext = ""
        } else {
            $ext = [System.IO.Path]::GetExtension($filePath).ToLower()
            if ($ext -in @(".tmp",".crdownload",".part")) { return }
            
            $cat = $null
            foreach ($c in $cfg.Categories.Keys) {
                if ($cfg.Categories[$c] -contains $ext) { $cat = $c; break }
            }
            if (-not $cat) { $cat = "Misc" }
        }

        # S'assurer que l'écriture du fichier/dossier est terminée
        $retry = 0
        while ($retry -lt 5 -and (
            [System.IO.File]::Exists($filePath) -and 
            ( (Get-Item $filePath).Length -eq 0 -or 
              [System.IO.File]::Open($filePath, 'Open', 'Write', 'None').Close() -eq $null )
        )) {
            Start-Sleep -Seconds 2
            $retry++
        }

        $destDir  = Join-Path $cfg.Source $cat
        $destFile = Join-Path $destDir $fileName

        if (-not (Test-Path $destDir)) { New-Item -ItemType Directory -Path $destDir | Out-Null }

        if ((Test-Path $destFile) -and ($destFile -ne $filePath)) {
            $base     = [System.IO.Path]::GetFileNameWithoutExtension($fileName)
            $stamp    = Get-Date -Format "yyyyMMdd-HHmmss"
            $destFile = Join-Path $destDir "${base}_${stamp}${ext}"
        }

        try {
            Move-Item -Path $filePath -Destination $destFile -Force
            $ts = Get-Date -Format "HH:mm:ss"
            Write-Host "[$ts] " -NoNewline -ForegroundColor DarkGray
            Write-Host "Nouveau    : $fileName  →  $cat" -ForegroundColor Green

            $entry = @{ Date = (Get-Date -Format "yyyy-MM-dd HH:mm:ss"); Moves = @(@{ From = $filePath; To = $destFile }) }
            $history = @()
            if (Test-Path $cfg.LogFile) {
                try { $history = (Get-Content $cfg.LogFile | ConvertFrom-Json) } catch {}
                if ($history -isnot [array]) { $history = @($history) }
            }
            $history += $entry
            if ($history.Count -gt 500) { $history = $history[-500..-1] }
            $history | ConvertTo-Json -Depth 5 | Set-Content $cfg.LogFile
        } catch {
            Write-Host "Erreur de déplacement : $fileName — $_" -ForegroundColor Red
        }
    }

    Register-ObjectEvent -InputObject $watcher -EventName Created -Action $action -MessageData $msgData | Out-Null

    $lastSweep = [DateTime]::MinValue

    try {
        while ($true) {
            # Balayage périodique pour traiter l'Inbox (toutes les 30 minutes)
            if (((Get-Date) - $lastSweep).TotalMinutes -ge 30) {
                if ($lastSweep -ne [DateTime]::MinValue) {
                    Write-Log "Vérification de l'Inbox (fichiers/dossiers matures)..." "INFO"
                }
                Sort-Downloads -Silent
                $lastSweep = Get-Date
            }
            Start-Sleep -Seconds 5
        }
    } finally {
        $watcher.EnableRaisingEvents = $false
        $watcher.Dispose()
        Write-Host "`n Surveillance arrêtée." -ForegroundColor Yellow
    }
}

# ── Point d'entrée ──────────────────────────────────────────
Write-Host ""
Write-Host " ▼ Sort-Downloads" -ForegroundColor White
if ($DryRun)  { Write-Host "   Mode DRY-RUN activé — aucun élément ne sera déplacé" -ForegroundColor Cyan }
Write-Host ""

if ($Undo) {
    Undo-LastSort
} elseif ($Watch) {
    Start-Watcher
} else {
    Sort-Downloads
}