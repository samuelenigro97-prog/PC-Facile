# Changelog

Formato ispirato a [Keep a Changelog](https://keepachangelog.com/it/1.1.0/).

## [13.30.11] - 2026-12-20

### Corretto — Fallback VLC e audit completo URL diretti (Win / Mac / Chromebook)
- **VLC (`setup-pc.ps1`)**: rimosso l'URL deperibile `/pub/videolan/vlc/last/win64/vlc-3.0.21-win64.exe` e il link `get.videolan.org` senza `?direct` (restituiva pagina HTML) da `Install-AppDirectFallback` e `Invoke-PreparaUSBOffline`, sostituiti con path archivio versionati stabili `vlc 3.0.24` (`download.videolan.org`, `get.videolan.org/...?direct` e mirror italiano `videolan.mirror.garr.it`).
- **Audit URL diretti (`setup-pc.ps1`)**: riparati tutti gli URL rotti (404/403) e aggiornati quelli obsoleti in fallback diretto e catalogo offline:
  - **7-Zip**: `24.09`/`24.08`/`23.01` → `26.06` (`7-zip.org` + mirror GitHub `ip7z/7zip` + riserva `26.00`).
  - **GIMP**: `3.0.8`/`2.10.38` → `3.2.8` con riserva `3.0.8`.
  - **Adobe Acrobat Reader**: allineato a `2600322075` 64-bit Italiano (`_it_IT.exe`) + `_MUI.exe` in entrambi i cataloghi.
  - **LibreOffice**: rimossi `26.8.0` e `26.2.6` (404), aggiornati a `26.8.3` / `26.2.7` + archivio permanente `downloadarchive.documentfoundation.org/libreoffice/old/26.8.3.1/`.
  - **AIMP**: rimosso build `5.40.2726` (404), mantenuti endpoint dinamici ufficiali `id=3` (x64) e `id=4` (x86).
  - **Zoom**: rimosso `ZoomInstaller.msi` (403 Forbidden), affiancato `ZoomInstallerFull.exe` al `.msi` nel fallback.
  - **Steam & Discord**: allineati doppio CDN (`fastly` + `akamai`) e installer Discord x64 anche nel catalogo offline.
- **Parità Mac (`setup-mac.sh` v2.33)**: estesa la scansione offline USB alle cartelle `offline` e `PC Facile/` e aggiunto `installa_fallback_diretto_mac` per VLC (`vlc-3.0.24-universal.dmg` sugli stessi 3 mirror stabili) quando Homebrew fallisce.
- **Parità Chromebook (`PC Facile Chromebook.html`)**: verificato che tutti gli URL del catalogo siano link store/web-app non deperibili e allineata la versione a `v13.30.11`.
- **Test Pester (`tests/PcFacile.Tests.ps1`)**: aggiunti test di regressione che vietano URL con `/last/` o `/latest/` insieme a una versione nel filename su Windows, Mac e Chromebook, verificano `?direct` su `get.videolan.org` e bloccano il ritorno degli URL rotti rimossi.

## [13.5.3] - 2026-11-09

### Modificato — Accessibilità e Design Pannello Operatore (Impeccable)
- Risolti i contrasti WCAG AA nel pannello operatore: testo scuro ad alto contrasto (`#00122b`) su arancione Unieuro (`#EE7203`) nei badge, logo e pulsanti; testo grigio leggibile (`#94a3b8`) su blu notte; sfondo pulsante avvio verde a contrasto certificato (`#15803d`).
- Rimosso l'anti-pattern del bordo inferiore spesso su intestazione arrotondata (`border-bottom: 4px` su `border-radius: 12px`), sostituito da un'elevazione uniforme con ombra morbida.
- Rafforzata la gerarchia tipografica portando il titolo principale `h1` a 20-22px per una chiara distinzione visiva rispetto al corpo testo.
- Parità completa garantita tra `pannello/pannello-operatore.html`, `setup-pc.ps1` e `setup-mac.sh`.

## [Unreleased]

### Modificato
- Pannello operatore: tutte le checkbox dei servizi (inclusa Unieuro Cyber Protection ed Email Proton) sono ora defleggate di default, attivabili solo se selezionate dall'operatore.
- Dati cliente: nome e cognome non sono più obbligatori per confermare la configurazione (default automatico su profilo "Utente"). Parità mantenuta su Windows e macOS.
- Autodisinstallazione antivirus stock (McAfee): rimossi i prompt di conferma manuale in `PC Facile.bat` (`choice /c SN` e `choice /c SRC`); la disinstallazione ufficiale e l'eventuale pulizia MCPR si avviano automaticamente per velocizzare e snellire la procedura.

### Corretto
- Smoke test CI Windows: in modalita' `-Test` simula il processo DISM WinSxS invece di avviarlo in background, chiude job/progress bar rimasti aperti e imposta `$ProgressPreference = 'SilentlyContinue'` per evitare fallimenti spuri con exit code 1.
- Passo lingua: in modalita' `-Test` simula l'installazione del language pack it-IT evitando tentativi di rete reali e timeout durante gli smoke test della CI.
- Gli errori certificato delle sorgenti winget, incluso `0x8A15005E` durante l'installazione di WhatsApp, ora conservano il codice di uscita e attivano il ripristino automatico delle sorgenti.

### Aggiunto — auto-report su GitHub
- A fine lavoro, se ci sono voci ERRORE/AVVISO (o imprevisti gestiti), lo
  script apre automaticamente una Issue su GitHub con i dettagli tecnici
  (modello PC, versione Windows/script, data) e l'elenco dei problemi.
  **Mai** nome cliente, email o password. Niente issue se tutto è andato
  liscio. Silenzioso su qualunque fallimento (rete, token scaduto): non
  blocca mai la consegna del PC. Usa un token GitHub fine-grained con
  l'unico permesso "Issues: write" su questo repository.

### Corretto — errore rosso nel passo lingua
- `Set-SystemPreferredUILanguage` stampava in rosso "RPC_E_CHANGED_MODE"
  (errore non terminante, il `catch {}` non lo fermava). Ora è silenzioso: se
  il display è già in italiano non cambia nulla, e il resto della lingua viene
  impostato dalle altre chiamate del passo.

### Modificato — primo avvio di Edge
- Disattivata anche la schermata del consenso ai dati di esplorazione
  ("Consenti / Non consentire / Conferma e continua"), le schede promozionali
  e gli inviti all'accesso, tramite le policy Edge in `Set-EdgeFirstRunPolicies`
  (si aggiungono a quelle già presenti per accesso, sincronizzazione e import).

### Modificato — scheda di consegna
- Tolta **ogni** info sulla Garanzia Legale: non appare più né sulla scheda
  PDF/HTML di consegna, né nel check salute (diagnostica), né nel log
  tecnico interno, né nei dati del pannello operatore.

### Corretto — password/email invertivano nome e cognome
- Nello step "Account cliente" e nella rete di sicurezza finale, la password
  suggerita usava `$nomeCliente` ("Cognome Nome", costruito dal pannello) invece
  del solo nome: `New-PasswordCliente` prende sempre la prima parola, quindi
  generava la password dal **cognome**. Ora usa i campi separati Nome/Cognome
  del pannello (niente ambiguità di ordine), con lo stesso fallback di prima
  se non disponibili. Corretta anche l'email (nel pannello e nel ripiego
  console): veniva passata a `New-EmailCliente` nell'ordine "Cognome Nome",
  che la funzione interpreta al contrario (si aspetta "Nome Cognome"),
  invertendo cognome e nome nell'indirizzo generato.
- Tolto `Google Play Games` (bloatware Acer): l'EULA interattiva lo fa fallire
  sempre in `winget upgrade --all --silent` (exit code 74103). Ora viene
  rimosso nello step di pulizia iniziale (via winget e via registro), invece
  di restare installato e fallire ad ogni aggiornamento.

### Corretto — la scheda inventava le credenziali Outlook senza Office venduto
- La scheda di consegna generava in automatico email Outlook (`cognomenome@outlook.it`) e password (`Nome123!`) appena si scriveva il nome del cliente, anche senza pacchetto Office venduto — e lo script non crea nessun account Microsoft, quindi il cliente provava a entrare con credenziali inesistenti. Ora c'è la spunta "Crea account Microsoft / Outlook" nel pannello (spenta di default; si accende da sola scegliendo una card Office): senza spunta, niente auto-compilazione e niente credenziali in scheda. La riga "Servizi inclusi" ora elenca solo ciò che è stato venduto (Office / Microsoft 365 solo con card, LibreOffice solo se scelto).

### Modificato — solo PDF sul Desktop
- A fine lavoro sul Desktop del cliente resta **solo** `Scheda-Consegna-Cliente.pdf`.
  L'HTML si genera in `C:\ProgramData\PCFacile\consegna`, Edge headless (profilo
  temporaneo, senza intestazioni) lo converte e, solo se il PDF esiste ed è
  > 0 byte, l'HTML viene cancellato. Se il PDF fallisce resta sul Desktop
  l'HTML come ripiego. `Riepilogo-Configurazione-PC.txt` non va più sul Desktop
  (anche quello lasciato da versioni precedenti viene tolto): il riepilogo è in
  `C:\ProgramData\PCFacile\log\riepilogo-tecnico.txt`, ora senza password né
  recovery key BitLocker. Antivirus / Cyber Protection attivati compaiono
  nella scheda.
- Niente più `NON CANCELLARE - Chiave di Ripristino BitLocker.txt` sul Desktop:
  la chiave è solo nella scheda PDF, in un riquadro rosso "Conserva questa
  chiave" subito sotto le credenziali. La copia lasciata da versioni precedenti
  viene tolta (tranne se la chiave non è stata letta in questa sessione). La
  chiave non va mai nei log.

### Modificato — avvio unico
- **Un solo modo di avvio**: doppio click su `PC Facile.bat` → McAfee →
  auto-aggiornamento → fase 1 subito → pannello locale aperto dallo script dove
  si inseriscono una volta i dati del cliente → fase 2 e 3. Office è l'ultimo
  passo della fase 1 (il primo che usa i dati); i passi manuali leggono tutto
  dal pannello (nessuna domanda in console). Ripresa automatica con i dati del
  cliente nel checkpoint (Schema 3).
- Pannello: scelta Office (nessuna / Microsoft 365 / perpetuo / LibreOffice) e
  profilo programmi; pulsante **CONFERMA DATI CLIENTE**.
- Mac: niente menu, stesso ordine (aggiornamenti per ultimi), dati dal pannello.

### Rimosso
- Menu iniziale (1 Zero-Touch, 2 Registrazione guidata/Agente IA, 3 Prepara USB,
  4 Check salute) e i parametri `-Espresso`/`-ZeroTouch`, `-Manuale`, `-Menu`,
  `-AgenteIA`, `-Migrazione`, `-Veloce`, `-skipRestore` (ora ignorati).
- Modulo `Invoke-BrowserAutoSignup` (Agente IA) e `Invoke-MigrazioneDati`.
- Pannello su GitHub Pages (`docs/index.html`, mai pubblicato): la sorgente è
  ora `pannello/pannello-operatore.html`; il server locale non accetta più
  l'origine GitHub Pages. Via anche "Scarica PC Facile.bat" e il comando Win+R.
- Canali dati alternativi: appunti `PCFACILE_CRED:`, file
  `pcfacile-cred*.json` in Download/Desktop/TEMP, file di stato
  `pcfacile-status.js`, prompt console a timeout. Resta solo HTTP locale (più un
  ripiego minimo in console se il pannello non si apre).

### Aggiunto
- Aggiornamento automatico della chiavetta: `manifest.txt` (file + SHA256) e
  modalità `setup-pc.ps1 -AggiornaUSB`, usata da `PC Facile.bat` a ogni avvio;
  equivalente in `PC Facile.command` per Mac. File sostituiti solo dopo la
  verifica SHA256; cartella `wifi` mai toccata; auto-aggiornamento sicuro del
  launcher tramite `PC Facile.bat.nuovo`.
- `tools/aggiorna-manifest.ps1` per rigenerare manifest e impronte; test Pester
  che impediscono al manifest di disallinearsi.
- *Prepara USB* usa il manifest (file verificati) invece dei download non
  verificati.
- Pannello operatore: server locale in background (runspace) che risponde
  sempre; `GET /status` restituisce avanzamento reale, fasi, hardware, seriale,
  versione e ora di avvio, così funziona anche il pannello su GitHub Pages.
  Stato "il PC aspetta i dati del cliente". Preflight con
  `Access-Control-Allow-Private-Network`.
- `tools/sincronizza-pannello.ps1` e test Pester: il pannello dentro
  `setup-pc.ps1` resta identico a `docs/index.html`.

### Modificato
- Pannello operatore (web, locale e Mac): un solo pulsante **AVVIA
  CONFIGURAZIONE**; lo script parte solo con dati confermati (`Conferma`,
  cognome, nome, servizi) e non più al primo tasto digitato. Esito vero
  dell'invio (ricevuto / rifiutato / PC non raggiunto), errori in rosso,
  campi senza dati di esempio, schermata iniziale onesta (0%, "Script non
  avviato"), tempo dall'avvio dello script, esito finale con elenco degli
  avvisi, layout adatto a mezzo schermo e telefono, pulsanti da almeno 44 px,
  etichette accessibili. Tolte le parti inutili (vedi PR).
- Il server locale accetta dati solo dal pannello ufficiale (GitHub Pages) o
  dal pannello aperto dallo script (`file://`).

### Corretto
- `PC Facile.bat`: se `setup-pc.ps1.sha256` non si scarica il download viene
  scartato (prima veniva eseguito senza verifica); la copia sulla chiavetta si
  aggiorna solo dopo una verifica riuscita.
- `PC Facile.bat`: argomenti utente ricostruiti correttamente dopo l'elevazione
  (il marcatore interno `elevated` non arriva più allo script); controllo
  Internet via HTTP con fallback invece del solo ping a 8.8.8.8.
- `PC Facile.bat` salvato con fine riga CRLF anche nel repository
  (`.gitattributes`: `*.bat -text`), così GitHub raw serve un .bat valido.
- Connessione Wi-Fi da `wifi.txt`/`wifi.ini`/`wifi.conf` in `setup-pc.ps1`
  (array di `Join-Path` errato: falliva sempre in silenzio).
- Pannello operatore (web e locale): la sincronizzazione automatica non
  partiva (`telefono` non definito); pulsante "Scarica PC Facile.bat" ora
  scarica davvero il file; comando Win+R corretto e sotto il limite della
  finestra Esegui.
- Escape HTML/XML/sed dei valori inseriti nel pannello, nella scheda di
  consegna Mac e nei profili Wi-Fi.
- Pulizia: file credenziali `pcfacile-cred*.json` e pannelli temporanei con la
  password cancellati; impostazioni della console (colori/font) ripristinate
  dal backup originale a fine lavoro.
- `setup-mac.sh`: rimosso `eval` sui dati letti dal pannello.
- `PC Facile.command`: file temporaneo con `mktemp` e verifica SHA256 tramite
  il nuovo `setup-mac.sh.sha256` (controllato dai test Pester in CI).

### Aggiunto
- Licenza MIT (`LICENSE.md`).
- Template GitHub per bug report, feature request e pull request.
- Runbook release manuale in `docs/RELEASE.md`.

### Da automatizzare quando il permesso `workflow` sarà attivo
- Generazione changelog da commit/PR.
- Release GitHub con artifact `setup-pc.ps1`, `setup-pc.ps1.sha256` e launcher.
