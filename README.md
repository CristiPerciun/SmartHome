# SmartHome

La casa su tre piani in digitale:

- **Casa su tre piani 3D**: il modello 3D interattivo della casa, con le misure in rosso della pianta, le stanze cliccabili e gli arredi.
- **Casa**: l'app per accendere e spegnere le luci Shelly dal telefono, in casa e fuori casa. È fatta di due parti:
  - `casa_app`, qui: l'app Flutter, una web app che si installa come un'app;
  - il server `casa-server`, che gira sul Raspberry Pi. Dal 14/12/2026 sta nel repository **sv_home**, cartella `smart-home-sv`, insieme agli altri servizi del Raspberry. È privato: sul PC sta in `WorkSpace\sv_home\smart-home-sv`, accanto a questa cartella, e il suo README spiega installazione, account, impostazioni, API e problemi comuni.

Questo repository invece è pubblico, quindi qui non ci sono password, chiavi, né dominio, indirizzo e utente del Raspberry: dove servono trovi `<il-tuo-dominio>`, `<utente>` e `<ip-del-raspberry>`, e i valori veri sono nel README di sv_home.

**L'app**: https://cristiperciun.github.io/SmartHome/ — si entra con il proprio account di casa, creato sul Raspberry. GitHub Pages la serve dalla cartella `docs/` del ramo `main` (Settings → Pages: «main», «/docs»); parla con casa-server sul Raspberry, che accetta le richieste da `cristiperciun.github.io` (`CORS_ORIGINS` nel suo `.env`). Dopo ogni modifica dell'app, prima del push, va rifatta `docs/`, se no online resta la versione di prima: `sh casa_app/tool/pages.sh https://<il-tuo-dominio>/casa/api/` (compila in `casa_app/build/pages` e copia in `docs/`, tenendo `.nojekyll`), poi commit e push. La versione con una casa finta, senza server, resta in `lib/main_demo.dart`.

Per partire:

1. il server: la prima installazione di sv_home sul Raspberry, dalla rete di casa (README di sv_home, «Prima installazione»);
2. l'app:
   ```powershell
   cd casa_app
   flutter pub get
   flutter test
   flutter build web --release --base-href /casa/
   scp -r build/web <utente>@<ip-del-raspberry>:sv_home/smart-home-sv/
   ```

## Come funziona

```
 Telefono, tablet o PC (app Casa)
        │  https://<il-tuo-dominio>/casa/        login con gli account di casa
        ▼
 Router ──── HTTPS ────▶ Raspberry Pi 3, ~/sv_home
                          nginx
                          ├─ /casa/ → casa-server (127.0.0.1:8090)     sv_home/smart-home-sv
                          └─ /      → garmin-sync (8080)                sv_home/garmin-sync-server
                                │
                                │  API locali delle Shelly, sulla rete di casa
                                ▼
                          Shelly 1 / Plus / Pro / Dimmer / 2.5 …
```

- **Dove sta l'app.** È una pagina web servita dal Raspberry stesso: niente store. Si apre dal browser e si aggiunge alla schermata Home.
- **Chi può entrare.** Solo gli account creati sul Raspberry: niente Firebase né altri servizi esterni. Come si creano è spiegato nel README di smart-home-sv, «Account».
- **Come parla con le Shelly.** casa-server usa le loro API locali sulla rete di casa, senza cloud. Trova da solo le Shelly ogni 30 minuti e ne legge lo stato ogni 5 secondi.
- **Le stanze.** Sono quelle del modello 3D, con gli stessi nomi e codici (`cucina`, `camera-retro`, …), più Scala e Giardino.
- **La grafica.** È la proposta 6, «Sistem», fatta col tuo design system: neutri caldi, verde muschio per quello che è acceso, Schibsted Grotesk per i titoli, IBM Plex Sans per il testo, IBM Plex Mono per i numeri. È in `design/Proposte grafiche app SmartHome - 6 · Sistem — dal tuo design system.html`. Rispetto alla proposta l'app ha in più la casa 3D; la TV, il riscaldamento e le scene (anche da sole a un'ora o al tramonto) ci sono, mentre cancello, citofono, Alexa e tonalità della luce no: casa-server ancora non li comanda. Sul telefono la Casa segue la bozza «A · Orizzonte» (canvas «Casa sul telefono — tre bozze», https://claude.ai/artifact/B9C9oyhdS6FDm7NHPjwmR7), con carte di stato e di azione come nelle app delle auto. Le tapparelle non ci sono: non sono automatizzate.

## Cartelle

```
SmartHome/
├─ README.md
├─ Casa su tre piani 3D/        modello 3D: apri "Casa su tre piani.html"
├─ casa_app/                    app Flutter "Casa"
│  ├─ lib/                      tema Sistem (theme.dart) e schermate: accesso, Casa, «Regola», Impostazioni
│  ├─ web/                      pagina, icone, manifest, casa3d.js (la casa 3D) e invito/ (l'invito a installarla)
│  └─ test/                     test con le risposte vere del server
└─ design/                      design dell'app e sorgente della casa 3D: vedi design/log_todo.md

sv_home/smart-home-sv/          il server, in un altro repository: vedi il suo README
```

## Prima installazione

Ti servono:

- il Raspberry acceso, con sv_home installato (vedi il README di sv_home, «Prima installazione»);
- sul PC, Flutter (lo stesso di FitAI);
- i comandi `ssh` e `scp`, già presenti in Windows 10 e 11.

Tutti i comandi qui sotto vanno nel PowerShell del PC, dalla cartella SmartHome.

### 1. Server sul Raspberry

Si installa con sv_home, insieme a garmin: segui il README di sv_home, «Prima installazione». Lo script ti chiede anche **email, nome e password di chi può comandare le luci**, un account a testa.

Alla fine, per controllare:

- `https://<il-tuo-dominio>/casa/api/health` deve rispondere `{"status":"ok",…}`;
- `https://<il-tuo-dominio>/casa/` mostra «casa-server è acceso» finché non copi l'app.

### 2. App

```powershell
cd casa_app
flutter pub get
flutter test
flutter build web --release --base-href /casa/
scp -r build/web <utente>@<ip-del-raspberry>:sv_home/smart-home-sv/
```

`flutter test` è facoltativo: controlla che l'app si compili e che legga bene le risposte del server. Non serve riavviare nulla: basta ricaricare la pagina per vedere l'app nuova.

### 3. Primo uso

1. Apri `https://<il-tuo-dominio>/casa/` ed entra con l'email e la password scelte durante l'installazione. Il telefono resta collegato: la password non la chiede più, finché non esci. Quando esce una versione nuova dell'app, quella lasciata aperta si ricarica da sola appena torna in vista.
2. Tocca il profilo in alto a destra: la pagina scivola a sinistra e a destra compare il menu con **Impostazioni** (l'ingranaggio) e il tema (sole o luna); un tocco sulla pagina lo richiude. Le Impostazioni sono divise per categorie e ogni voce dice com'è messa adesso: in cima l'account, in **Casa** «Luci e stanze» ed «Entro in casa», in **Questo telefono** «Avvisi» e «Aspetto». In «Luci e stanze» trovi, piano per piano, tutte le luci che il server ha visto: toccane una, scegli la stanza sul modello 3D e, se vuoi, cambiale nome. Quelle nuove stanno in fondo, sotto «Senza stanza».
3. Torna a **Casa** con la freccia in alto. Dall'alto trovi:
   - «Casa» con la data e il profilo, che apre il menu laterale con Impostazioni e il tema;
   - la casa 3D, con le finestre accese: toccandone una si apre la scheda del suo piano. A Natale, assegnando la presa Shelly dell'albero al posto «Albero di Natale» (Impostazioni, «Luci e stanze»), l'albero compare ai piedi della scala e le sue lucine si accendono con lei. La casa prende tutto lo spazio che resta sopra le carte o le luci, che stanno in basso, subito sopra la barra delle schede;
   - le carte di **Casa**, la pagina principale, con solo gli scenari e lo stato di tutta la casa, disposte come i comandi nelle app delle auto. A sinistra due tessere piccole con la sola icona: **Esco di casa** (la freccia che esce), che spegne tutte le luci delle stanze, ed **Entro in casa** (la freccia che entra), che accende le luci che scegli tu e riprende il riscaldamento se «Esco di casa» l'aveva messo in pausa. Al primo tocco si scelgono le luci; per cambiarle tieni premuta la tessera, o vai in Impostazioni, «Entro in casa». La scelta sta sul server: è la stessa su tutti i telefoni. Una tessera si riempie di chiaro quando la casa è già così: «Esco» con tutte le luci spente, «Entro» con le sue luci tutte accese. Sotto le due tessere **Stato**: «Tutto bene», o che cosa non va in tutta la casa (una luce, il termostato, il gas, il Raspberry), con le parole di casa-server; se i guasti sono più d'uno dice quanti; a destra, alta, **Luci accese** (dove, e quante su quelle delle stanze). Sotto, larga, la carta **Scene**: un tocco su una scena la fa (per esempio «Sera»: una luce al 35%, un'altra spenta, la TV accesa), e il quadretto si riempie quando la casa è già così; tenendola premuta la cambi, con «Nuova scena» ne fai una. Per ogni luce scegli se la scena la lascia com'è, la spegne o la accende, e se vuoi la scena parte anche da sola, nei giorni scelti a un'ora o al tramonto: la fa partire il Raspberry, anche a telefono spento. Ancora sotto, se c'è il termostato, **Riscaldamento**: toccandola in un punto qualsiasi si apre la sua pagina, dove ogni scenario ha il suo interruttore (spento resta nell'elenco, ma il termostato non lo fa). Se il server ha l'account di NeN, la carta dice anche per quanto si può ancora accendere oggi, e quanto tempo resta nel mese e fino a fine contratto senza superare la soglia del gas;
   - in basso, ferma, la barra delle schede: solo icone, come nell'app di Claude. La casetta è **Casa**; la casetta con l'1 è il **Primo piano**, con il 2 il **Secondo piano**; l'auto nel garage è il **Piano terra**, dove c'è l'autorimessa; l'albero è **Fuori**, che c'è se in giardino c'è qualcosa. La scheda scelta è chiara su una pillola; tenendo premuta un'icona, o passandoci sopra col mouse, se ne legge il nome. Un piano apre quel piano nella casa 3D e mostra le sue luci con l'interruttore. Nel **Primo piano**, dopo le luci e il termostato, c'è la carta **Gas**, se il server ha l'account di NeN: quanto se ne è usato nell'anno del contratto e la previsione, contro la soglia. Toccandola si apre la pagina: in cima per quanto si può ancora scaldare (oggi, la settimana, il mese, in tutto) e quanto tocca ai prossimi sette giorni secondo il freddo previsto; poi il verdetto e il ritmo; la prova, dove a ogni scenario si danno degli Smc al mese e si vede quanta caldaia fanno e dove si arriva a fine contratto (il termostato non cambia); infine il mese giorno per giorno, stimato dalle ore di caldaia che misura il termostato, e l'anno. Nel **Secondo piano**, se casa-server ha una TV, dopo le luci c'è la riga **TV**: l'interruttore la accende e la spegne, toccando la riga si apre il telecomando.

   Toccando la riga di un dimmer si apre **Regola**: il numero grande, il cursore e le scelte rapide (25%, 50%, 75%, 100%). Da lì si cambiano anche nome e stanza.

Per averla sul telefono come un'app:

- Android con Chrome: menu ⋮ → **Installa app** (o «Aggiungi a schermata Home»);
- iPhone con Safari: Condividi → **Aggiungi alla schermata Home**. Se l'avevi già aggiunta prima del 14 dicembre, toglila e rimettila: iOS legge i colori della barra in alto quando la aggiungi. Da lì la striscia dietro l'orologio ha il colore del tema e la Casa finisce sopra l'indicatore Home.

**Gli avvisi sul telefono.** In Impostazioni → **Avvisi** accendi l'interruttore e dai il permesso: da allora il telefono ti avvisa anche ad app chiusa, per esempio se il termostato non si collega o ha le pile quasi scariche, se il gas di oggi è finito o se una Shelly non risponde. Scegli tu di che cosa, su ogni telefono; «Manda un avviso di prova» controlla che arrivino. Su iPhone funzionano solo dall'app aggiunta alla schermata Home.

**Per invitare qualcuno** manda il link `https://cristiperciun.github.io/SmartHome/invito/?nome=<Nome>`. La pagina saluta per nome e il tasto «Installa Casa sull'iPhone» apre i passaggi del browser con cui si apre il link, scritti per la sua versione di iOS: su iPhone nessuna pagina può installare un'app da sola. Con iOS 26 in Safari sono ••• → Condividi → Visualizza altro → Aggiungi alla schermata Home → Aggiungi, con una freccia verso •••; in Chrome Condividi è accanto all'indirizzo, poi gli stessi passaggi. Su Android il tasto la installa davvero. Se il link si apre dentro un'altra app (Instagram, Facebook, …) la pagina spiega come passare a Safari. Il nome sta solo nel link, non in questo repository. Per entrare serve comunque un account di casa (README di smart-home-sv, «Account»). La pagina è `casa_app/web/invito/index.html`: la build di Flutter la copia in `docs/invito/`.

Il videocitofono BTicino (Classe 300EOS) ha un sistema chiuso e non può aprirla; un tablet appeso al muro sì. Su uno schermo largo almeno 900 punti, come un tablet in orizzontale o il PC, la casa intera a piani tagliati sta a sinistra (si tocca una stanza qualsiasi) e il resto a destra. Il tema segue quello del telefono; il pulsante in alto passa al chiaro o allo scuro e in Impostazioni, «Aspetto», si torna ad «Automatico». La scelta resta su quel telefono o tablet.

## Aggiornare

- **Server**: commit e `git push` in sv_home. Entro 3 minuti il Raspberry si aggiorna da solo, anche da fuori casa. Non tocca `.env`, le stanze, gli account né l'app.
- **App**: rifai `flutter build web --release --base-href /casa/` e lo `scp` di `build/web` in `sv_home/smart-home-sv/`, nella cartella home del Raspberry.

## Il server

Account, impostazioni, comandi sul Raspberry, problemi comuni, modelli di Shelly e API di casa-server sono nel README di smart-home-sv, in sv_home.

## Sviluppo

- **Test del server, JSON dei test dell'app e casa-server di prova sul PC**: vedi il README di smart-home-sv, «Sviluppo». Gli strumenti del server trovano da soli questa cartella casa_app, accanto a sv_home in WorkSpace.
- **Se cambi il formato delle API**, rigenera i JSON dei test dell'app dalla cartella del server, poi lancia `flutter test` qui:
  ```powershell
  cd ..\sv_home\smart-home-sv
  .venv\Scripts\python tools\make_app_fixtures.py
  ```
- **Per provare l'app sul PC contro il server vero**:
  1. metti `CASA_DEV_CORS=1` nel `.env` del server e riavvia il servizio;
  2. lancia `flutter run -d chrome --dart-define=CASA_API=https://<il-tuo-dominio>/casa/api/`.
- **Per provare l'app vera sul PC, login compreso**, c'è un casa-server di prova con le Shelly simulate e un account di prova (è scritto in `tools/dev_server.py` del server, e vive solo in una cartella temporanea):
  ```powershell
  cd casa_app
  flutter build web --release --base-href /casa/
  cd ..\..\sv_home\smart-home-sv
  .venv\Scripts\python tools\dev_server.py
  ```
  Poi apri http://localhost:8767/casa/. In Claude Code è il lancio «casa-server-prova».
- **Per provare l'app senza Raspberry e senza login** c'è la versione di prova `lib/main_demo.dart`: accetta qualsiasi email e password (il saluto prende il nome dall'email) e ha una casa in memoria con 10 Shelly (il Portico non risponde; una è la presa dell'albero di Natale). Nella cartella casa_app:
  ```powershell
  flutter build web -t lib/main_demo.dart -o build/demo
  python -m http.server 8766 --directory build/demo
  ```
  Poi apri http://localhost:8766. In Claude Code lo stesso server è il lancio «casa-app-prova».
- **La casa 3D** è `casa_app/web/casa3d.js`, compilato da `design/casa3d/src/embed.js` con three.js dentro. Dopo una modifica ricompilalo come spiegato in `design/log_todo.md` e copia `design/casa3d/dist/casa3d.js` in `casa_app/web/`.

## Prossimi passi

- Il termostato: i primi comandi veri dall'app sono arrivati (26 dicembre 2026); resta da vedere una settimana intera in automatico.
- Il gas: le ore di caldaia si contano dal 26 dicembre 2026. Con la lettura di gennaio di NeN si tara la potenza della caldaia: allora si controllano la stima e il tempo di riscaldamento che resta.
- Il touchpad della TV: muove il puntatore del browser con le frecce tenute premute, e l'ha provato solo una TV finta. Da vedere sulla TV vera; l'app «BROWSER» ha un canale suo, più diretto, di cui mancano ancora i messaggi.
- Cancello, citofono e tonalità della luce, se casa-server li potrà comandare.
