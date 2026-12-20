# =============================================================================
# Test Pester per setup-pc.ps1
# -----------------------------------------------------------------------------
# setup-pc.ps1 e' un unico file che "gira" dall'alto in basso (menu, controlli
# admin, installazioni): NON si puo' dot-sourcare per intero senza eseguirlo.
# Per testare le funzioni PURE senza effetti collaterali, le ESTRAGGO dal file
# con il parser di PowerShell (AST) e le definisco a scope GLOBALE, cosi' sono
# visibili in tutti i blocchi It (in Pester v5 lo scope conta). Restano sempre
# allineate alla vera sorgente, senza duplicare codice.
# =============================================================================

BeforeAll {
    $script:SetupPath = Join-Path (Split-Path $PSScriptRoot -Parent) 'setup-pc.ps1'
    if (-not (Test-Path $script:SetupPath)) { throw "setup-pc.ps1 non trovato: $script:SetupPath" }

    $ast = [System.Management.Automation.Language.Parser]::ParseFile($script:SetupPath, [ref]$null, [ref]$null)

    $script:FunzioniTestate = @(
        'Reset-ConsoleMode', 'Write-Titolo', 'Write-OK', 'Write-Info', 'Write-Errore', 'Add-Report',
        'New-PasswordCliente', 'New-EmailCliente',
        'Test-NomeSimile', 'Test-LnkJunk',
        'Get-OfflineDirs', 'Find-OfflineInstaller', 'Install-OfflinePackage', 'Stop-AppPopups', 'Select-DestinazioneUSB', 'Test-IsAppInstalled',
        'Invoke-WingetConBarra',
        'Get-StorageHealthInfo', 'Get-BatteryHealthInfo', 'Get-WindowsActivationStatus', 'Get-BitLockerRecovery',
        'Get-SystemHardwareDetails', 'Invoke-PcFacileDiagnostics', 'Install-VisualCRuntime',
        'Update-PannelloStatus', 'Open-PannelloOperatore', 'Set-SplitScreenLayout', 'Get-CredenzialiSalvatePannello',
        'Start-LocalCredServer', 'Stop-LocalCredServer',
        'Enable-SilentElevation', 'Restore-SilentElevation', 'Set-PreventSleep', 'Install-BrowsingProtectionExtension', 'Set-EdgeFirstRunPolicies',
        'New-WlanProfileXml', 'Connect-AutoWiFi', 'Save-StoreWiFiProfile',
        'Set-DatiCliente', 'Wait-DatiCliente', 'Get-DatiClienteTest', 'Read-DatiClienteConsole', 'Open-PaginaWeb',
        'Install-WindowsUpdateDrivers',
        'Convert-PngToIco', 'Get-AppxPackageIcon',
        'Get-FileWifiManifest', 'Test-PercorsoManifestSicuro', 'Read-ManifestPcFacile', 'Invoke-AggiornamentoUSB', 'Invoke-OrdinaChiavetta', 'Invoke-SelfUpdateIfOutdated', 'Test-CartellaKitUSB',
        'Get-DesktopIconPriority', 'Set-DesktopIconOrder',
        'Test-DatiClienteConfermati', 'Start-ServerPannello',
        'Get-AntivirusInstallati', 'Test-AvDaTenere', 'Get-AntivirusTerzi', 'Test-LinguaItaliana', 'Test-PuntoRipristinoOggi', 'Get-OsppPath',
        'Test-OfficeInstallato', 'Test-OfficeAttivato', 'Test-PassoGiaFatto', 'Test-VCRuntimePresente',
        'Start-LavoriInBackground', 'Complete-LavoriInBackground',
        'Save-SchedaConsegna'
    )
    $allFns = $ast.FindAll({
        param($n)
        $n -is [System.Management.Automation.Language.FunctionDefinitionAst]
    }, $true)
    $fnMap = @{}
    foreach ($f in $allFns) {
        if (-not $fnMap.ContainsKey($f.Name)) { $fnMap[$f.Name] = $f }
    }
    foreach ($nome in $script:FunzioniTestate) {
        $fn = $fnMap[$nome]
        if (-not $fn) { throw "Funzione '$nome' non trovata in setup-pc.ps1" }
        # Definisco la funzione a scope globale: cosi' e' visibile in ogni It.
        Set-Item -Path "function:global:$nome" -Value $fn.Body.GetScriptBlock()
    }
}

AfterAll {
    foreach ($nome in $script:FunzioniTestate) {
        Remove-Item -Path "function:global:$nome" -ErrorAction SilentlyContinue
    }
}

Describe 'setup-pc.ps1: la sorgente e'' sintatticamente valida' {
    It 'non ha errori di parsing' {
        $errs = $null
        [System.Management.Automation.Language.Parser]::ParseFile($script:SetupPath, [ref]$null, [ref]$errs) | Out-Null
        @($errs).Count | Should -Be 0
    }
}

Describe 'Invoke-WingetConBarra' {
    It 'propaga il codice firmato degli errori winget tramite cmd.exe' {
        $comSpecPrecedente = $env:ComSpec
        $env:ComSpec = 'cmd.exe'
        $Global:Test = $false
        $env:PESTER_TEST = $null
        Mock Start-Process {
            param($FilePath)
            if ($FilePath -ne $env:ComSpec) { throw 'winget avviato direttamente' }
            [pscustomobject]@{ HasExited = $true; ExitCode = -1978335138; Id = 123 }
        }
        try {
            Invoke-WingetConBarra -Nome 'WhatsApp' -WingetArgs @('install', '--id', '9NKSQGP7F2NH') |
                Should -Be -1978335138
        } finally {
            $env:ComSpec = $comSpecPrecedente
        }
    }
}

Describe 'New-PasswordCliente' {
    It 'costruisce Nome + 123! con iniziale maiuscola' {
        New-PasswordCliente -Base 'Rossi' | Should -BeExactly 'Rossi123!'
    }
    It 'usa solo il PRIMO nome (prima parola)' {
        New-PasswordCliente -Base 'Mario Rossi' | Should -BeExactly 'Mario123!'
        New-PasswordCliente -Base 'de luca'     | Should -BeExactly 'De123!'
    }
    It 'usa "Utente123!" se il nome e'' vuoto o OEM' {
        New-PasswordCliente -Base ''    | Should -BeExactly 'Utente123!'
        New-PasswordCliente -Base 'OEM' | Should -BeExactly 'Utente123!'
    }
    It 'soddisfa i requisiti Microsoft (maiuscola, minuscola, cifra, simbolo)' {
        $pw = New-PasswordCliente -Base 'Bianchi'
        $pw | Should -Match '[A-Z]'
        $pw | Should -Match '[a-z]'
        $pw | Should -Match '[0-9]'
        $pw | Should -Match '[^A-Za-z0-9]'
    }
}

Describe 'New-EmailCliente' {
    It 'genera un indirizzo @outlook.it di default' {
        New-EmailCliente -Base 'Rossi' | Should -Match '@outlook\.it$'
    }
    It 'e'' COGNOME+NOME attaccato, minuscolo e SENZA numeri' {
        New-EmailCliente -Base 'Mario Rossi' | Should -BeExactly 'rossimario@outlook.it'
    }
    It 'toglie i caratteri strani dalla parte prima della chiocciola' {
        $mail = New-EmailCliente -Base 'De Luca!'
        ($mail -split '@')[0] | Should -Match '^[a-z0-9]+$'
    }
    It 'rispetta il dominio del provider scelto' {
        New-EmailCliente -Base 'Rossi' -Dominio 'gmail.com' | Should -BeExactly 'rossi@gmail.com'
    }
    It 'usa "utente" se il nome e'' vuoto o OEM' {
        New-EmailCliente -Base ''    | Should -BeExactly 'utente@outlook.it'
        New-EmailCliente -Base 'OEM' | Should -BeExactly 'utente@outlook.it'
    }
}

Describe 'Test-NomeSimile' {
    It 'riconosce nomi che si contengono (a meno di spazi/punteggiatura)' {
        Test-NomeSimile 'Adobe Acrobat Reader' 'Adobe Acrobat' | Should -BeTrue
        Test-NomeSimile '7-Zip' '7-Zip File Manager'            | Should -BeTrue
        Test-NomeSimile 'VLC Media Player' 'VLC media player'   | Should -BeTrue
    }
    It 'distingue nomi diversi' {
        Test-NomeSimile 'Chrome' 'Firefox' | Should -BeFalse
    }
    It 'e'' falso se uno dei due e'' vuoto' {
        Test-NomeSimile '' 'Chrome' | Should -BeFalse
    }
}

Describe 'Test-LnkJunk' {
    It 'segnala i collegamenti spazzatura' {
        Test-LnkJunk 'Uninstall VLC'      | Should -BeTrue
        Test-LnkJunk 'Guida di 7-Zip'     | Should -BeTrue
        Test-LnkJunk 'Website'            | Should -BeTrue
    }
    It 'lascia passare le app vere' {
        Test-LnkJunk 'VLC media player'   | Should -BeFalse
        Test-LnkJunk 'Google Chrome'      | Should -BeFalse
    }
}

Describe 'Get-OfflineDirs' {
    It 'restituisce array di percorsi esistenti validi' {
        $dirs = Get-OfflineDirs
        $dirs | Should -Not -BeNullOrEmpty
        foreach ($d in $dirs) {
            Test-Path $d | Should -BeTrue
        }
    }
}

Describe 'Find-OfflineInstaller' {
    BeforeAll {
        $script:tempTestDir = Join-Path ([System.IO.Path]::GetTempPath()) "PcFacileTest_$(Get-Random)"
        $script:tempInstDir = Join-Path $script:tempTestDir "installers"
        New-Item -Path $script:tempInstDir -ItemType Directory -Force | Out-Null
        $Global:TargetDir = $script:tempTestDir

        $dummyBytes = [byte[]]::new(153600) # 150 KB
        [System.IO.File]::WriteAllBytes((Join-Path $script:tempInstDir "ChromeStandaloneSetup64.exe"), $dummyBytes)
        [System.IO.File]::WriteAllBytes((Join-Path $script:tempInstDir "7z2408-x64.exe"), $dummyBytes)
        [System.IO.File]::WriteAllBytes((Join-Path $script:tempInstDir "NRnR.exe"), $dummyBytes)
        [System.IO.File]::WriteAllBytes((Join-Path $script:tempInstDir "MCPR.exe"), $dummyBytes)
        [System.IO.File]::WriteAllBytes((Join-Path $script:tempInstDir "vc_redist.x64.exe"), $dummyBytes)
        [System.IO.File]::WriteAllBytes((Join-Path $script:tempInstDir "vc_redist.x86.exe"), $dummyBytes)
        [System.IO.File]::WriteAllBytes((Join-Path $script:tempInstDir "SpotifyFullSetup.exe"), $dummyBytes)
        
        # File corrotto/troppo piccolo (< 100 KB)
        [System.IO.File]::WriteAllBytes((Join-Path $script:tempInstDir "CorruptedApp_Setup.exe"), [byte[]]::new(512))
    }

    AfterAll {
        $Global:TargetDir = $null
        if (Test-Path $script:tempTestDir) {
            Remove-Item -Path $script:tempTestDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    }

    It 'trova Google Chrome per WingetId' {
        $found = Find-OfflineInstaller -WingetId 'Google.Chrome' -Nome 'Google Chrome'
        $found | Should -Not -BeNullOrEmpty
        $found | Should -Match 'ChromeStandaloneSetup64\.exe$'
    }

    It 'trova 7-Zip per Nome o WingetId' {
        $found = Find-OfflineInstaller -WingetId '7zip.7zip' -Nome '7-Zip'
        $found | Should -Not -BeNullOrEmpty
        $found | Should -Match '7z2408-x64\.exe$'
    }

    It 'trova Spotify per Nome o WingetId' {
        $found = Find-OfflineInstaller -WingetId 'Spotify.Spotify' -Nome 'Spotify'
        $found | Should -Not -BeNullOrEmpty
        $found | Should -Match 'SpotifyFullSetup\.exe$'
    }

    It 'trova i tool rimozione NRnR e MCPR' {
        $nrnr = Find-OfflineInstaller -Nome 'NRnR'
        $nrnr | Should -Not -BeNullOrEmpty
        $nrnr | Should -Match 'NRnR\.exe$'

        $mcpr = Find-OfflineInstaller -Nome 'MCPR'
        $mcpr | Should -Not -BeNullOrEmpty
        $mcpr | Should -Match 'MCPR\.exe$'
    }

    It 'trova i pacchetti Microsoft Visual C++ redistributable x64 e x86' {
        $vc64 = Find-OfflineInstaller -WingetId 'Microsoft.VCRedist.2015+.x64' -Nome 'Microsoft Visual C++ 2015-2022 (x64)'
        $vc64 | Should -Not -BeNullOrEmpty
        $vc64 | Should -Match 'vc_redist\.x64\.exe$'

        $vc86 = Find-OfflineInstaller -WingetId 'Microsoft.VCRedist.2015+.x86' -Nome 'Microsoft Visual C++ 2015-2022 (x86)'
        $vc86 | Should -Not -BeNullOrEmpty
        $vc86 | Should -Match 'vc_redist\.x86\.exe$'
    }

    It 'scarta file offline corrotti o vuoti (< 100 KB)' {
        $found = Find-OfflineInstaller -WingetId 'CorruptedApp' -Nome 'CorruptedApp'
        $found | Should -BeNullOrEmpty
    }

    It 'restituisce null se il pacchetto non esiste' {
        $found = Find-OfflineInstaller -WingetId 'NonEsistente.App' -Nome 'AppFantasma'
        $found | Should -BeNullOrEmpty
    }
}

Describe 'Install-OfflinePackage' {
    It 'completa con successo in modalita simulata/test' {
        $Global:Test = $true
        $res = Install-OfflinePackage -FilePath "/fake/path/SpotifyFullSetup.exe" -Nome "Spotify"
        $res | Should -BeTrue
        $Global:Test = $false
    }
}

Describe 'Stop-AppPopups' {
    It 'gestisce le chiamate senza errori in modalita test' {
        $Global:Test = $true
        { Stop-AppPopups -Nome "Spotify" } | Should -Not -Throw
        { Stop-AppPopups -Nome "Zoom" } | Should -Not -Throw
        { Stop-AppPopups -Nome "7-Zip" } | Should -Not -Throw
        $Global:Test = $false
    }
}

Describe 'Test-IsAppInstalled' {
    It 'ritorna false in modalita test' {
        $Global:Test = $true
        Test-IsAppInstalled -Nome "7-Zip" -WingetId "7zip.7zip" | Should -BeFalse
        $Global:Test = $false
    }
}

Describe 'Select-DestinazioneUSB' {
    It 'restituisce un percorso valido di default in modalita non interattiva' {
        $dest = Select-DestinazioneUSB -DefaultDir $PSScriptRoot -Test
        $dest | Should -Not -BeNullOrEmpty
        Test-Path $dest | Should -BeTrue
    }
}

Describe 'Get-StorageHealthInfo' {
    It 'restituisce un oggetto con campi validi e non nullo' {
        $info = Get-StorageHealthInfo
        $info | Should -Not -BeNullOrEmpty
        $info.Modello | Should -Not -BeNullOrEmpty
        $info.Salute | Should -Not -BeNullOrEmpty
        $info.StatoCompleto | Should -Not -BeNullOrEmpty
    }
}

Describe 'Get-BatteryHealthInfo' {
    It 'restituisce un oggetto con campi validi e stato batteria' {
        $batt = Get-BatteryHealthInfo
        $batt | Should -Not -BeNullOrEmpty
        $batt.Salute | Should -Not -BeNullOrEmpty
        $batt.PSObject.Properties['Presente'] | Should -Not -BeNullOrEmpty
    }
}

Describe 'Get-WindowsActivationStatus' {
    It 'restituisce un oggetto con stato licenza e messaggio' {
        $act = Get-WindowsActivationStatus
        $act | Should -Not -BeNullOrEmpty
        $act.StatoBreve | Should -Not -BeNullOrEmpty
        $act.Messaggio | Should -Not -BeNullOrEmpty
    }
}

Describe 'Get-SystemHardwareDetails' {
    It 'restituisce un oggetto hardware completo con garanzia legale di 2 anni' {
        $hw = Get-SystemHardwareDetails
        $hw | Should -Not -BeNullOrEmpty
        $hw.Produttore | Should -Not -BeNullOrEmpty
        $hw.Modello | Should -Not -BeNullOrEmpty
        $hw.Seriale | Should -Not -BeNullOrEmpty
        $hw.Cpu | Should -Not -BeNullOrEmpty
        $hw.RamGB | Should -BeGreaterThan 0
        $hw.Gpu | Should -Not -BeNullOrEmpty
        $hw.DataSetup | Should -Match '^\d{2}/\d{2}/\d{4}$'
        $hw.ScadenzaGaranzia | Should -Match '^\d{2}/\d{2}/\d{4}$'
        
        $annoSetup = [int]($hw.DataSetup.Split('/')[2])
        $annoGaranzia = [int]($hw.ScadenzaGaranzia.Split('/')[2])
        ($annoGaranzia - $annoSetup) | Should -Be 2
    }
}

Describe 'Install-VisualCRuntime' {
    It 'completa con successo in modalita simulata/test' {
        $Global:Report = [System.Collections.ArrayList]::new()
        $Global:Test = $true
        $res = Install-VisualCRuntime
        $res | Should -BeTrue
        $Global:Test = $false
    }
}

Describe 'Open-PannelloOperatore' {
    It 'genera correttamente il file Pannello-Operatore.html con tutti i provider e i portali' {
        $Global:Test = $true
        $testPannello = Join-Path ([System.IO.Path]::GetTempPath()) "Pannello-Operatore.html"
        Open-PannelloOperatore -NomeCliente "Mario Rossi" -Email "rossimario@outlook.it" -Password "Mario123!"
        Test-Path $testPannello | Should -BeTrue
        $content = Get-Content $testPannello -Raw
        $content | Should -Match "Pannello operatore"
        $content | Should -Match "PC Facile"
        $content | Should -Match "rossimario@outlook\.it"
        $content | Should -Match "Mario123!"
        # Provider selectors
        $content | Should -Match "@outlook\.it"
        $content | Should -Match "@gmail\.com"
        $content | Should -Match "@proton\.me"
        $content | Should -Match "@libero\.it"
        # 1-Click Portali
        $content | Should -Match "account\.microsoft\.com"
        $content | Should -Match "accounts\.google\.com/signup"
        $content | Should -Match "account\.proton\.me/signup"
        $content | Should -Match "registrazione\.libero\.it"
        $content | Should -Match "microsoft365\.com/setup"
        $content | Should -Match "mcafee\.com/activate"
        $content | Should -Match "norton\.com/setup"
        $content | Should -Match "unieuro-cyber-protection\.covercare\.it"
        # Tabs rimosse (Checklist e Vista Completa)
        $content | Should -Not -Match "tab-checklist"
        $content | Should -Not -Match "tab-all"
        $content | Should -Not -Match "view-tab-checklist"
        $content | Should -Not -Match "view-tab-all"
    }
}

Describe 'Open-PannelloOperatore (escape HTML)' {
    It 'escapa nome, email e password inseriti negli attributi value' {
        $testPrima = $Global:Test
        $Global:Test = $true
        $testPannello = Join-Path ([System.IO.Path]::GetTempPath()) "Pannello-Operatore.html"
        Open-PannelloOperatore -NomeCliente "Mario <b>O'Neil" -Email "a&b@x.it" -Password 'P"<x>&1'
        $content = Get-Content $testPannello -Raw
        $content | Should -Match 'value="Mario &lt;b&gt;O&#39;Neil"'
        $content | Should -Match 'value="a&amp;b@x.it"'
        $content | Should -Match 'value="P&quot;&lt;x&gt;&amp;1"'
        Remove-Item $testPannello -Force -ErrorAction SilentlyContinue
        $Global:Test = $testPrima
    }
}

Describe 'Update-PannelloStatus' {
    It 'aggiorna lo stato live (servito solo da GET /status) senza errori' {
        Update-PannelloStatus -TaskId "pulizia" -Stato "running" -Percentuale 15 -FaseCorrente "Pulizia Bloatware" -Dettaglio "Rimozione in corso..."
        $Global:PannelloStatus.Tasks["pulizia"].Stato | Should -Be "running"
        $Global:PannelloStatus.FaseCorrente | Should -Be "Pulizia Bloatware"
    }

    It 'imposta tutti i task pending su done quando viene passato -Completato' {
        $Global:PannelloStatus = $null
        Update-PannelloStatus -TaskId "pulizia" -Stato "pending"
        Update-PannelloStatus -Completato
        $Global:PannelloStatus.Completato | Should -BeTrue
        $Global:PannelloStatus.Percentuale | Should -Be 100
        foreach ($k in $Global:PannelloStatus.Tasks.Keys) {
            $Global:PannelloStatus.Tasks[$k].Stato | Should -Not -Be "pending"
        }
    }
}

Describe 'Dati cliente: un solo canale (server locale del pannello)' {
    BeforeEach {
        foreach ($v in 'PannelloSync', 'DatiCliente', 'DatiClienteRicevuti', 'nomeCliente', 'credMsAccount', 'credMsPassword', 'serviziSelezionati', 'SceltaOffice', 'ProfiloAppCliente', 'CreaAccountMicrosoft', 'credSecurePassword') {
            Remove-Variable -Name $v -Scope Global -ErrorAction SilentlyContinue
        }
    }
    It 'Get-CredenzialiSalvatePannello NON legge piu'' file pcfacile-cred*.json ne'' appunti' {
        $tempDir = [System.IO.Path]::GetTempPath()
        $jsonFile = Join-Path $tempDir "pcfacile-cred.json"
        '{"Conferma":true,"Email":"x@y.it","Cliente":"Rossi Mario","Nome":"Mario","Cognome":"Rossi","Servizi":{"Cyber":true}}' | Set-Content -Path $jsonFile -Encoding UTF8
        try {
            Get-CredenzialiSalvatePannello | Should -BeFalse
            $Global:DatiClienteRicevuti | Should -Not -BeTrue
        } finally { Remove-Item $jsonFile -Force -ErrorAction SilentlyContinue }
        $src = Get-Content $script:SetupPath -Raw
        $src | Should -Not -Match 'pcfacile-cred'
        $src | Should -Not -Match 'PCFACILE_CRED'
        $src | Should -Not -Match 'pcfacile-status\.js'
    }
    It 'Set-DatiCliente applica nome, credenziali, profilo e suite Office (OfficeTipo)' {
        $d = [pscustomobject]@{ Conferma = $true; Cliente = 'Rossi Mario'; Nome = 'Mario'; Cognome = 'Rossi'; Email = 'rossimario@gmail.com'; Password = 'Mario123!'; Provider = 'Google'; ProfiloApp = 'GAMING'
            Servizi = [pscustomobject]@{ Office = $true; OfficeTipo = 'perpetuo'; McAfee = $false; Norton = $true; Cyber = $false } }
        Set-DatiCliente $d | Should -BeTrue
        $Global:DatiClienteRicevuti | Should -BeTrue
        $Global:nomeCliente | Should -Be 'Rossi Mario'
        $Global:credMsAccount | Should -Be 'rossimario@gmail.com'
        $Global:credDominio | Should -Be 'gmail.com'
        $Global:credProvider | Should -Be 'Google'
        $Global:ProfiloAppCliente | Should -Be 'GAMING'
        $Global:SceltaOffice | Should -Be '2'
        $Global:serviziSelezionati.Norton | Should -BeTrue
    }
    It 'Set-DatiCliente: senza OfficeTipo la spunta Office vale Microsoft 365, altrimenti nessuna suite' {
        Set-DatiCliente ([pscustomobject]@{ Conferma = $true; Cliente = 'A B'; Servizi = [pscustomobject]@{ Office = $true } }) | Should -BeTrue
        $Global:SceltaOffice | Should -Be '1'
        Set-DatiCliente ([pscustomobject]@{ Conferma = $true; Cliente = 'A B'; Servizi = [pscustomobject]@{ Office = $false } }) | Should -BeTrue
        $Global:SceltaOffice | Should -Be '5'
        Set-DatiCliente ([pscustomobject]@{ Conferma = $true; Cliente = 'A B'; Servizi = [pscustomobject]@{ OfficeTipo = 'libreoffice' } }) | Should -BeTrue
        $Global:SceltaOffice | Should -Be '4'
    }
    It 'Set-DatiCliente con CreaAccount=false azzera le credenziali (niente account inventato)' {
        $d = [pscustomobject]@{ Conferma = $true; CreaAccount = $false; Cliente = 'Petriliggieri Giorgio'; Nome = 'Giorgio'; Cognome = 'Petriliggieri'; Email = 'petriliggierigiorgio@outlook.it'; Password = 'Giorgio123!'; Provider = 'Microsoft'
            Servizi = [pscustomobject]@{ Office = $false; OfficeTipo = 'no'; McAfee = $false; Norton = $false; Cyber = $false } }
        Set-DatiCliente $d | Should -BeTrue
        $Global:CreaAccountMicrosoft | Should -BeFalse
        $Global:credMsAccount | Should -Be ''
        $Global:credMsPassword | Should -Be ''
        $Global:SceltaOffice | Should -Be '5'
    }
    It 'Set-DatiCliente senza CreaAccount: card Office venduta = account da creare (compatibilita'' pannelli vecchi)' {
        $d = [pscustomobject]@{ Conferma = $true; Cliente = 'Rossi Mario'; Nome = 'Mario'; Cognome = 'Rossi'; Email = 'rossimario@outlook.it'; Password = 'Mario123!'; Provider = 'Microsoft'
            Servizi = [pscustomobject]@{ Office = $true; OfficeTipo = 'm365' } }
        Set-DatiCliente $d | Should -BeTrue
        $Global:CreaAccountMicrosoft | Should -BeTrue
        $Global:credMsAccount | Should -Be 'rossimario@outlook.it'
        $Global:credMsPassword | Should -Be 'Mario123!'
    }
    It 'Set-DatiCliente con CreaAccount=false ma mail Secure reale: l''email resta per i riscatti, la password si azzera' {
        $d = [pscustomobject]@{ Conferma = $true; CreaAccount = $false; Cliente = 'Rossi Mario'; Nome = 'Mario'; Cognome = 'Rossi'; Email = 'rossimario@outlook.it'; Password = 'Mario123!'; PasswordSecure = 'N/qrWZ35'; Provider = 'Microsoft'
            Servizi = [pscustomobject]@{ Office = $false; OfficeTipo = 'no' } }
        Set-DatiCliente $d | Should -BeTrue
        $Global:CreaAccountMicrosoft | Should -BeFalse
        $Global:credMsAccount | Should -Be 'rossimario@outlook.it'
        $Global:credMsPassword | Should -Be ''
    }
    It 'Wait-DatiCliente in modalita test usa i dati di prova e non si ferma' {
        $Global:Test = $true
        try {
            Wait-DatiCliente | Should -BeTrue
            $Global:DatiClienteRicevuti | Should -BeTrue
            $Global:nomeCliente | Should -Be 'Rossi Mario'
        } finally { Remove-Variable -Name Test -Scope Global -ErrorAction SilentlyContinue }
    }
    It 'Wait-DatiCliente non aspetta nulla se i dati sono gia'' arrivati' {
        $Global:DatiClienteRicevuti = $true
        Wait-DatiCliente | Should -BeTrue
    }
}

Describe 'Enable-SilentElevation & Restore-SilentElevation' {
    It 'esegue senza errori e gestisce le variabili di ambiente' {
        { Enable-SilentElevation } | Should -Not -Throw
        $env:SEE_MASK_NOZONECHECKS | Should -Be "1"
        { Restore-SilentElevation } | Should -Not -Throw
    }
}

Describe 'New-WlanProfileXml' {
    It 'genera un profilo XML valido per WPA2-PSK' {
        $xml = New-WlanProfileXml -Ssid "TestWifi" -Password "TestPass123"
        $xml | Should -Match "<name>TestWifi</name>"
        $xml | Should -Match "<keyMaterial>TestPass123</keyMaterial>"
        $xml | Should -Match "<authentication>WPA2PSK</authentication>"
     }

    It 'escapa i caratteri speciali XML in SSID e password' {
        $xml = New-WlanProfileXml -Ssid "Bar & Caffe" -Password 'a<b>"c''&d'
        $xml | Should -Match "<name>Bar &amp; Caffe</name>"
        $xml | Should -Match "<keyMaterial>a&lt;b&gt;&quot;c&apos;&amp;d</keyMaterial>"
        { [xml]$xml } | Should -Not -Throw
    }
}

Describe 'Connect-AutoWiFi & Save-StoreWiFiProfile' {
    It 'Connect-AutoWiFi completa senza eccezioni in modalita test' {
        $Global:Test = $true
        $res = Connect-AutoWiFi -TargetDir "/fake/dir"
        $res | Should -BeTrue
        $Global:Test = $false
    }
    It 'Save-StoreWiFiProfile completa senza eccezioni in modalita test' {
        $Global:Test = $true
        $res = Save-StoreWiFiProfile -TargetDir "/fake/dir"
        $res | Should -BeTrue
        $Global:Test = $false
    }
}

Describe 'Set-SplitScreenLayout' {
    It 'esegue senza errori in modalita test' {
        $Global:Test = $true
        { Set-SplitScreenLayout -HtmlPath "/fake/test.html" } | Should -Not -Throw
        $Global:Test = $false
    }
}

Describe 'Set-EdgeFirstRunPolicies' {
    It 'esegue senza errori e non genera eccezioni' {
        { Set-EdgeFirstRunPolicies } | Should -Not -Throw
    }
}

Describe 'Avvio unico: sequenza di bootstrap' {
    It 'esegue Connect-AutoWiFi seguito da Open-PannelloOperatore e Set-SplitScreenLayout senza errori' {
        $Global:Test = $true
        {
            Enable-SilentElevation
            Set-PreventSleep $true
            Set-EdgeFirstRunPolicies
            Connect-AutoWiFi -TargetDir $PSScriptRoot
            Open-PannelloOperatore -NomeCliente "Mario Rossi"
        } | Should -Not -Throw
        # In test il server locale non parte: il pannello non risulta disponibile
        # (nel run reale si ripiegherebbe sulla console).
        $Global:PannelloDisponibile | Should -BeFalse
        $Global:Test = $false
    }
}

Describe 'Invoke-PcFacileDiagnostics' {
    It 'esegue senza errori e restituisce i dati diagnostici hardware, batteria e disco' {
        $diag = Invoke-PcFacileDiagnostics
        $diag | Should -Not -BeNullOrEmpty
        $diag.Hardware | Should -Not -BeNullOrEmpty
        $diag.Disco | Should -Not -BeNullOrEmpty
        $diag.Batteria | Should -Not -BeNullOrEmpty
        $diag.Windows | Should -Not -BeNullOrEmpty
    }
}

Describe 'Install-WindowsUpdateDrivers' {
    It 'completa con successo in modalita test senza bloccare l''esecuzione' {
        $Global:Report = [System.Collections.ArrayList]::new()
        $res = Install-WindowsUpdateDrivers -Test
        $res | Should -Not -BeNullOrEmpty
        $res.Esito | Should -BeExactly 'OK'
        @($Global:Report | Where-Object { $_.Voce -eq "Driver (Windows Update)" -and $_.Esito -eq "OK" }).Count | Should -Be 1
    }
}

Describe 'Convert-PngToIco' {
    It 'converte byte PNG validi in file ICO conforme con header standard' {
        $pngBytes = [byte[]]@(
            137, 80, 78, 71, 13, 10, 26, 10,
            0, 0, 0, 13,
            73, 72, 68, 82,
            0, 0, 0, 48,
            0, 0, 0, 48,
            8, 6, 0, 0, 0
        )
        $tmp = [System.IO.Path]::GetTempFileName() + ".ico"
        try {
            $ok = Convert-PngToIco -pngBytes $pngBytes -outFile $tmp
            $ok | Should -BeTrue
            (Test-Path $tmp) | Should -BeTrue
            $icoBytes = [System.IO.File]::ReadAllBytes($tmp)
            $icoBytes[0] | Should -Be 0
            $icoBytes[1] | Should -Be 0
            $icoBytes[2] | Should -Be 1
            $icoBytes[3] | Should -Be 0
            $icoBytes[4] | Should -Be 1
            $icoBytes[5] | Should -Be 0
            $icoBytes[6] | Should -Be 48
            $icoBytes[7] | Should -Be 48
        } finally {
            if (Test-Path $tmp) { Remove-Item $tmp -Force -ErrorAction SilentlyContinue }
        }
    }

    It 'restituisce false su dati non validi o vuoti' {
        $tmp = [System.IO.Path]::GetTempFileName() + ".ico"
        try {
            Convert-PngToIco -pngBytes @(1, 2, 3) -outFile $tmp | Should -BeFalse
        } finally {
            if (Test-Path $tmp) { Remove-Item $tmp -Force -ErrorAction SilentlyContinue }
        }
    }
}

Describe 'Get-AppxPackageIcon' {
    It 'gestisce nomi sicuri e non va in errore se il pacchetto non e presente' {
        $res = Get-AppxPackageIcon -NomeApp "PacchettoInesistente12345"
        $res | Should -BeNullOrEmpty
    }
}

Describe 'Rimozione Bloatware, Booking, Dropbox e Unpin Taskbar' {
    It 'include Booking e Dropbox in tutte le liste di pulizia di setup-pc.ps1' {
        $content = Get-Content $script:SetupPath -Raw
        $content | Should -Match '\*Booking\*'
        $content | Should -Match '\*Dropbox\*'
        $content | Should -Match 'DropboxInc\.Dropbox'
        $content | Should -Match '\*AcerCareCenter\*'
        $content | Should -Match '\*Planet9\*'
    }

    It 'include la pulizia dei pin della barra applicazioni e dei file lnk e url' {
        $content = Get-Content $script:SetupPath -Raw
        $content | Should -Match 'User Pinned\\TaskBar'
        $content | Should -Match 'Unpin from taskbar|Rimuovi dalla barra'
        $content | Should -Match 'SilentInstalledAppsEnabled'
    }
}

Describe 'Salvataggio Report Desktop' {
    It 'setup-pc.ps1 salva sul Desktop solo la Scheda-Consegna-Cliente.pdf (TXT nel log, HTML in ProgramData)' {
        $content = Get-Content $script:SetupPath -Raw
        $content | Should -Match 'Scheda-Consegna-Cliente'
        $content | Should -Match '\.pdf'
        $content | Should -Match '--print-to-pdf='
        $content | Should -Match 'Save-SchedaConsegna -HtmlDoc'
        $content | Should -Match 'PCFacile\\consegna'
        $content | Should -Match 'riepilogo-tecnico\.txt'
        # Il riepilogo TXT non si scrive piu' sul Desktop (solo rimosso se lasciato da versioni vecchie)
        $content | Should -Not -Match 'Set-Content -Path \$txtDesktop'
        $content | Should -Not -Match 'Join-Path \(Get-DesktopDir\) \(?"Scheda-Consegna-Cliente\.html'
        $content | Should -Match 'Start-LocalCredServer'
        $content | Should -Match 'Stop-LocalCredServer'
    }

    It 'Punto di Ripristino non contiene stringhe fuorvianti 5% SSD nel titolo ed e conteggiato come risolto' {
        $content = Get-Content $script:SetupPath -Raw
        $content | Should -Not -Match 'Punto di Ripristino di Sicurezza \(5% SSD\)'
        $content | Should -Match 'stato === ''done'' \|\| stato === ''skipped'''
        $content | Should -Match 'Ottimizzato SSD'
    }
}

# Scheda di consegna: sul Desktop resta SOLO il PDF (o l'HTML se il PDF fallisce).
Describe 'Save-SchedaConsegna' {
    BeforeEach {
        $script:Base    = Join-Path ([System.IO.Path]::GetTempPath()) ("pcf-scheda-" + [guid]::NewGuid().ToString('N'))
        $script:Desk    = Join-Path $script:Base 'Desktop'
        $script:Lavoro  = Join-Path $script:Base 'ProgramData/PCFacile/consegna'
        New-Item -ItemType Directory -Path $script:Desk -Force | Out-Null
        $script:Html    = '<!DOCTYPE html><html><body>Scheda</body></html>'
        $script:PdfBuono = { param($h, $p) Test-Path -LiteralPath $h | Should -BeTrue; [System.IO.File]::WriteAllText($p, '%PDF-1.4 finto') }
    }
    AfterEach {
        Remove-Item -LiteralPath $script:Base -Recurse -Force -ErrorAction SilentlyContinue
    }
    It 'PDF riuscito: sul Desktop resta solo il PDF, HTML di lavoro cancellato' {
        $r = Save-SchedaConsegna -HtmlDoc $script:Html -DesktopDir $script:Desk -CartellaLavoro $script:Lavoro -Convertitore $script:PdfBuono
        $r.Esito | Should -Be 'PDF'
        $r.Percorso | Should -Be (Join-Path $script:Desk 'Scheda-Consegna-Cliente.pdf')
        @(Get-ChildItem -LiteralPath $script:Desk -Force).Name | Should -Be @('Scheda-Consegna-Cliente.pdf')
        (Get-Item -LiteralPath $r.Percorso).Length | Should -BeGreaterThan 0
        Test-Path -LiteralPath (Join-Path $script:Lavoro 'Scheda-Consegna-Cliente.html') | Should -BeFalse
        Test-Path -LiteralPath (Join-Path $script:Lavoro 'Scheda-Consegna-Cliente.pdf') | Should -BeFalse
    }
    It 'PDF riuscito: toglie dal Desktop TXT, HTML e file chiave BitLocker delle versioni precedenti (altri file intatti)' {
        Set-Content -LiteralPath (Join-Path $script:Desk 'Riepilogo-Configurazione-PC.txt') -Value 'vecchio'
        Set-Content -LiteralPath (Join-Path $script:Desk 'Scheda-Consegna-Cliente.html') -Value 'vecchio'
        Set-Content -LiteralPath (Join-Path $script:Desk 'NON CANCELLARE - Chiave di Ripristino BitLocker.txt') -Value 'chiave'
        Set-Content -LiteralPath (Join-Path $script:Desk 'Foto cliente.txt') -Value 'mio'
        $r = Save-SchedaConsegna -HtmlDoc $script:Html -DesktopDir $script:Desk -CartellaLavoro $script:Lavoro -Convertitore $script:PdfBuono
        $r.Esito | Should -Be 'PDF'
        @(Get-ChildItem -LiteralPath $script:Desk -Force | Sort-Object Name).Name |
            Should -Be @('Foto cliente.txt', 'Scheda-Consegna-Cliente.pdf')
    }
    It 'ripiego HTML: toglie comunque il vecchio file chiave BitLocker (la chiave e'' nella scheda HTML)' {
        Set-Content -LiteralPath (Join-Path $script:Desk 'NON CANCELLARE - Chiave di Ripristino BitLocker.txt') -Value 'chiave'
        $r = Save-SchedaConsegna -HtmlDoc $script:Html -DesktopDir $script:Desk -CartellaLavoro $script:Lavoro -Convertitore { param($h, $p) }
        $r.Esito | Should -Be 'HTML'
        @(Get-ChildItem -LiteralPath $script:Desk -Force).Name | Should -Be @('Scheda-Consegna-Cliente.html')
    }
    It '-ConservaVecchiaChiaveBitLocker: chiave non letta in questa sessione -> il vecchio file resta' {
        Set-Content -LiteralPath (Join-Path $script:Desk 'NON CANCELLARE - Chiave di Ripristino BitLocker.txt') -Value 'chiave'
        $r = Save-SchedaConsegna -HtmlDoc $script:Html -DesktopDir $script:Desk -CartellaLavoro $script:Lavoro -Convertitore $script:PdfBuono -ConservaVecchiaChiaveBitLocker
        $r.Esito | Should -Be 'PDF'
        @(Get-ChildItem -LiteralPath $script:Desk -Force | Sort-Object Name).Name |
            Should -Be @('NON CANCELLARE - Chiave di Ripristino BitLocker.txt', 'Scheda-Consegna-Cliente.pdf')
    }
    It 'PDF vuoto (0 byte): ripiego HTML sul Desktop, niente PDF e niente TXT' {
        Set-Content -LiteralPath (Join-Path $script:Desk 'Riepilogo-Configurazione-PC.txt') -Value 'vecchio'
        $vuoto = { param($h, $p) [System.IO.File]::WriteAllBytes($p, [byte[]]@()) }
        $r = Save-SchedaConsegna -HtmlDoc $script:Html -DesktopDir $script:Desk -CartellaLavoro $script:Lavoro -Convertitore $vuoto
        $r.Esito | Should -Be 'HTML'
        @(Get-ChildItem -LiteralPath $script:Desk -Force).Name | Should -Be @('Scheda-Consegna-Cliente.html')
        (Get-Content -LiteralPath $r.Percorso -Raw) | Should -Match 'Scheda'
        Test-Path -LiteralPath (Join-Path $script:Lavoro 'Scheda-Consegna-Cliente.pdf') | Should -BeFalse
        Test-Path -LiteralPath (Join-Path $script:Lavoro 'Scheda-Consegna-Cliente.html') | Should -BeFalse
    }
    It 'conversione che fallisce (eccezione o nessun file): ripiego HTML sul Desktop' {
        $rotto = { param($h, $p) throw 'Edge non trovato' }
        $r = Save-SchedaConsegna -HtmlDoc $script:Html -DesktopDir $script:Desk -CartellaLavoro $script:Lavoro -Convertitore $rotto
        $r.Esito | Should -Be 'HTML'
        @(Get-ChildItem -LiteralPath $script:Desk -Force).Name | Should -Be @('Scheda-Consegna-Cliente.html')

        Remove-Item -LiteralPath (Join-Path $script:Desk 'Scheda-Consegna-Cliente.html') -Force
        $nulla = { param($h, $p) }
        $r2 = Save-SchedaConsegna -HtmlDoc $script:Html -DesktopDir $script:Desk -CartellaLavoro $script:Lavoro -Convertitore $nulla
        $r2.Esito | Should -Be 'HTML'
        @(Get-ChildItem -LiteralPath $script:Desk -Force).Name | Should -Be @('Scheda-Consegna-Cliente.html')
    }
    It 'crea la cartella di lavoro se manca' {
        Test-Path -LiteralPath $script:Lavoro | Should -BeFalse
        $r = Save-SchedaConsegna -HtmlDoc $script:Html -DesktopDir $script:Desk -CartellaLavoro $script:Lavoro -Convertitore $script:PdfBuono
        $r.Esito | Should -Be 'PDF'
        Test-Path -LiteralPath $script:Lavoro | Should -BeTrue
    }
}

Describe 'Riepilogo tecnico nel log senza credenziali' {
    It 'il riepilogo testuale non contiene piu'' il blocco credenziali ne'' la recovery key in chiaro' {
        $content = Get-Content $script:SetupPath -Raw
        $content | Should -Not -Match '\$f \+= \$credBlocco'
        $content | Should -Not -Match '\$f \+= "  Recovery key  : \$\(\$bitlocker\.RecoveryKey\)"'
    }
    It 'nessun file "NON CANCELLARE" scritto sul Desktop; la chiave e'' nel riquadro "Conserva questa chiave" della scheda' {
        $content = Get-Content $script:SetupPath -Raw
        $content | Should -Not -Match '\$nonCancFile'
        $content | Should -Not -Match 'Set-Content[^\r\n]*NON CANCELLARE'
        $content | Should -Match 'CONSERVA QUESTA CHIAVE'
        $content | Should -Match 'class=''bl-chiave''>\$blKey<'
        # La chiave non finisce nel log JSON/CSV (solo esito della voce)
        $content | Should -Not -MatchExactly 'recoveryKey\s*='
    }
}

# Controlli di integrita' dei file distribuiti (girano in CI con gli altri test,
# quindi non serve modificare i workflow).
Describe 'Integrita file distribuiti' {
    BeforeAll {
        $script:Radice = Split-Path $PSScriptRoot -Parent
    }
    It 'setup-mac.sh.sha256 combacia con setup-mac.sh (verificato da PC Facile.command)' {
        $shaFile = Join-Path $script:Radice 'setup-mac.sh.sha256'
        Test-Path $shaFile | Should -BeTrue
        $atteso = ((Get-Content $shaFile -Raw).Trim() -split '\s+')[0].ToLower()
        $reale = (Get-FileHash (Join-Path $script:Radice 'setup-mac.sh') -Algorithm SHA256).Hash.ToLower()
        $reale | Should -Be $atteso
    }
    It 'PC Facile Windows.bat ha fine riga CRLF (come servito da GitHub raw)' {
        $bytes = [System.IO.File]::ReadAllBytes((Join-Path $script:Radice 'PC Facile Windows.bat'))
        $lfTotali = @($bytes | Where-Object { $_ -eq 10 }).Count
        $crlf = 0
        for ($i = 1; $i -lt $bytes.Length; $i++) { if ($bytes[$i] -eq 10 -and $bytes[$i - 1] -eq 13) { $crlf++ } }
        $lfTotali | Should -BeGreaterThan 0
        $crlf | Should -Be $lfTotali
    }
}

Describe 'manifest.txt (file della chiavetta)' {
    BeforeAll {
        $script:Radice = Split-Path $PSScriptRoot -Parent
        $script:Voci = Read-ManifestPcFacile -Testo (Get-Content (Join-Path $script:Radice 'manifest.txt') -Raw)
    }
    It 'elenca tutti i file necessari alla chiavetta' {
        $nomi = $script:Voci | ForEach-Object { $_.Percorso }
        foreach ($f in @('setup-pc.ps1', 'setup-pc.ps1.sha256', 'PC Facile Windows.bat', 'PC Facile Mac.command', 'PC Facile Chromebook.html', 'Scarica Ultima Versione.url', 'setup-mac.sh', 'setup-mac.sh.sha256')) {
            $nomi | Should -Contain $f
        }
    }
    It 'ha hash identici ai file del repository (rigenera con tools/aggiorna-manifest.ps1)' {
        foreach ($v in $script:Voci) {
            $p = Join-Path $script:Radice $v.Percorso
            if ($v.Percorso -match '^(?i)wifi/' -and -not (Test-Path -LiteralPath $p)) { continue }
            Test-Path -LiteralPath $p | Should -BeTrue -Because $v.Percorso
            (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash.ToLower() | Should -Be $v.Hash -Because $v.Percorso
        }
    }
    It 'contiene i file Wi-Fi del negozio e ogni riga non commentata e'' valida' {
        $righe = @((Get-Content (Join-Path $script:Radice 'manifest.txt')) | Where-Object { $_ -and -not $_.StartsWith('#') })
        $righe.Count | Should -Be $script:Voci.Count
        $wifi = @($script:Voci | Where-Object { $_.Percorso -match '^(?i)wifi/' } | ForEach-Object { $_.Percorso })
        $wifi | Should -Contain 'wifi/wifi.txt'
        $wifi | Should -Contain 'wifi/UNIEURO_EXPO.xml'
        $wifi.Count | Should -Be 2
    }
}

Describe 'Test-PercorsoManifestSicuro' {
    It 'accetta percorsi relativi normali' {
        Test-PercorsoManifestSicuro 'PC Facile.bat' | Should -BeTrue
        Test-PercorsoManifestSicuro 'docs/index.html' | Should -BeTrue
    }
    It 'rifiuta assoluti, risalite e gli altri file della cartella wifi' {
        foreach ($p in @('../fuori.txt', 'a/../../b', '/etc/passwd', 'C:\Windows\x.dll', 'WiFi\\rete.xml', 'wifi/altro.xml', 'wifi/sub/wifi.txt', 'wifi/../wifi.txt', '../wifi/wifi.txt', '/wifi/wifi.txt', '', 'a//b')) {
            Test-PercorsoManifestSicuro $p | Should -BeFalse -Because $p
        }
    }
    It 'accetta solo i file Wi-Fi del negozio (anche con \ o maiuscole diverse)' {
        foreach ($p in @('wifi/wifi.txt', 'wifi/UNIEURO_EXPO.xml', 'WiFi\wifi.txt', 'wifi/unieuro_expo.xml')) {
            Test-PercorsoManifestSicuro $p | Should -BeTrue -Because $p
        }
    }
}

Describe 'Invoke-AggiornamentoUSB' {
    BeforeEach {
        $script:Base1 = 'https://base1.test'
        $script:Base2 = 'https://base2.test'
        $root = Join-Path ([System.IO.Path]::GetTempPath()) ('pcf-usb-' + [guid]::NewGuid().ToString('N'))
        $script:Remoto1 = Join-Path $root 'remoto1'
        $script:Remoto2 = Join-Path $root 'remoto2'
        $script:Usb = Join-Path $root 'usb'
        $script:Root = $root
        foreach ($d in @($script:Remoto1, $script:Remoto2, $script:Usb, (Join-Path $script:Usb 'wifi'))) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
        function script:Hash([string]$p) { (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash.ToLower() }
        # "Server" finto: mappa ogni base su una cartella locale; se il file non c'e' -> errore.
        $mappa = @{ $script:Base1 = $script:Remoto1; $script:Base2 = $script:Remoto2 }
        $script:Scarica = {
            param($Url, $File)
            $senzaQuery = ($Url -split '\?')[0]
            foreach ($b in $mappa.Keys) {
                if ($senzaQuery.StartsWith($b + '/')) {
                    $rel = [uri]::UnescapeDataString($senzaQuery.Substring($b.Length + 1))
                    $src = Join-Path $mappa[$b] $rel
                    if (-not (Test-Path -LiteralPath $src)) { throw "404 $rel" }
                    Copy-Item -LiteralPath $src -Destination $File -Force
                    return
                }
            }
            throw "host sconosciuto"
        }.GetNewClosure()
    }
    AfterEach {
        Remove-Item -LiteralPath $script:Root -Recurse -Force -ErrorAction SilentlyContinue
    }

    It 'aggiorna i file cambiati (anche quelli Wi-Fi previsti), salta quelli uguali e non tocca altri file di wifi/ ne'' percorsi esterni' {
        Set-Content -LiteralPath (Join-Path $script:Remoto1 'setup-pc.ps1') -Value 'nuovo'
        Set-Content -LiteralPath (Join-Path $script:Remoto1 'LEGGIMI.md') -Value 'uguale'
        Set-Content -LiteralPath (Join-Path $script:Usb 'setup-pc.ps1') -Value 'vecchio'
        Set-Content -LiteralPath (Join-Path $script:Usb 'LEGGIMI.md') -Value 'uguale'
        Set-Content -LiteralPath (Join-Path $script:Usb 'wifi\wifi.txt') -Value 'SSID=vecchio'
        Set-Content -LiteralPath (Join-Path $script:Usb 'wifi\altro.xml') -Value 'mio profilo'
        # Sul "server": wifi/wifi.txt (previsto), wifi/altro.xml (non previsto) e ../fuori.txt.
        New-Item -ItemType Directory -Path (Join-Path $script:Remoto1 'wifi') -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $script:Remoto1 'wifi\wifi.txt') -Value 'SSID=negozio'
        Set-Content -LiteralPath (Join-Path $script:Remoto1 'wifi\altro.xml') -Value 'profilo remoto'
        Set-Content -LiteralPath (Join-Path $script:Remoto1 'fuori.txt') -Value 'fuori'
        $hNuovo = Hash (Join-Path $script:Remoto1 'setup-pc.ps1')
        $hUguale = Hash (Join-Path $script:Remoto1 'LEGGIMI.md')
        $hWifi = Hash (Join-Path $script:Remoto1 'wifi\wifi.txt')
        $hAltro = Hash (Join-Path $script:Remoto1 'wifi\altro.xml')
        $hFuori = Hash (Join-Path $script:Remoto1 'fuori.txt')
        @("# commento", "$hNuovo  setup-pc.ps1", "$hUguale  LEGGIMI.md", "$hWifi  wifi/wifi.txt", "$hAltro  wifi/altro.xml", "$hFuori  ../fuori.txt") |
            Set-Content -LiteralPath (Join-Path $script:Remoto1 'manifest.txt')

        $r = Invoke-AggiornamentoUSB -Destinazione $script:Usb -Basi @($script:Base1, $script:Base2) -Scarica $script:Scarica
        $r.Ok | Should -BeTrue
        $r.Aggiornati | Should -Be 2
        $r.GiaAggiornati | Should -Be 1
        (Get-Content -LiteralPath (Join-Path $script:Usb 'setup-pc.ps1') -Raw).Trim() | Should -Be 'nuovo'
        (Get-Content -LiteralPath (Join-Path $script:Usb 'wifi\wifi.txt') -Raw).Trim() | Should -Be 'SSID=negozio'
        (Get-Content -LiteralPath (Join-Path $script:Usb 'wifi\altro.xml') -Raw).Trim() | Should -Be 'mio profilo'
        Test-Path -LiteralPath (Join-Path $script:Root 'fuori.txt') | Should -BeFalse
        @(Get-ChildItem -LiteralPath $script:Usb -Recurse -Filter '*.pcfacile-tmp').Count | Should -Be 0
    }

    It 'crea la cartella wifi sulla chiavetta se manca' {
        Remove-Item -LiteralPath (Join-Path $script:Usb 'wifi') -Recurse -Force
        New-Item -ItemType Directory -Path (Join-Path $script:Remoto1 'wifi') -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $script:Remoto1 'wifi\UNIEURO_EXPO.xml') -Value '<WLANProfile/>'
        "$(Hash (Join-Path $script:Remoto1 'wifi\UNIEURO_EXPO.xml'))  wifi/UNIEURO_EXPO.xml" |
            Set-Content -LiteralPath (Join-Path $script:Remoto1 'manifest.txt')
        $r = Invoke-AggiornamentoUSB -Destinazione $script:Usb -Basi @($script:Base1) -Scarica $script:Scarica
        $r.Ok | Should -BeTrue
        $r.Aggiornati | Should -Be 1
        Test-Path -LiteralPath (Join-Path $script:Usb 'wifi\UNIEURO_EXPO.xml') | Should -BeTrue
    }

    It 'con hash non corrispondente lascia la copia esistente' {
        Set-Content -LiteralPath (Join-Path $script:Remoto1 'setup-pc.ps1') -Value 'corrotto'
        Set-Content -LiteralPath (Join-Path $script:Usb 'setup-pc.ps1') -Value 'vecchio'
        ('0' * 64) + '  setup-pc.ps1' | Set-Content -LiteralPath (Join-Path $script:Remoto1 'manifest.txt')
        $r = Invoke-AggiornamentoUSB -Destinazione $script:Usb -Basi @($script:Base1) -Scarica $script:Scarica
        $r.Ok | Should -BeFalse
        $r.Falliti | Should -Be 1
        (Get-Content -LiteralPath (Join-Path $script:Usb 'setup-pc.ps1') -Raw).Trim() | Should -Be 'vecchio'
        @(Get-ChildItem -LiteralPath $script:Usb -Filter '*.pcfacile-tmp').Count | Should -Be 0
    }

    It 'usa la seconda sorgente se la prima non ha il file' {
        Set-Content -LiteralPath (Join-Path $script:Remoto2 'PC Facile Mac.command') -Value 'mac'
        $h = Hash (Join-Path $script:Remoto2 'PC Facile Mac.command')
        "$h  PC Facile Mac.command" | Set-Content -LiteralPath (Join-Path $script:Remoto1 'manifest.txt')
        $r = Invoke-AggiornamentoUSB -Destinazione $script:Usb -Basi @($script:Base1, $script:Base2) -Scarica $script:Scarica
        $r.Aggiornati | Should -Be 1
        (Get-Content -LiteralPath (Join-Path $script:Usb 'PC Facile Mac.command') -Raw).Trim() | Should -Be 'mac'
    }

    It 'non sovrascrive il launcher in esecuzione: prepara PC Facile Windows.bat.nuovo' {
        Set-Content -LiteralPath (Join-Path $script:Remoto1 'PC Facile Windows.bat') -Value 'bat nuovo'
        Set-Content -LiteralPath (Join-Path $script:Usb 'PC Facile Windows.bat') -Value 'bat vecchio'
        $h = Hash (Join-Path $script:Remoto1 'PC Facile Windows.bat')
        "$h  PC Facile Windows.bat" | Set-Content -LiteralPath (Join-Path $script:Remoto1 'manifest.txt')
        $r = Invoke-AggiornamentoUSB -Destinazione $script:Usb -Basi @($script:Base1) -Scarica $script:Scarica -LauncherInEsecuzione (Join-Path $script:Usb 'PC Facile Windows.bat')
        $r.InAttesa | Should -Be 1
        (Get-Content -LiteralPath (Join-Path $script:Usb 'PC Facile Windows.bat') -Raw).Trim() | Should -Be 'bat vecchio'
        (Get-Content -LiteralPath (Join-Path $script:Usb 'PC Facile Windows.bat.nuovo') -Raw).Trim() | Should -Be 'bat nuovo'
    }

    It 'senza manifest raggiungibile non modifica nulla' {
        Set-Content -LiteralPath (Join-Path $script:Usb 'setup-pc.ps1') -Value 'vecchio'
        $r = Invoke-AggiornamentoUSB -Destinazione $script:Usb -Basi @($script:Base1, $script:Base2) -Scarica $script:Scarica
        $r.Ok | Should -BeFalse
        (Get-Content -LiteralPath (Join-Path $script:Usb 'setup-pc.ps1') -Raw).Trim() | Should -Be 'vecchio'
    }

    It 'Invoke-SelfUpdateIfOutdated ritorna false in modalita test senza errori' {
        $Global:Test = $true
        try {
            Invoke-SelfUpdateIfOutdated | Should -BeFalse
        } finally { Remove-Variable -Name Test -Scope Global -ErrorAction SilentlyContinue }
    }

    It 'Invoke-OrdinaChiavetta rimuove file superflui/vecchi e lascia intatti kit, wifi e repo Git' {
        $kit = Join-Path $script:Root 'kit-pulito'
        New-Item -ItemType Directory -Path (Join-Path $kit '.github'), (Join-Path $kit 'tests'), (Join-Path $kit 'wifi'), (Join-Path $kit 'installers') -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $kit 'PC Facile Windows.bat') -Value 'bat'
        Set-Content -LiteralPath (Join-Path $kit 'setup-pc.ps1') -Value 'ps1'
        Set-Content -LiteralPath (Join-Path $kit 'wifi\wifi.txt') -Value 'SSID=store'
        Set-Content -LiteralPath (Join-Path $kit 'README.md') -Value 'readme'
        Set-Content -LiteralPath (Join-Path $kit '1 - AVVIA PER WINDOWS.bat') -Value 'vecchio'
        (Invoke-OrdinaChiavetta -Destinazione $kit) | Should -BeGreaterOrEqual 4
        Test-Path -LiteralPath (Join-Path $kit '.github') | Should -BeFalse
        Test-Path -LiteralPath (Join-Path $kit 'tests') | Should -BeFalse
        Test-Path -LiteralPath (Join-Path $kit 'README.md') | Should -BeFalse
        Test-Path -LiteralPath (Join-Path $kit '1 - AVVIA PER WINDOWS.bat') | Should -BeFalse
        Test-Path -LiteralPath (Join-Path $kit 'PC Facile Windows.bat') | Should -BeTrue
        Test-Path -LiteralPath (Join-Path $kit 'setup-pc.ps1') | Should -BeTrue
        Test-Path -LiteralPath (Join-Path $kit 'wifi\wifi.txt') | Should -BeTrue
        Test-Path -LiteralPath (Join-Path $kit 'installers') | Should -BeTrue
        # Con .git presente non tocca nulla (sicurezza repo sviluppatore)
        New-Item -ItemType Directory -Path (Join-Path $kit '.git') -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $kit 'README.md') -Value 'keep'
        (Invoke-OrdinaChiavetta -Destinazione $kit) | Should -Be 0
        Test-Path -LiteralPath (Join-Path $kit 'README.md') | Should -BeTrue
    }
}

Describe 'Test-CartellaKitUSB' {
    It 'rifiuta la cartella temporanea (avvio da Win+R) e accetta una cartella con setup-pc.ps1' {
        $tmpKit = Join-Path ([System.IO.Path]::GetTempPath()) ('pcf-kit-' + [guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $tmpKit -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $tmpKit 'setup-pc.ps1') -Value 'x'
        Test-CartellaKitUSB $tmpKit | Should -BeFalse
        Remove-Item -LiteralPath $tmpKit -Recurse -Force
        $kit = Join-Path (Split-Path $PSScriptRoot -Parent) 'tests'
        Test-CartellaKitUSB (Split-Path $PSScriptRoot -Parent) | Should -BeTrue
        Test-CartellaKitUSB $kit | Should -BeFalse
    }
}

Describe 'Pannello operatore: copie allineate e sorgente ASCII' {
    It 'il pannello incorporato in setup-pc.ps1 coincide con pannello/pannello-operatore.html' {
        $tool = Join-Path (Split-Path $PSScriptRoot -Parent) 'tools/sincronizza-pannello.ps1'
        & $tool -SoloVerifica | Should -BeTrue
    }

    It 'setup-pc.ps1 contiene solo caratteri ASCII (Windows PowerShell 5.1 lo legge senza BOM)' {
        $byte = [System.IO.File]::ReadAllBytes($script:SetupPath)
        @($byte | Where-Object { $_ -gt 127 }).Count | Should -Be 0
    }

    It 'il pannello non invia piu'' dati a ogni tasto e avvia solo con Conferma' {
        $html = Get-Content -Raw -LiteralPath (Join-Path (Split-Path $PSScriptRoot -Parent) 'pannello/pannello-operatore.html')
        $html | Should -Not -Match 'autoSyncCred'
        $html | Should -Match 'Conferma: true'
        $html | Should -Match 'AbortController'
        $html | Should -Not -Match 'value="Mario"'
    }

    It 'un solo pannello e un solo canale: niente avvii alternativi, appunti o file di stato' {
        $radice = Split-Path $PSScriptRoot -Parent
        Test-Path (Join-Path $radice 'docs/index.html') | Should -BeFalse
        $html = Get-Content -Raw -LiteralPath (Join-Path $radice 'pannello/pannello-operatore.html')
        $html | Should -Not -Match 'Win\+R'
        $html | Should -Not -Match 'PCFACILE_CRED'
        $html | Should -Not -Match 'pcfacile-status'
        $html | Should -Not -Match 'scaricaLauncher'
        $html | Should -Match "SERVER = 'http://127\.0\.0\.1:8899'"
        $html | Should -Match 'id="selOffice"'
        $html | Should -Match 'id="selProfilo"'
    }

    It 'la spunta Crea account esiste (spenta di default) e blocca l''auto-compilazione delle credenziali' {
        $html = Get-Content -Raw -LiteralPath (Join-Path (Split-Path $PSScriptRoot -Parent) 'pannello/pannello-operatore.html')
        $html | Should -Match 'id="chkCreaAccount"'
        $html | Should -Not -Match 'id="chkCreaAccount"[^>]*checked'
        $html | Should -Match 'if \(!creaAccountAttivo\(\)\) return;'
        $html | Should -Match 'CreaAccount: creaAccount'
        $html | Should -Match 'onchange="cambiaOffice\(\)"'
    }
}

Describe 'Avvio unico: niente menu ne'' modalita'' alternative' {
    BeforeAll {
        $script:AstP = [System.Management.Automation.Language.Parser]::ParseFile($script:SetupPath, [ref]$null, [ref]$null)
        $script:NomiParam = @($script:AstP.ParamBlock.Parameters | ForEach-Object { $_.Name.VariablePath.UserPath })
        $script:Src = Get-Content $script:SetupPath -Raw
    }
    It 'accetta solo i parametri tecnici (CI, manutenzione, launcher)' {
        foreach ($p in @('Espresso', 'Manuale', 'Menu', 'AgenteIA', 'Migrazione', 'Veloce', 'skipRestore')) { $script:NomiParam | Should -Not -Contain $p }
        foreach ($p in @('Test', 'Diagnostica', 'PreparaUSB', 'TargetDir', 'AggiornaUSB', 'LauncherPath', 'ParametriIgnorati')) { $script:NomiParam | Should -Contain $p }
    }
    It 'non contiene piu'' il menu iniziale ne'' le modalita'' Espresso/Automatica/Agente IA' {
        $script:Src | Should -Not -Match 'Seleziona Modalita'
        $script:Src | Should -Not -Match 'ModoEspresso'
        $script:Src | Should -Not -Match 'ModoAutomatico'
        $script:Src | Should -Not -Match 'Invoke-BrowserAutoSignup'
        $script:Src | Should -Not -Match 'Invoke-MigrazioneDati'
    }
    It 'il server locale accetta solo il pannello aperto dallo script (niente GitHub Pages)' {
        $script:Src | Should -Not -Match 'github\.io'
    }
    It 'Office e i passi manuali aspettano i dati del cliente (Wait-DatiCliente) in fase 2, le fasi 1 e 3 no' {
        $script:Src | Should -Match "Wait-DatiCliente -Motivo `"Office dipende"
        $script:Src | Should -Match 'if \(\$voce\.Gruppo -eq 2\) \{'
    }
}

Describe 'Test-DatiClienteConfermati' {
    It 'accetta dati con Conferma e servizi (nome, cognome e telefono opzionali)' {
        $ok = [pscustomobject]@{ Conferma = $true; Nome = 'Mario'; Cognome = 'Rossi'; Servizi = [pscustomobject]@{ Cyber = $true } }
        Test-DatiClienteConfermati $ok | Should -BeTrue
        $senzaCognome = [pscustomobject]@{ Conferma = $true; Nome = 'Mario'; Cognome = ''; Servizi = [pscustomobject]@{ Cyber = $false } }
        Test-DatiClienteConfermati $senzaCognome | Should -BeTrue
        $senzaNome = [pscustomobject]@{ Conferma = $true; Nome = ''; Cognome = ''; Servizi = [pscustomobject]@{ Cyber = $false } }
        Test-DatiClienteConfermati $senzaNome | Should -BeTrue
        Test-DatiClienteConfermati ([pscustomobject]@{ Nome = 'Mario'; Cognome = 'Rossi'; Servizi = @{ Cyber = $true } }) | Should -BeFalse
        Test-DatiClienteConfermati ([pscustomobject]@{ Conferma = $true; Nome = 'Mario'; Cognome = 'Rossi' }) | Should -BeFalse
        Test-DatiClienteConfermati ([pscustomobject]@{ Conferma = 'true'; Nome = 'Mario'; Cognome = 'Rossi'; Servizi = @{ Cyber = $true } }) | Should -BeFalse
        Test-DatiClienteConfermati $null | Should -BeFalse
    }
}

Describe 'Server locale del pannello (runspace in background)' {
    BeforeAll {
        $script:Porta = Get-Random -Minimum 20000 -Maximum 40000
        $script:Url = "http://127.0.0.1:$($script:Porta)"
        $Global:PannelloStatus = $null
        $Global:PannelloSync = $null
        $Global:CredHttpListener = $null
        Start-ServerPannello -Porta $script:Porta | Should -BeTrue
        $script:Http = [System.Net.Http.HttpClient]::new()
        $script:Http.Timeout = [TimeSpan]::FromSeconds(5)
        function global:Invoke-RichiestaPannello([string]$Metodo, [string]$Percorso, [string]$Origin, [string]$Corpo, [hashtable]$Extra) {
            $req = [System.Net.Http.HttpRequestMessage]::new([System.Net.Http.HttpMethod]::new($Metodo), "$($script:Url)$Percorso")
            if ($Origin) { [void]$req.Headers.TryAddWithoutValidation('Origin', $Origin) }
            if ($Extra) { foreach ($k in $Extra.Keys) { [void]$req.Headers.TryAddWithoutValidation($k, $Extra[$k]) } }
            if ($null -ne $Corpo) { $req.Content = [System.Net.Http.StringContent]::new($Corpo, [System.Text.Encoding]::UTF8, 'application/json') }
            $r = $script:Http.SendAsync($req).GetAwaiter().GetResult()
            [pscustomobject]@{
                Codice = [int]$r.StatusCode
                Corpo  = $r.Content.ReadAsStringAsync().GetAwaiter().GetResult()
                Acao   = $(try { $r.Headers.GetValues('Access-Control-Allow-Origin') -join ',' } catch { '' })
                Pna    = $(try { $r.Headers.GetValues('Access-Control-Allow-Private-Network') -join ',' } catch { '' })
            }
        }
    }
    AfterAll {
        Stop-LocalCredServer
        if ($script:Http) { $script:Http.Dispose() }
        Remove-Item function:global:Invoke-RichiestaPannello -ErrorAction SilentlyContinue
        $Global:PannelloSync = $null
    }

    It 'GET /status restituisce avanzamento reale, hardware, versione e inizio' {
        Update-PannelloStatus -TaskId 'pulizia' -Stato 'running' -Percentuale 15 -FaseCorrente 'Pulizia' -Hardware ([ordered]@{ Modello = 'Lenovo X'; Cpu = 'i5'; Ram = '8 GB RAM'; Seriale = 'SN123' })
        $r = Invoke-RichiestaPannello 'GET' '/status' 'null'
        $r.Codice | Should -Be 200
        $r.Acao | Should -Be 'null'
        $j = $r.Corpo | ConvertFrom-Json
        $j.Percentuale | Should -Be 15
        $j.Tasks.pulizia.Stato | Should -Be 'running'
        $j.Hardware.Seriale | Should -Be 'SN123'
        $j.Inizio | Should -BeGreaterThan 0
        $j.PSObject.Properties.Name | Should -Contain 'Versione'
    }

    It 'segnala InAttesaDati con -AttesaDati' {
        Update-PannelloStatus -AttesaDati 'si'
        ((Invoke-RichiestaPannello 'GET' '/status' 'null').Corpo | ConvertFrom-Json).InAttesaDati | Should -BeTrue
        Update-PannelloStatus -AttesaDati 'no'
        ((Invoke-RichiestaPannello 'GET' '/status' 'null').Corpo | ConvertFrom-Json).InAttesaDati | Should -BeFalse
    }

    It 'risponde al preflight con Access-Control-Allow-Private-Network' {
        $r = Invoke-RichiestaPannello 'OPTIONS' '/cred' 'null' $null @{ 'Access-Control-Request-Method' = 'POST'; 'Access-Control-Request-Private-Network' = 'true' }
        $r.Codice | Should -Be 204
        $r.Pna | Should -Be 'true'
    }

    It 'rifiuta le richieste da siti non autorizzati' {
        $r = Invoke-RichiestaPannello 'POST' '/cred' 'https://sito-qualsiasi.example' '{"Conferma":true,"Nome":"A","Cognome":"B","Servizi":{}}'
        $r.Codice | Should -Be 403
        (Invoke-RichiestaPannello 'GET' '/status' 'https://sito-qualsiasi.example').Codice | Should -Be 403
        # Anche il vecchio pannello su GitHub Pages non e' piu' autorizzato.
        (Invoke-RichiestaPannello 'POST' '/cred' 'https://samuelenigro97-prog.github.io' '{"Conferma":true,"Nome":"A","Cognome":"B","Servizi":{}}').Codice | Should -Be 403
    }

    It 'rifiuta dati senza Conferma o senza servizi, e accetta dati anche con cognome/nome vuoti' {
        (Invoke-RichiestaPannello 'POST' '/cred' 'null' '{"Nome":"Mario","Cognome":"Rossi","Servizi":{"Cyber":true}}').Codice | Should -Be 400
        (Invoke-RichiestaPannello 'POST' '/cred' 'null' '{"Conferma":true,"Nome":"Mario","Cognome":"Rossi"}').Codice | Should -Be 400
        $r = Invoke-RichiestaPannello 'POST' '/cred' 'null' '{"Conferma":true,"Nome":"","Cognome":"","Servizi":{"Cyber":false}}'
        $r.Codice | Should -Be 200
        ($r.Corpo | ConvertFrom-Json).ok | Should -BeTrue
        $Global:PannelloSync.CodaCred.Count | Should -Be 1
        $tmp = $null; while ($Global:PannelloSync.CodaCred.TryDequeue([ref]$tmp)) {}
    }

    It 'accetta i dati confermati e Get-CredenzialiSalvatePannello li applica (anche servizi)' {
        $corpo = @{ Conferma = $true; Email = 'rossimario@outlook.it'; Password = 'Pw-123!'; Provider = 'Microsoft'; Cliente = 'Rossi Mario'; Nome = 'Mario'; Cognome = 'Rossi'; Telefono = '3331234567'; Servizi = @{ Cyber = $true; Office = $true; Proton = $false; McAfee = $false; Norton = $false } } | ConvertTo-Json -Compress
        $r = Invoke-RichiestaPannello 'POST' '/cred' 'null' $corpo
        $r.Codice | Should -Be 200
        ($r.Corpo | ConvertFrom-Json).ok | Should -BeTrue
        Get-CredenzialiSalvatePannello | Should -BeTrue
        $Global:credMsAccount | Should -Be 'rossimario@outlook.it'
        $Global:nomeCliente | Should -Be 'Rossi Mario'
        $Global:serviziSelezionati.Office | Should -BeTrue
        $Global:PannelloSync.CodaCred.Count | Should -Be 0
    }

    It 'clt clt sanitizza il nome cliente in Utente e azzera le credenziali' {
        $corpoClt = @{ Conferma = $true; Email = ''; Password = ''; Provider = 'Microsoft'; Cliente = 'clt clt'; Nome = 'clt'; Cognome = 'clt'; Telefono = ''; Servizi = @{ Cyber = $false; Office = $false; Proton = $false; McAfee = $false; Norton = $false } } | ConvertTo-Json -Compress
        $r = Invoke-RichiestaPannello 'POST' '/cred' 'null' $corpoClt
        $r.Codice | Should -Be 200
        Get-CredenzialiSalvatePannello | Should -BeTrue
        $Global:IsCltMode | Should -BeTrue
        $Global:nomeCliente | Should -Be 'Utente'
        $Global:nomeProprioCliente | Should -Be 'Utente'
        $Global:credMsAccount | Should -Be ''
        $Global:credMsPassword | Should -Be ''
    }

    It 'POST /step accoda i passaggi singoli validi e rifiuta quelli sconosciuti' {
        (Invoke-RichiestaPannello 'POST' '/step' 'null' '{"Step":"inesistente"}').Codice | Should -Be 400
        $rStep = Invoke-RichiestaPannello 'POST' '/step' 'null' '{"Step":"icone","Param":""}'
        $rStep.Codice | Should -Be 200
        ($rStep.Corpo | ConvertFrom-Json).ok | Should -BeTrue
        $Global:PannelloSync.CodaStep.Count | Should -BeGreaterOrEqual 1
        $tmpStep = $null; while ($Global:PannelloSync.CodaStep.TryDequeue([ref]$tmpStep)) {}
    }

    It 'dopo Stop-LocalCredServer la porta non risponde piu''' {
        Stop-LocalCredServer
        # Su Linux la connessione viene rifiutata; su Windows HTTP.sys puo'
        # rispondere lui (400/503): in entrambi i casi lo stato non arriva piu'.
        $risposta = $null
        try { $risposta = Invoke-RichiestaPannello 'GET' '/status' 'null' } catch { $risposta = $null }
        if ($risposta) { $risposta.Codice | Should -Not -Be 200 }
        $Global:CredHttpListener | Should -BeNullOrEmpty
    }
}

# Rilevamento McAfee nel launcher (solo Windows: esegue davvero cmd.exe).
# Estraggo le subroutine :mcafee_rileva / :mcafee_voce da PC Facile.bat in un
# .bat temporaneo e le lancio, senza avviare nessun disinstallatore.
Describe 'PC Facile Windows.bat - rilevamento McAfee' -Skip:($env:OS -ne 'Windows_NT') {
    BeforeAll {
        $bat = [System.IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot -Parent) 'PC Facile Windows.bat'))
        $i = $bat.IndexOf("`n:mcafee_rileva") + 1   # la definizione, non 'call :mcafee_rileva'
        $j = $bat.IndexOf("`n:mcafee_uno", $i)
        $corpo = $bat.Substring($i, $j - $i)
        $testa = "@echo off`r`nsetlocal EnableDelayedExpansion`r`ncall :mcafee_rileva`r`necho N=!MC_N!`r`necho NOME=!MC_NOME_1!`r`necho UNS=!MC_UNS_1!`r`nexit /b 0`r`n"
        $script:BatProva = Join-Path ([System.IO.Path]::GetTempPath()) ('pcf-mcafee-' + [guid]::NewGuid().ToString('N') + '.bat')
        [System.IO.File]::WriteAllText($script:BatProva, $testa + $corpo, [System.Text.Encoding]::ASCII)
        $script:ChiaveFinta = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\PcFacileProvaMcAfee'
        function script:Rileva { @(& cmd.exe /d /c "`"$script:BatProva`"" 2>&1) }
    }
    AfterAll {
        Remove-Item -LiteralPath $script:BatProva -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $script:ChiaveFinta -Recurse -Force -ErrorAction SilentlyContinue
    }
    It 'trova una voce McAfee nelle chiavi Uninstall con nome e disinstallatore' {
        New-Item -Path $script:ChiaveFinta -Force | Out-Null
        Set-ItemProperty -Path $script:ChiaveFinta -Name DisplayName -Value 'McAfee Prova (x64)'
        Set-ItemProperty -Path $script:ChiaveFinta -Name UninstallString -Value '"C:\Program Files\McAfee\finto.exe" /id:uninstall'
        $out = Rileva
        $n = [int](($out | Where-Object { $_ -like 'N=*' }) -replace '^N=', '')
        $n | Should -BeGreaterOrEqual 1
        $out | Should -Contain 'NOME=McAfee Prova (x64)'
        $out | Should -Contain 'UNS="C:\Program Files\McAfee\finto.exe" /id:uninstall'
        Remove-Item -LiteralPath $script:ChiaveFinta -Recurse -Force
    }
    It 'ignora le voci senza McAfee nel nome' {
        New-Item -Path $script:ChiaveFinta -Force | Out-Null
        Set-ItemProperty -Path $script:ChiaveFinta -Name DisplayName -Value 'Altro programma'
        Set-ItemProperty -Path $script:ChiaveFinta -Name Publisher -Value 'McAfee, LLC'
        Set-ItemProperty -Path $script:ChiaveFinta -Name UninstallString -Value 'finto.exe'
        $out = Rileva
        $out | Should -Not -Contain 'NOME=Altro programma'
        Remove-Item -LiteralPath $script:ChiaveFinta -Recurse -Force
    }
}

# Ordine dei passi: fase 1 preliminari automatici (lingua, pulizia,
# ripristino), fase 2 dati cliente, Office e attivazioni (avprova, everyday,
# office, nome, account, officeattiva, antivirus, cyber), fase 3 automatica
# (app, driver, aggiorna) cosi' poi prosegue diretto fino alla fine.
# Stesso ordine nel pannello (script e pannello/pannello-operatore.html).
Describe 'Ordine dei passi e pannello' {
    BeforeAll {
        $script:Radice = Split-Path $PSScriptRoot -Parent
        $astS = [System.Management.Automation.Language.Parser]::ParseFile($script:SetupPath, [ref]$null, [ref]$null)
        $ass = $astS.Find({ param($n) $n -is [System.Management.Automation.Language.AssignmentStatementAst] -and $n.Left.Extent.Text -eq '$Global:Passi' }, $true)
        $script:Passi = @(& ([scriptblock]::Create($ass.Right.Extent.Text)))
        $script:Ids = @($script:Passi | ForEach-Object { $_.Id })
        $html = [System.IO.File]::ReadAllText((Join-Path $script:Radice 'pannello/pannello-operatore.html'))
        $m = [regex]::Match($html, "var TASK_KEYS = \[([^\]]+)\]")
        $script:TaskKeys = @($m.Groups[1].Value -split ',' | ForEach-Object { $_.Trim().Trim("'") })
        $script:LiIds = @([regex]::Matches($html, '<li id="task-([a-z]+)"') | ForEach-Object { $_.Groups[1].Value })
        $script:StepBadgeIds = @([regex]::Matches($html, 'id="step-badge-([a-z]+)"') | ForEach-Object { $_.Groups[1].Value })
        $src = [System.IO.File]::ReadAllText($script:SetupPath)
        $blocco = $src.Substring($src.IndexOf('Tasks         = [ordered]@{'))
        $blocco = $blocco.Substring(0, $blocco.IndexOf('"diagnostica"') + 40)
        $script:TaskScript = @([regex]::Matches($blocco, '"([a-z]+)"\s*=\s*\[ordered\]') | ForEach-Object { $_.Groups[1].Value })
    }
    It 'la lingua apre i preliminari e gli aggiornamenti vengono dopo i driver' {
        $fase1 = @($script:Passi | Where-Object { $_.Gruppo -eq 1 } | ForEach-Object { $_.Id })
        $fase1[0] | Should -Be 'lingua'
        [array]::IndexOf($script:Ids, 'driver') | Should -BeLessThan ([array]::IndexOf($script:Ids, 'aggiorna'))
    }
    It 'fase 1 = preliminari (lingua -> ripristino), fase 2 = dati cliente e attivazioni (avprova -> cyber), fase 3 = automatica (app -> aggiorna)' {
        $gruppi = @($script:Passi | ForEach-Object { [int]$_.Gruppo })
        for ($i = 1; $i -lt $gruppi.Count; $i++) { $gruppi[$i] | Should -BeGreaterOrEqual $gruppi[$i - 1] }
        $fase1 = @($script:Passi | Where-Object { $_.Gruppo -eq 1 } | ForEach-Object { $_.Id })
        ($fase1 -join ',') | Should -Be 'lingua,pulizia,ripristino'
        $fase2 = @($script:Passi | Where-Object { $_.Gruppo -eq 2 } | ForEach-Object { $_.Id })
        ($fase2 -join ',') | Should -Be 'avprova,everyday,office,nome,account,officeattiva,antivirus,cyber'
        $fase3 = @($script:Passi | Where-Object { $_.Gruppo -eq 3 } | ForEach-Object { $_.Id })
        ($fase3 -join ',') | Should -Be 'app,driver,aggiorna'
    }
    It 'la lingua apre i preliminari, avprova apre la fase operatore subito prima di Unieuro Everyday Digital' {
        $fase1 = @($script:Passi | Where-Object { $_.Gruppo -eq 1 } | ForEach-Object { $_.Id })
        $fase1[0] | Should -Be 'lingua'
        $fase2 = @($script:Passi | Where-Object { $_.Gruppo -eq 2 } | ForEach-Object { $_.Id })
        $fase2[0] | Should -Be 'avprova'
        $fase2[1] | Should -Be 'everyday'
        [array]::IndexOf($script:Ids, 'lingua') | Should -BeLessThan ([array]::IndexOf($script:Ids, 'avprova'))
        [array]::IndexOf($script:Ids, 'cyber') | Should -BeLessThan ([array]::IndexOf($script:Ids, 'app'))
    }
    It 'ogni passo ha un id unico e un task presente nel pannello (script e HTML)' {
        @($script:Ids | Sort-Object -Unique).Count | Should -Be $script:Ids.Count
        foreach ($p in $script:Passi) {
            $script:TaskScript | Should -Contain $p.Task
            $script:TaskKeys | Should -Contain $p.Task
        }
    }
    It 'pannello: stesso elenco e stesso ordine di task in script, TASK_KEYS, righe HTML e scheda 4. Passaggi' {
        ($script:TaskKeys -join ',') | Should -Be ($script:TaskScript -join ',')
        ($script:LiIds -join ',') | Should -Be ($script:TaskKeys -join ',')
        ($script:StepBadgeIds -join ',') | Should -Be ($script:TaskKeys -join ',')
    }
    It 'l''ordine dei task del pannello segue l''ordine dei passi' {
        $ordine = @()
        foreach ($p in $script:Passi) { if ($ordine -notcontains $p.Task) { $ordine += $p.Task } }
        $posizioni = @($ordine | ForEach-Object { [array]::IndexOf($script:TaskKeys, $_) })
        for ($i = 1; $i -lt $posizioni.Count; $i++) { $posizioni[$i] | Should -BeGreaterThan $posizioni[$i - 1] }
    }
}

Describe 'Controlli "gia'' fatto"' {
    AfterEach { Remove-Variable -Name serviziSelezionati -Scope Global -ErrorAction SilentlyContinue }
    It 'Test-AvDaTenere tiene solo l''antivirus della card scelta nel pannello (incluso Unieuro Secure / F-Secure)' {
        $Global:serviziSelezionati = [pscustomobject]@{ McAfee = $true; Norton = $false; Everyday = $true }
        Test-AvDaTenere 'McAfee LiveSafe' | Should -BeTrue
        Test-AvDaTenere 'Unieuro Secure' | Should -BeTrue
        Test-AvDaTenere 'F-Secure Total' | Should -BeTrue
        Test-AvDaTenere 'Norton 360' | Should -BeFalse
        Test-AvDaTenere 'Avast Free Antivirus' | Should -BeFalse
    }
    It 'Test-AvDaTenere senza servizi scelti non tiene nulla (sono antivirus di prova)' {
        Test-AvDaTenere 'McAfee LiveSafe' | Should -BeFalse
    }
    It 'Test-PassoGiaFatto in modalita test non salta mai (si esercitano tutti i passi)' {
        $Global:Test = $true
        try {
            foreach ($id in @('ripristino', 'avprova', 'lingua', 'officeattiva', 'antivirus', 'nome')) { Test-PassoGiaFatto -Id $id | Should -BeNullOrEmpty }
        } finally { Remove-Variable -Name Test -Scope Global -ErrorAction SilentlyContinue }
    }
    It 'Test-LinguaItaliana, Test-OfficeInstallato e Get-AntivirusTerzi non lanciano errori' {
        { Test-LinguaItaliana } | Should -Not -Throw
        { Test-OfficeInstallato } | Should -Not -Throw
        { @(Get-AntivirusTerzi) } | Should -Not -Throw
    }
}

Describe 'Lavori in background durante i passi manuali' {
    BeforeAll {
        function global:Invoke-PuliziaSistema { Add-Report "Pulizia di prova in background" "OK" }
    }
    AfterAll {
        Remove-Item -Path 'function:global:Invoke-PuliziaSistema' -ErrorAction SilentlyContinue
        Remove-Variable -Name LavoriBg -Scope Global -ErrorAction SilentlyContinue
    }
    It 'esegue la pulizia in un runspace e riporta le voci nel riepilogo principale' {
        $script:Report = [System.Collections.ArrayList]::new()
        $Global:Report = $script:Report
        Start-LavoriInBackground
        $Global:LavoriBg | Should -Not -BeNullOrEmpty
        Complete-LavoriInBackground -TimeoutMin 1 | Should -BeTrue
        $Global:LavoriBg | Should -BeNullOrEmpty
        @($Global:Report | Where-Object { "$($_.Voce)$_" -match 'Pulizia di prova in background' }).Count | Should -BeGreaterThan 0
    }
}

Describe 'Integrita'' chiamate funzioni, parametri winget e fallback catalogo app' {
    BeforeAll {
        $script:RadiceTest = Split-Path $PSScriptRoot -Parent
        $script:SrcPs1 = [System.IO.File]::ReadAllText($script:SetupPath)
        $script:SrcBat = [System.IO.File]::ReadAllText((Join-Path $script:RadiceTest 'PC Facile Windows.bat'))
        $script:AstPs1 = [System.Management.Automation.Language.Parser]::ParseFile($script:SetupPath, [ref]$null, [ref]$null)
    }
    It 'nessuna chiamata a funzioni interne usa parametri inesistenti (AST check)' {
        $funcs = @{}
        foreach ($f in $script:AstPs1.FindAll({ $args[0] -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true)) {
            $pnames = @()
            if ($f.Body.ParamBlock -and $f.Body.ParamBlock.Parameters) {
                foreach ($p in $f.Body.ParamBlock.Parameters) {
                    $pnames += $p.Name.VariablePath.UserPath
                    foreach ($attr in $p.Attributes) {
                        if ($attr -is [System.Management.Automation.Language.AttributeAst] -and $attr.TypeName.Name -eq 'Alias') {
                            foreach ($pa in $attr.PositionalArguments) { $pnames += $pa.SafeGetValue() }
                        }
                    }
                }
            } elseif ($f.Parameters) {
                foreach ($p in $f.Parameters) { $pnames += $p.Name.VariablePath.UserPath }
            }
            $funcs[$f.Name] = $pnames
        }
        $common = @('Verbose','Debug','ErrorAction','WarningAction','InformationAction','ErrorVariable','WarningVariable','InformationVariable','OutVariable','OutBuffer','PipelineVariable','WhatIf','Confirm')
        $erroriParam = @()
        foreach ($cmd in $script:AstPs1.FindAll({ $args[0] -is [System.Management.Automation.Language.CommandAst] }, $true)) {
            $name = $cmd.GetCommandName()
            if ($name -and $funcs.ContainsKey($name)) {
                $valid = $funcs[$name] + $common
                foreach ($el in $cmd.CommandElements) {
                    if ($el -is [System.Management.Automation.Language.CommandParameterAst] -and ($valid -notcontains $el.ParameterName)) {
                        $erroriParam += "Riga $($el.Extent.StartLineNumber): $name -$($el.ParameterName)"
                    }
                }
            }
        }
        $erroriParam | Should -BeNullOrEmpty
    }
    It 'non passa mai --disable-interactivity (incompatibile con winget di fabbrica Windows 11)' {
        $script:SrcPs1 | Should -Not -Match '--disable-interactivity'
        $script:SrcBat | Should -Not -Match '--disable-interactivity'
    }
    It 'ogni app del catalogo (piu'' Chrome e Opera GX) ha un fallback diretto in Install-AppDirectFallback' {
        $fnFallback = $script:AstPs1.FindAll({ $args[0] -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $args[0].Name -eq 'Install-AppDirectFallback' }, $true) | Select-Object -First 1
        $catAst = $script:AstPs1.FindAll({ $args[0] -is [System.Management.Automation.Language.AssignmentStatementAst] -and $args[0].Left.Extent.Text -eq '$CatalogoApp' }, $true) | Select-Object -First 1
        $catIds = @([regex]::Matches($catAst.Right.Extent.Text, 'Id\s*=\s*"([^"]+)"') | ForEach-Object { $_.Groups[1].Value })
        $catIds.Count | Should -BeGreaterOrEqual 10
        $testoFn = $fnFallback.Extent.Text
        $idsRichiesti = @('Google.Chrome', 'Opera.OperaGX') + $catIds
        foreach ($id in $idsRichiesti) {
            $testoFn | Should -Match ([regex]::Escape("'$id'"))
        }
    }
    It 'Wait-DatiCliente in fallback/timeout mantiene Everyday = $true di default per installare Unieuro Secure' {
        $fnWait = $script:AstPs1.FindAll({ $args[0] -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $args[0].Name -eq 'Wait-DatiCliente' }, $true) | Select-Object -First 1
        ([regex]::Matches($fnWait.Extent.Text, 'Everyday\s*=\s*\$true')).Count | Should -BeGreaterOrEqual 2
    }
    It 'installa automaticamente l''estensione Browsing Protection (F-Secure) su Edge e Chrome' {
        $script:SrcPs1 | Should -Match 'cpikpibllpjmpnchjajlibnmmomnnhnm'
        $script:SrcPs1 | Should -Match 'jmjjnhpacphpjmnnlnccpfmhkcloaade'
        $script:SrcBat | Should -Match 'cpikpibllpjmpnchjajlibnmmomnnhnm'
        $script:SrcBat | Should -Match 'jmjjnhpacphpjmnnlnccpfmhkcloaade'
    }
    It 'attiva Ottieni gli ultimi aggiornamenti non appena sono disponibili (IsContinuousInnovationOptedIn) e forza UsoClient StartDownload/StartInstall' {
        $fnWu = $script:AstPs1.FindAll({ $args[0] -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $args[0].Name -eq 'Enable-WindowsUpdateAutoSettings' }, $true) | Select-Object -First 1
        $fnWu | Should -Not -BeNullOrEmpty
        $fnWu.Extent.Text | Should -Match 'IsContinuousInnovationOptedIn'
        $fnWu.Extent.Text | Should -Match 'AllowOptionalContent'
        $fnWu.Extent.Text | Should -Match 'IncludeRecommendedUpdates'
        $script:SrcPs1 | Should -Match 'StartInteractiveScan'
        $script:SrcPs1 | Should -Match 'StartDownload'
        $script:SrcPs1 | Should -Match 'StartInstall'
    }
    It 'ordina le icone Desktop con Unieuro Secure e Unieuro Cyber Protection come prime due app, seguite da Office, Browser/Chat, Multimedia e Scheda Consegna' {
        (Get-DesktopIconPriority 'Unieuro Secure') | Should -BeLessThan (Get-DesktopIconPriority 'Unieuro Cyber Protection')
        (Get-DesktopIconPriority 'Unieuro Cyber Protection') | Should -BeLessThan (Get-DesktopIconPriority 'Word')
        (Get-DesktopIconPriority 'Word') | Should -BeLessThan (Get-DesktopIconPriority 'Excel')
        (Get-DesktopIconPriority 'Excel') | Should -BeLessThan (Get-DesktopIconPriority 'PowerPoint')
        (Get-DesktopIconPriority 'PowerPoint') | Should -BeLessThan (Get-DesktopIconPriority 'Adobe Acrobat Reader')
        (Get-DesktopIconPriority 'Adobe Acrobat Reader') | Should -BeLessThan (Get-DesktopIconPriority 'Google Chrome')
        (Get-DesktopIconPriority 'Google Chrome') | Should -BeLessThan (Get-DesktopIconPriority 'Zoom Workplace')
        (Get-DesktopIconPriority 'Zoom Workplace') | Should -BeLessThan (Get-DesktopIconPriority 'WhatsApp')
        (Get-DesktopIconPriority 'WhatsApp') | Should -BeLessThan (Get-DesktopIconPriority 'Spotify')
        (Get-DesktopIconPriority 'Spotify') | Should -BeLessThan (Get-DesktopIconPriority 'VLC media player')
        (Get-DesktopIconPriority 'VLC media player') | Should -BeLessThan (Get-DesktopIconPriority '7-Zip File Manager')
        (Get-DesktopIconPriority '7-Zip File Manager') | Should -BeLessThan (Get-DesktopIconPriority 'Scheda-Consegna-Cliente')
    }
    It 'include PC Facile Chromebook.html completo di parser mail Unieuro Secure, Browsing Protection, ordine cromatico e scheda PDF' {
        $cbPath = Join-Path (Split-Path $PSScriptRoot -Parent) 'PC Facile Chromebook.html'
        Test-Path -LiteralPath $cbPath | Should -BeTrue
        $cbHtml = Get-Content -LiteralPath $cbPath -Raw
        $cbHtml | Should -Match 'analizzaInputMailSecure'
        $cbHtml | Should -Match 'jmjjnhpacphpjmnnlnccpfmhkcloaade'
        $cbHtml | Should -Match 'com\.fsecure\.ms\.unieuro'
        $cbHtml | Should -Match 'isCltNome'
        $cbHtml | Should -Match 'CATALOGO_CHROMEBOOK'
        $cbHtml | Should -Match 'APP_INSTALLATE_CB'
        $cbHtml | Should -Match 'inSerialeCb'
        $cbHtml | Should -Match 'window\.print\(\)'
    }
    It 'Invoke-PuliziaSistema interroga Get-AppxProvisionedPackage una sola volta, non ha Start-Process -Wait senza timeout e non cancella Adobe Acrobat' {
        $fnPul = $script:AstPs1.FindAll({ $args[0] -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $args[0].Name -eq 'Invoke-PuliziaSistema' }, $true) | Select-Object -First 1
        $fnPul | Should -Not -BeNullOrEmpty
        $txtPul = $fnPul.Extent.Text
        ([regex]::Matches($txtPul, 'Get-AppxProvisionedPackage')).Count | Should -Be 1
        $txtPul | Should -Not -Match 'Start-Process\b[^\r\n]*-Wait\b'
        $txtPul | Should -Not -Match "'\*Adobe\*'"
        $txtPul | Should -Match 'WaitForExit\(35000\)'
    }
    It 'PC Facile.bat salva SCRIPT_DIR/SCRIPT_PATH prima di shift /1 e usa Invoke-WebRequest -UseBasicParsing' {
        $script:SrcBat | Should -Match 'set "SCRIPT_DIR=%~dp0"'
        $script:SrcBat | Should -Match 'set "SCRIPT_PATH=%~f0"'
        $script:SrcBat | Should -Match 'shift /1'
        $script:SrcBat | Should -Not -Match '(?m)^\s*shift\s*$'
        $script:SrcBat | Should -Match 'Invoke-WebRequest -Uri'
        $script:SrcBat | Should -Match '-UseBasicParsing'
        $script:SrcBat | Should -Match 'LoadKeyboardLayout'
        $script:SrcPs1 | Should -Match 'LoadKeyboardLayout'
    }
    It 'Installa-Pacchetto usa Install-AppDirectFallback anche quando Confirm-Winget restituisce false su immagini OEM' {
        $fnInst = $script:AstPs1.FindAll({ $args[0] -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $args[0].Name -eq 'Installa-Pacchetto' }, $true) | Select-Object -First 1
        $fnInst | Should -Not -BeNullOrEmpty
        $fnInst.Extent.Text | Should -Match 'if \(-not \(Confirm-Winget\)\)[\s\S]*?Install-AppDirectFallback'
    }
    It 'il pannello espone il pulsante Salta accanto a ogni operazione e il server gestisce POST /skip' {
        $html = Get-Content -LiteralPath (Join-Path (Split-Path $PSScriptRoot -Parent) 'pannello/pannello-operatore.html') -Raw
        $html | Should -Match 'function saltaOperazione'
        $html | Should -Match 'btn-skip-task'
        $script:SrcPs1 | Should -Match "/skip"
        $script:SrcPs1 | Should -Match "SkipCurrent"
    }
    It 'include la scheda 5. Comandi / IA nel pannello, endpoint POST /cmd e il telecomando remoto' {
        $html = Get-Content -LiteralPath (Join-Path (Split-Path $PSScriptRoot -Parent) 'pannello/pannello-operatore.html') -Raw
        $html | Should -Match 'function eseguiComandoDiretto'
        $html | Should -Match 'view-tab-remoto'
        $script:SrcPs1 | Should -Match 'Esegui-IstruzioneLocale'
        $script:SrcPs1 | Should -Match "percorso -eq '/cmd'"
        Test-Path -LiteralPath (Join-Path (Split-Path $PSScriptRoot -Parent) 'tools/telecomando.ps1') | Should -BeTrue
        Test-Path -LiteralPath (Join-Path (Split-Path $PSScriptRoot -Parent) 'remote/commands.json') | Should -BeTrue
    }
    It 'espone il launcher dedicato Post Vendita.bat nella cartella e supporta -PostVendita senza doppio selettore nel pannello' {
        $html = Get-Content -LiteralPath (Join-Path (Split-Path $PSScriptRoot -Parent) 'pannello/pannello-operatore.html') -Raw
        $launcherPv = Join-Path (Split-Path $PSScriptRoot -Parent) 'Post Vendita.bat'
        Test-Path -LiteralPath $launcherPv | Should -BeTrue
        (Get-Content -LiteralPath $launcherPv -Raw) | Should -Match '-PostVendita'
        $html | Should -Not -Match 'btnModePostVendita'
        $html | Should -Match 'bannerPostVendita'
        $script:SrcPs1 | Should -Match '\[switch\]\$PostVendita'
        $script:SrcPs1 | Should -Match 'POSTVENDITA'
        $script:SrcPs1 | Should -Match 'ModalitaPostVendita'
    }
}

# Mac: stesso ordine a 3 fasi di Windows (preliminari automatici, operatore,
# finale automatico). Il Mac non ha checkpoint: i passi sono idempotenti e
# una ripresa riparte dall'inizio (i passi gia' fatti si saltano da soli).
Describe 'Mac: ordine dei passi a 3 fasi come Windows' {
    BeforeAll {
        $script:Mac = [System.IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot -Parent) 'setup-mac.sh'))
    }
    It 'la fase 1 e'' preliminari automatici (lingua, orario, ottimizzazione, snapshot)' {
        $script:Mac | Should -Match 'FASE 1 di 3 - Preliminari automatici'
        $iLingua = $script:Mac.IndexOf('FASE 1 - PASSO 1: LINGUA')
        $iOrario = $script:Mac.IndexOf('FASE 1 - PASSO 2: SINCRONIZZAZIONE ORA')
        $iOtt = $script:Mac.IndexOf('FASE 1 - PASSO 3: OTTIMIZZAZIONE')
        $iSnap = $script:Mac.IndexOf('FASE 1 - PASSO 4: SNAPSHOT')
        $iLingua | Should -BeGreaterThan 0
        $iOrario | Should -BeGreaterThan $iLingua
        $iOtt | Should -BeGreaterThan $iOrario
        $iSnap | Should -BeGreaterThan $iOtt
    }
    It 'la fase 2 e'' operatore (dati cliente, nome Mac, servizi) e viene dopo i preliminari' {
        $script:Mac | Should -Match 'FASE 2 di 3 - Dati cliente e passi manuali'
        $script:Mac.IndexOf('FASE 1 di 3') | Should -BeLessThan $script:Mac.IndexOf('FASE 2 di 3')
        $script:Mac.IndexOf('FASE 2 di 3') | Should -BeLessThan $script:Mac.IndexOf('FASE 3 di 3')
    }
    It 'la fase 3 e'' finale automatico (rosetta, app, aggiornamenti, scheda)' {
        $script:Mac | Should -Match 'FASE 3 di 3 - Programmi e aggiornamenti'
        $iRos = $script:Mac.IndexOf('FASE 3 - PASSO 1: ROSETTA')
        $iApp = $script:Mac.IndexOf('FASE 3 - PASSO 2: INSTALLAZIONE APPLICAZIONI')
        $iAgg = $script:Mac.IndexOf('FASE 3 - PASSO 3: AGGIORNAMENTI')
        $iSch = $script:Mac.IndexOf('FASE 3 - PASSO 4: FILEVAULT')
        $iRos | Should -BeGreaterThan 0
        $iApp | Should -BeGreaterThan $iRos
        $iAgg | Should -BeGreaterThan $iApp
        $iSch | Should -BeGreaterThan $iAgg
    }
    It 'niente piu'' "FASE 1 di 2" / "FASE 2 di 2"' {
        $script:Mac | Should -Not -Match 'FASE [12] di 2'
    }
    It 'il pannello Mac ha scorciatoie 1/2/3, riga Da fare e Passaggi nello stesso ordine' {
        $script:Mac | Should -Match "document.addEventListener\('keydown'"
        $script:Mac | Should -Match 'daFareRow'
        $iTab = $script:Mac.IndexOf('tab-passaggi')
        $iOtt = $script:Mac.IndexOf('3. Ottimizzazione macOS', $iTab)
        $iSnap = $script:Mac.IndexOf('4. Snapshot APFS', $iTab)
        $iNome = $script:Mac.IndexOf('5. Nome del Mac', $iTab)
        $iOtt | Should -BeGreaterThan 0
        $iSnap | Should -BeGreaterThan $iOtt
        $iNome | Should -BeGreaterThan $iSnap
    }
    It 'Post Vendita Mac salta ancora app, aggiornamenti e scheda' {
        $script:Mac | Should -Match 'PROFILO="NESSUNO"'
        $script:Mac | Should -Match 'salto generazione Scheda-Consegna-Cliente\.pdf'
    }
}

# Rimozione antivirus di prova: McAfee e' lento e MCPR va completato a mano
# (codice di verifica CAPTCHA); finche' l'antivirus non e' sparito il passo
# resta in stato 'azione' e il checkpoint non avanza oltre avprova.
Describe 'Rimozione antivirus di prova (MCPR)' {
    BeforeAll {
        $script:Src = [System.IO.File]::ReadAllText($script:SetupPath)
        $script:Html = [System.IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot -Parent) 'pannello/pannello-operatore.html'))
    }
    It 'il disinstallatore standard ha 120 secondi, non 30' {
        $script:Src | Should -Match '\$tAv -lt 240'
        $script:Src | Should -Not -Match '\$tAv -lt 60'
    }
    It 'avprova va in stato azione (non done) se McAfee o Norton resistono' {
        $script:Src | Should -Match '\$toolDedicatoAvviato = \$mcafeeResta -or \$nortonResta'
        $script:Src | Should -Match 'Update-PannelloStatus -TaskId "avprova" -Stato "azione"'
        $script:Src | Should -Match '\$Global:AvProvaAzioneRichiesta = \$true'
    }
    It 'il dettaglio azione nomina il tool giusto (MCPR con codice, NRnR Solo rimozione)' {
        $script:Src | Should -Match 'completa MCPR \(inserisci il codice di verifica\)'
        $script:Src | Should -Match 'completa NRnR'
        $script:Src | Should -Match 'Solo rimozione'
    }
    It 'il checkpoint non avanza oltre avprova finche'' l''azione e'' in sospeso' {
        $script:Src | Should -Match 'if \(\$Global:AvProvaAzioneRichiesta\)'
        $script:Src | Should -Match 'Save-Fase \$idxAvProva'
    }
    It 'il pannello mostra lo stato azione (badge, riga Da fare) e non lo conta come fatto' {
        $script:Html | Should -Match 'badge-azione'
        $script:Html | Should -Match "stato === 'azione'"
        $script:Html | Should -Match 'Azione richiesta'
        $script:Html | Should -Match 'azioni\.length'
    }
    It 'la configurazione non si chiude come completata con un''azione in sospeso' {
        $script:Src | Should -Match 'azioniPendenti'
    }
    It 'lo stato azione scatena anche il live log su GitHub' {
        $script:Src | Should -Match '''azione'''
    }
}

Describe 'Audit URL diretti (anti-degrado /last/ e /latest/, fallback VLC)' {
    BeforeAll {
        $script:RadiceUrl = Split-Path $PSScriptRoot -Parent
        $script:FileConUrl = @(
            'setup-pc.ps1',
            'setup-mac.sh',
            'PC Facile Chromebook.html'
        )
    }
    It 'nessun URL in setup-pc.ps1, setup-mac.sh o Chromebook combina /last/ o /latest/ con una versione nel filename' {
        $violazioni = @()
        foreach ($rel in $script:FileConUrl) {
            $testo = [System.IO.File]::ReadAllText((Join-Path $script:RadiceUrl $rel))
            foreach ($m in [regex]::Matches($testo, 'https?://[^\s"''<>`)\]]+')) {
                $u = $m.Value.TrimEnd(',', ';', '.')
                $senzaQuery = ($u -split '[?#]')[0]
                if ($senzaQuery -match '(?i)/(last|latest)/') {
                    $fileName = ($senzaQuery -split '/')[-1]
                    if ($fileName -match '(?i)(?:\d+\.\d+|\b7z\d{4}\b|\d{4,}|[-_.]v\d+)') {
                        $violazioni += "${rel}: $u"
                    }
                }
            }
        }
        $violazioni | Should -BeNullOrEmpty
    }
    It 'ogni URL get.videolan.org include ?direct per scaricare il binario e non la pagina HTML' {
        $senzaDirect = @()
        foreach ($rel in @('setup-pc.ps1', 'setup-mac.sh')) {
            $testo = [System.IO.File]::ReadAllText((Join-Path $script:RadiceUrl $rel))
            foreach ($m in [regex]::Matches($testo, 'https?://get\.videolan\.org/[^\s"''<>`)\]]+')) {
                $u = $m.Value.TrimEnd(',', ';', '.')
                if ($u -notmatch '\?direct($|&)') {
                    $senzaDirect += "${rel}: $u"
                }
            }
        }
        $senzaDirect | Should -BeNullOrEmpty
    }
    It 'VLC usa archivio versionato stabile + mirror su Windows (fallback e catalogo offline) e su Mac' {
        $ps1 = [System.IO.File]::ReadAllText((Join-Path $script:RadiceUrl 'setup-pc.ps1'))
        $mac = [System.IO.File]::ReadAllText((Join-Path $script:RadiceUrl 'setup-mac.sh'))
        $ps1 | Should -Not -Match 'vlc/last/win64/vlc-'
        $ps1 | Should -Not -Match 'vlc-3\.0\.21'
        ([regex]::Matches($ps1, 'download\.videolan\.org/pub/videolan/vlc/3\.0\.24/win64/vlc-3\.0\.24-win64\.exe')).Count | Should -BeGreaterOrEqual 2
        ([regex]::Matches($ps1, 'get\.videolan\.org/vlc/3\.0\.24/win64/vlc-3\.0\.24-win64\.exe\?direct')).Count | Should -BeGreaterOrEqual 2
        $mac | Should -Match 'installa_fallback_diretto_mac'
        $mac | Should -Match 'download\.videolan\.org/pub/videolan/vlc/3\.0\.24/macosx/vlc-3\.0\.24-universal\.dmg'
        $mac | Should -Match 'get\.videolan\.org/vlc/3\.0\.24/macosx/vlc-3\.0\.24-universal\.dmg\?direct'
    }
    It 'nessun URL noto rotto o obsoleto dall''audit resta in setup-pc.ps1' {
        $ps1 = [System.IO.File]::ReadAllText((Join-Path $script:RadiceUrl 'setup-pc.ps1'))
        foreach ($rotto in @(
            'zoom\.us/client/latest/ZoomInstaller\.msi',
            'aimp_5\.40\.2726_w64\.exe',
            'LibreOffice_26\.8\.0_Win_x86-64\.msi',
            'LibreOffice_26\.2\.6_Win_x86-64\.msi',
            'gimp-2\.10\.38-setup\.exe'
        )) {
            $ps1 | Should -Not -Match $rotto
        }
    }
}
