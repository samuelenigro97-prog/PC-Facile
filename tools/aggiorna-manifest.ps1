# =============================================================================
# tools/aggiorna-manifest.ps1 - rigenera manifest.txt e le impronte .sha256
# -----------------------------------------------------------------------------
# Da eseguire (dalla radice del repository o da qualunque cartella) DOPO aver
# modificato uno dei file distribuiti sulla chiavetta:
#     pwsh ./tools/aggiorna-manifest.ps1      (oppure powershell -File ...)
# Aggiorna setup-pc.ps1.sha256, setup-mac.sh.sha256 e manifest.txt (hash
# minuscoli, fine riga LF). I test Pester falliscono se non sono allineati.
# Includono i file Wi-Fi del negozio (wifi/): scelta del proprietario, cosi'
# arrivano in automatico sulla chiavetta.
# =============================================================================
$ErrorActionPreference = 'Stop'
$radice = Split-Path $PSScriptRoot -Parent

# File che servono sulla chiavetta (Windows + Mac + Chromebook), nell'ordine di download.
$fileKit = @(
    'setup-pc.ps1',
    'setup-pc.ps1.sha256',
    'PC Facile Windows.bat',
    'Post Vendita.bat',
    'PC Facile Mac.command',
    'PC Facile Chromebook.html',
    'Scarica Ultima Versione.url',
    'setup-mac.sh',
    'setup-mac.sh.sha256',
    'LEGGIMI.md',
    'wifi/wifi.txt',
    'wifi/UNIEURO_EXPO.xml'
)

function Get-Sha256Minuscolo([string]$Percorso) {
    return (Get-FileHash -LiteralPath $Percorso -Algorithm SHA256).Hash.ToLower()
}
function Write-TestoLF([string]$Percorso, [string]$Testo) {
    [System.IO.File]::WriteAllText($Percorso, ($Testo -replace "`r`n", "`n"), (New-Object System.Text.UTF8Encoding($false)))
}

# 1) Impronte singole (usate da PC Facile.bat / PC Facile.command).
foreach ($script in @('setup-pc.ps1', 'setup-mac.sh')) {
    Write-TestoLF (Join-Path $radice "$script.sha256") ((Get-Sha256Minuscolo (Join-Path $radice $script)) + "`n")
}

# 2) Manifest (formato sha256sum: <hash><2 spazi><percorso>).
# Conserva eventuali hash preesistenti dei file wifi/ se non presenti nel clone pubblico.
$hashEsistenti = @{}
$manifestPath = Join-Path $radice 'manifest.txt'
if (Test-Path -LiteralPath $manifestPath) {
    foreach ($riga in (Get-Content -LiteralPath $manifestPath)) {
        if ($riga -match '^([0-9a-fA-F]{64})\s+(.+)$') {
            $hashEsistenti[$Matches[2].Trim()] = $Matches[1].ToLower()
        }
    }
}
$righe = @(
    '# manifest.txt - file della chiavetta PC Facile con il loro SHA256.',
    '# Generato da tools/aggiorna-manifest.ps1: NON modificare a mano.',
    '# Include i file Wi-Fi del negozio (wifi/wifi.txt, wifi/UNIEURO_EXPO.xml).'
)
foreach ($f in $fileKit) {
    $p = Join-Path $radice $f
    $chiave = $f -replace '\\', '/'
    if (-not (Test-Path -LiteralPath $p)) {
        if ($chiave -match '^(?i)wifi/' -and $hashEsistenti.ContainsKey($chiave)) {
            $righe += ('{0}  {1}' -f $hashEsistenti[$chiave], $chiave)
            continue
        }
        throw "File del kit mancante: $f"
    }
    $righe += ('{0}  {1}' -f (Get-Sha256Minuscolo $p), $chiave)
}
Write-TestoLF $manifestPath (($righe -join "`n") + "`n")
Write-Host "manifest.txt aggiornato ($($fileKit.Count) file)."
