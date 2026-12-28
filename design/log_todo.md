# Design dell'app Casa con la casa 3D: log e cose da fare

11 dicembre 2026, pomeriggio. Fermato una prima volta su tua richiesta, poi ripreso lo stesso giorno: il canvas ora ha tutte le schermate, e la casa 3D è passata dal plastico bianco a una resa realistica (punto 6).

14 dicembre 2026: l'app Flutter provata nel browser contro il design, con il layout del tablet a muro e tre correzioni al modulo 3D (punto 7).

14 dicembre 2026, sera: la bozza A nell'app, con le carte «Stato», «Luci accese», «Esco di casa» ed «Entro in casa» e senza tapparelle (punto 10); la barra in alto dell'iPhone (punto 11).

## Cosa ho fatto

1. **Letto il progetto.** L'app Flutter `casa_app` (accesso, casa, «Shelly e stanze»), le API e le stanze di `casa-server`, il modello three.js di `Casa su tre piani 3D` (il primo modello, tolto da questo repository il 28/12/2026). I dati di esempio del design vengono dai JSON dei test dell'app.
2. **Scelto lo stile, confermato da te.** Il look del modello 3D: plastico bianco, grafite, font Barlow, ambra per le luci accese. Non ho usato «CustomBrandGuideline», il design system predefinito dell'organizzazione in Claude Design, perché l'app è un progetto personale. Dopo, su tua richiesta, la casa non è più un plastico ma ha materiali veri (punto 6); grafite, Barlow e ambra restano lo stile dell'interfaccia.
3. **Creato il modulo `casa3d`.** È il modello 3D della casa da mettere in qualsiasi pagina, comandato dagli attributi di un `<canvas data-casa3d>`:
   - viste: esterno, tutta la casa (i tre piani affiancati), un piano, una stanza, con il volo della telecamera dall'una all'altra;
   - le stanze con la luce accesa si illuminano (luce calda e pavimento ambra) e, da fuori, le loro finestre;
   - nella vista di un piano i nomi delle stanze sono scritti sul pavimento;
   - toccando una stanza, o da fuori una finestra accesa, la pagina riceve l'id della stanza;
   - tema chiaro e tema «sera» (scuro);
   - disegna solo mentre qualcosa si muove, così più modelli nella stessa pagina non pesano.
   - Provato nel browser con `casa3d/dist/test.html`: 6 modelli insieme, uno anche dentro uno shadow DOM, nessun errore in console.
4. **Creato il canvas Claude Design** «App Casa con la casa 3D». Il primo (VNKX98FV3VKrV6XhmER1XY) alla ripresa non esisteva più, quindi ne ho creato un altro con lo stesso nome:
   - **https://claude.ai/artifact/3AAZh815dWpYxv13n7ycWt** (slug `1179dd74-8329-4663-ac7d-7aff2d236271`), privato;
   - `casa3d.js` caricato come asset: ora `/_blob/0ebeaadf7905637eea971f3bc0e1d4cd` (la versione realistica). Il plastico di prima, `/_blob/e4af6abc3912fc4a6f56514d4a70a7f8`, è ancora sul canvas ma nessuna schermata lo usa.
5. **Disegnato le schermate** (ripresa dell'11/12). Sono tutte interattive con Play:
   - **Casa**: stato, «Spegni tutto», la casa 3D vista da fuori e il selettore Casa, Terra, Primo, Secondo. Toccando una finestra accesa o una stanza la telecamera entra nella stanza e l'elenco mostra solo quella. Interruttori, dimmer con cursore, tapparella con le frecce che si muove davvero. Le stanze accese nel 3D seguono gli interruttori.
   - **Stanza**: la schermata Casa aperta sulla Camera sul retro (la importa, non è una copia).
   - **Shelly e stanze**: le 5 Shelly dei test con modello, IP e generazione; il Portico non risponde. Toccando una luce si apre il foglio con nome e stanza: la stanza si sceglie toccandola nel modello 3D del piano (Scala e Giardino, che il modello non disegna, con i pulsanti sotto).
   - **Scegli la stanza di una luce**: in più rispetto al piano, la schermata Shelly con il foglio già aperto sul Lampadario, per vederlo senza Play.
   - **Accesso**: la casa da fuori con due finestre accese, email, password con «mostra», «Entra» porta a Casa.
   - **Tablet a muro, di sera**: tema scuro, i tre piani affiancati e il pannello delle luci. Di sera la luce del garage è accesa e la tapparella chiusa.
   - Controllo fatto: le misure sul sorgente (allargato il pannello del tablet). **Non ancora visto aperto nel canvas**: se il 3D non compare, è la prima cosa da guardare.
6. **Resa realistica** (11/12, sera). Avevi chiesto una casa «più naturale, non così pixelata, più reale». Nel modulo:
   - **materiali** disegnati al volo, senza immagini da scaricare: intonaco sulle pareti, sui solai e sulle scale, parquet di rovere a doghe da 20 cm, piastrelle in cucina e in bagno, cotto sul portico e sul terrazzo, pietra per il muro del giardino, erba;
   - **luce**: luce d'ambiente come in una stanza luminosa e resa fotografica (tone mapping ACES), con i vetri che riflettono;
   - **sole** da davanti a sinistra: la facciata è al sole, il fianco lungo in ombra e l'ombra della casa cade sul prato, anche con la luce che passa dalle finestre. Ombre morbide;
   - un **prato** rotondo intorno alla casa, che sfuma nel colore della pagina; il vialetto è lastricato;
   - **niente più linee sugli spigoli**: erano loro, sottili e scure, a sembrare seghettate quando il canvas rimpicciolisce le schermate;
   - **pavimenti** un po' più scuri lungo le pareti, come in una stanza vera;
   - **risoluzione che segue lo zoom**, anche quello del canvas: disegna una volta e mezzo i pixel che si vedono, fino a 3 volte e a circa 2,6 milioni di pixel per modello. Provato: a metà zoom 0,83, normale 1,67, al doppio 2,33.
   - Provato nel browser in tutte le viste, chiaro e sera, senza errori in console. Ricaricato sul canvas e puntate le sei schermate al modulo nuovo (versione 1797008065-c191). **Non visto aperto nel canvas.**
   - Per tornare al plastico: in `casa3d/plastico/` ci sono il sorgente e il modulo di prima; sul canvas basta rimettere `/_blob/e4af6abc3912fc4a6f56514d4a70a7f8` nelle sei schermate.
7. **L'app Flutter contro il design** (14/12). Provata nel browser la versione di prova (`casa_app/lib/main_demo.dart`) su telefono 390 × 844 e su tablet 1280 × 800, in chiaro e in sera: Accesso, Casa, una stanza, i piani, «Shelly e stanze» e il foglio della stanza. Corretto quello che non tornava:
   - **modulo 3D, casa centrata**: da fuori e sopra un piano la telecamera guardava il centro della pianta, e quello che stava vicino usciva dal bordo di sotto (l'autorimessa, il portico). Ora la casa sta in mezzo, un po' in alto, e sotto resta posto per la frase d'aiuto;
   - **modulo 3D, bordo di sotto**: il prato finiva con un taglio dritto; ora sfuma nella pagina, solo da fuori e sopra un piano;
   - **modulo 3D, contorno della stanza scelta** (`data-select`): non si vedeva quasi mai, perché il pavimento, spinto verso la telecamera, lo copriva. Ora si vede in tutte le viste, chiaro di sera e grafite di giorno;
   - **tablet a muro** come nel design: «Casa» grande in alto, sotto la casa intera e a destra il pannello con le stanze di tutti i piani; toccando una stanza sulla casa o nel pannello, la casa resta ferma e la contorna, il pannello mostra solo quella con «Tutte le stanze». Misure più grandi (carte, righe, interruttori, frecce). Rispetto al design c'è in più il pulsante di «Shelly e stanze», altrimenti dal tablet o dal PC non si arriverebbe alle Shelly né all'uscita;
   - Accesso: la casa a tutta larghezza (nella colonna del modulo, sul tablet il prato si tagliava ai lati) e un po' più lontana (`data-fit` 0,92);
   - la frase d'aiuto sopra la casa ha un alone del colore della pagina, così si legge anche sopra i pavimenti;
   - nel foglio della stanza «Scala», «Giardino» e «Nessuna stanza» tornano su una riga (erano a tutta larghezza, uno sotto l'altro).
   - `flutter analyze` pulito, `flutter test` 21 verdi (nuovo: il tablet a muro). Copia dei file di prima in `SmartHome/backup/prima-del-14-12/`.
   - **Il canvas non è aggiornato**: le sei schermate usano ancora `/_blob/0ebeaadf…`, cioè il modulo senza queste tre correzioni.
8. **La proposta 6 «Sistem» nell'app** (14/12, pomeriggio). Avevi scelto la grafica della proposta 6, fatta con l'altro account Claude e salvata qui come `Proposte grafiche app SmartHome - 6 · Sistem — dal tuo design system.html` (un'esportazione di Claude Design: si apre col browser). L'app ora la segue al posto di grafite, Barlow e ambra:
   - **tema** (`casa_app/lib/theme.dart`): i neutri «Nordic Roots», muschio, ocra, ruggine e fiordo per gli stati, Schibsted Grotesk, IBM Plex Sans e IBM Plex Mono, chiaro e scuro con gli stessi valori del design;
   - **componenti** (`ui/widgets.dart`): pulsanti, interruttore 38 × 22, carte, etichette con il pallino, schede a pillola, riquadri dei numeri, barra in basso, messaggio scuro con la riga colorata;
   - **Casa**: data e «Ciao, nome» con il pulsante del tema, «Accesi ora» e «Shelly» (al posto del cancello), «Esco di casa» (spegne le luci delle stanze), la casa 3D in una carta, le schede delle stanze, le carte su due colonne; sullo schermo largo la casa a piani tagliati a sinistra;
   - **«Regola»** come la pagina «Luci LED»: numero grande, cursore, scelte rapide; per le tapparelle l'apertura e Alza, Ferma, Abbassa;
   - **Impostazioni** nella barra in basso: Shelly e stanze, tema (automatico, chiaro, scuro), account; **Accesso** nello stesso stile;
   - **il nome del saluto** è nuovo nel server: `utenti.py aggiungi` lo chiede, `utenti.py nome` lo cambia;
   - lasciati fuori, perché casa-server non li comanda: cancello, citofono, TV, Alexa, scena «Sera», automazioni, tonalità della luce; la voce «Scene» della barra.
   - `flutter test` 32 verdi, pytest 17 verdi; provato nel browser contro il server di prova, su telefono e tablet, chiaro e scuro.
9. **Tre bozze nuove per il telefono** (14/12, sera). La casa 3D dentro una carta sul telefono non andava («inguardabile»): canvas Claude Design «Casa sul telefono — tre bozze», https://claude.ai/artifact/B9C9oyhdS6FDm7NHPjwmR7 (slug `52203598-9c10-4d77-9830-a64d053bfaf6`). Tre artboard 390 × 844, interattivi con Play, senza carta attorno alla casa:
   - **A · Orizzonte** (chiaro): la casa a tutta larghezza in alto, che sfuma nella pagina con il prato; sotto «2 luci accese», le schede dei piani e le luci in righe; «Esco di casa» in fondo;
   - **B · Notte** (scuro): la scena a tutto schermo, il numero delle luci accese grande in alto, le stanze in carte che si scorrono sopra il giardino, «Spegni tutto»;
   - **C · Terra** (chiaro, tipografico): in alto una frase che dice cosa è acceso e l'indice delle stanze; in basso la casa appoggiata sul suo giardino, con «Esco di casa» sopra il prato.
   - Usano il design system «Sistem» di questo account (copiato nel canvas, `ds/sistemdesignsystem_a05f7d`: tutto in scala di grigi caldi, i componenti veri: pulsanti, interruttori, schede) e il modulo 3D vero (`/_blob/df5c8bbff448f2f9ac78e0ddc51df0a7`). Accendere una luce illumina la sua finestra; toccare una finestra accesa porta alla stanza.
   - Le inquadrature sono provate in locale con il modulo: in A la casa sta sotto i pulsanti in alto, in B lontana dal numero. Dentro il canvas non le ho viste.
10. **A · Orizzonte nell'app, con le carte** (14/12, sera). Hai scelto la A; poi, con l'esempio dell'app dell'auto, hai chiesto carte di stato e di azione al posto dei soli interruttori, e di togliere le tapparelle, che non sono automatizzate. La Casa sul telefono ora è:
   - in alto «Casa» con la data, il tema e l'ingranaggio di Impostazioni (la barra in basso non c'è più);
   - la casa 3D da fuori a tutta larghezza, senza carta, che sfuma nella pagina con il prato; una finestra accesa apre la scheda del suo piano;
   - due carte di stato, sul fondo sabbia dei numeri di Sistem: **Stato** («Tutto bene», «1 Shelly non risponde», «Il server di casa non risponde») e **Luci accese** (le stanze e «2 / 7» in grande);
   - due carte di azione: **Esco di casa** (spegne tutte le luci delle stanze) ed **Entro in casa**. casa-server non ha scene, quindi le luci di «Entro in casa» si scelgono sul telefono: al primo tocco l'elenco da spuntare, poi un tocco le accende; tenendola premuta, o in Impostazioni («Entro in casa»), si cambia. Resta in `localStorage`, chiave `casa.entro`;
   - **Luci**: le schede dei piani ferme in alto mentre si scorre, e le righe con l'interruttore. La riga di un dimmer apre «Regola», ora solo per la luminosità;
   - le tapparelle non compaiono più nella Casa né in «Regola» (restano nell'elenco delle Shelly in Impostazioni), e la versione di prova non le ha più;
   - sullo schermo largo (≥ 900 punti) la casa a piani tagliati a sinistra e, a destra, le stesse carte e le luci.
   - `flutter analyze` pulito, `flutter test` 40 verdi; provato nel browser con la versione di prova: telefono chiaro e scuro, il foglio di «Entro in casa», le due azioni con i loro messaggi, Impostazioni, il tablet.
11. **La barra in alto dell'iPhone** (14/12, un'altra sessione, finita qui). Per l'app aggiunta alla schermata Home di un iPhone con la Dynamic Island: la striscia dietro l'orologio prende lo sfondo del tema in uso e cambia con il tema; la pagina finisce sopra l'indicatore Home (`viewport-fit=cover` e gli spazi `env(safe-area-inset-*)` passati a Flutter); in `web/index.html` niente più `black-translucent`. Codice in `casa_app/lib/ui/system_bars*.dart`, test in `casa_app/test/system_bars_test.dart`. Provato nel browser: «Automatico» con il telefono scuro e chiaro, il cambio di tema dall'app, 34 punti di indicatore Home simulati (la fine della pagina sale di 34). Su un iPhone vero non è provato.

12. **La casa 3D: piani, strisce LED, zoom e passaggi fluidi** (14/12, notte).
   - **Schede dei piani**: «Tutte» è diventata «Casa», la pagina principale; solo lì ci sono le carte. Terra, Primo e Secondo aprono quel piano nella casa 3D (vista dall'alto, nomi delle stanze) e mostrano solo le sue luci.
   - **Apertura più veloce**: il modulo costruisce la casa dopo che la pagina si è disegnata e la fa comparire in dissolvenza; sugli schermi touch niente MSAA sugli schermi nitidi, al massimo 2x di pixel, ombre a 1024. Sul Raspberry nginx comprime i file dell'app (gzip livello 1): la prima apertura scarica circa 4,4 MB invece di 11.
   - **Strisce LED** (`LED` in `design/casa3d/src/data.js`, dal disegno a mano dell'utente): soggiorno sulla parete sinistra (dimmer «LED sala»), cucina sulla parete di fondo e su quella sinistra (Plus 2PM, «LED cucina 1» e «2»). Un profilo luminoso sotto il soffitto e la luce che scende sulla parete, accesi con la stanza.
   - **Zoom con due dita** sugli schermi touch (`data-zoom="pinch"`); con il mouse la rotella continua a far scorrere la pagina.
   - **Passaggi fluidi** tra «Casa» e i piani: un taglio orizzontale scorre tra il soffitto del piano e il tetto (i piani sopra spariscono dall'alto o ricrescono dal basso, niente comparse di colpo), la telecamera vola lungo un arco in 1,1 s, e dopo il primo fotogramma i materiali dei piani nascosti si preparano in background (`compileAsync`), così il primo passaggio non scatta. Il taglio resta sempre acceso e fermo in alto quando non serve: accenderlo e spegnerlo ricompilerebbe tutti i materiali.

13. **Passaggi che partono da quello che si vede** (15/12, mattina). Al tocco di una scheda l'immagine cambiava subito. Cause: il piano di sopra tornava visibile e la sua ombra cadeva di colpo sul piano guardato (il taglio non toglieva le ombre); il taglio unico, orizzontale per tutta la casa, si portava via subito la cima della scala del piano di sotto; pareti trasparenti, luci e nomi partivano subito verso la vista nuova. Ora:
   - ogni piano ha il suo taglio, più uno per il giardino, e il taglio porta via anche le ombre: un passaggio taglia o ricostruisce solo i piani che cambiano, uno dopo l'altro, e lascia interi gli altri;
   - telecamera, tagli, pareti trasparenti, luci, nomi, contorno della stanza e bordo sfumato vanno insieme dal valore che hanno in quel momento a quello della vista nuova: il primo fotogramma del passaggio è uguale all'ultimo prima del tocco;
   - luci e nomi del piano sotto se ne vanno prima che compaia la soletta di sopra e tornano quando è sparita (la luce la attraverserebbe, i nomi sono disegnati sopra tutto);
   - curva del movimento più dolce (smootherstep, 1,2 s): a metà va a circa metà della velocità di prima;
   - un tocco durante un passaggio non ferma la telecamera: il movimento nuovo prende il posto di quello in corso e ne tiene la velocità.
   - Misura (60 fotogrammi al secondo simulati, quota di pixel che cambia da un fotogramma al successivo): primo fotogramma dopo il tocco 0% in tutti i passaggi, prima fino al 7,5%; il massimo a metà movimento è più basso di circa un terzo. Nella demo a misura di telefono il canvas resta lo stesso al cambio scheda: il lato Flutter non andava cambiato.
14. **Cucina aperta sul soggiorno** (17/12, dalle foto). Il muro tra cucina e soggiorno è stato abbattuto in parte. In `data.js`:
   - **Il muro e la cucina** (misure lette dalle foto, da verificare):
     - il muro diventa un muretto alto 88 cm dalla parete di sinistra fino a x 280, base della penisola, poi un passaggio aperto fino alla parete di destra. Sopra resta una fascia di 30 cm, le aperture di tipo `open`, senza telaio;
     - la cucina (`KITCHEN`, al primo piano): penisola con basi bianche, piano scuro e piano a induzione; in fondo il tavolo in legno, 85 × 146 cm, a filo verso la sala e sporgente in cucina; lavello e pensili sulla parete di sinistra; colonne in noce con il vano a giorno nell'angolo verso le finestre.
   - **Pavimenti e LED:**
     - pavimenti `granite` (graniglia lucida) in sala e `planks` (listoni scuri) in cucina;
     - LED della sala anche sulla fascia sopra l'apertura e sulla parete di destra fino alla scala;
     - in cucina il LED della parete di sinistra è sotto i pensili, bianco freddo (`z`, `wash`, `cold` in `LED`).
   - **Misura dei passaggi, prima e dopo** (stesso metodo del punto 13): primo fotogramma 0% ovunque, stessi fotogrammi fermi e stessa durata, tempi sotto i 5 ms per fotogramma.
     - In tema scuro i massimi sono quasi uguali: Terra → Primo 3,8% prima e 4,1% dopo, il resto identico.
     - In tema chiaro i massimi salgono di circa un quarto (zoom sulla cucina 22% prima, 27% dopo). Non è il movimento: è la graniglia, che scorrendo cambia più pixel del legno.
   - **Da decidere:** il LED sulla parete delle finestre della cucina (dal disegno del 14/12) nelle foto non si vede.
15. **La TV e il riscaldamento** (16 e 17/12, sessione «TV e termostato»). La TV della sala nel Secondo piano, con il telecomando e lo switch che segue la TV vera («Si accende…» finché la TV non conferma); il termostato Finder 1C.91 con la riga nel Primo piano, la carta «Riscaldamento» nella Casa e la sua pagina. Bozze sul canvas «Termostato — la carta nell'app Casa» (https://claude.ai/artifact/WnKh6s5vne1ivMs7qP8SDR): scelte la riga A, la carta 1 e, per gli scenari, la proposta B «Disegnato sulla settimana» (scenari con giorni e ore, che sono il programma della settimana del termostato; «Esco di casa» la mette in pausa).
16. **Scene e automazioni** (17/12). Bozze sul canvas «Scene e automazioni — bozze» (https://claude.ai/artifact/YPoPShcFHuAnVtas9rspzL): tre modi per le scene nella Casa (A tessere, B fila che scorre, C carta) e due per le automazioni (X dentro la scena, Y nella pagina della luce). Scelte la **C · La carta Scene** e la **X**: una scena dice per ogni luce se la lascia, la spegne o la accende (con la luminosità), può accendere o spegnere la TV, e può partire da sola nei giorni scelti a un'ora o al tramonto. Le scene stanno su casa-server (`scene.py`), che le fa partire anche a telefono spento; «Entro in casa» è diventata una scena del server, uguale su tutti i telefoni (la prima volta l'app porta sul server la scelta che il telefono aveva). Nell'app: `lib/ui/scenes.dart`, `lib/state/scenes.dart`; test in `test/scenes_test.dart`.
17. **La TV: scrivere e il puntatore** (18/12). Il testo dell'app non arrivava nella barra del browser della TV: ora casa-server lo manda un tasto per carattere, come una tastiera vera (le maiuscole arrivano minuscole, le lettere accentate senza accento, `: ? ! & _` non arrivano), e la tastiera dell'app cancella con «togli» solo quello che era arrivato. Le frecce e OK si possono tenere premuti: la TV li ripete finché non si lasciano, e così corre il puntatore del browser (il protocollo del telecomando non ha il mouse). Per il puntatore, bozze sul canvas del termostato, pagina «TV · touchpad e puntatore»: A touchpad nel telecomando, B touchpad a tutto schermo, C muovere il telefono. Scelta la **B**: la pagina «Puntatore», aperta da «Touchpad per il puntatore» sotto le frecce, con il touchpad a tutto schermo (il dito diventa frecce a raffiche, il tocco breve è il clic), la velocità Lenta, Media o Veloce che resta sul telefono, e Indietro, Clic e Tastiera (un foglio che si richiude con Invio). Le app restano nella pagina della TV. Nell'app: `lib/ui/tv_pointer_page.dart`; test in `test/tv_pointer_test.dart`.
18. **Errori, riscaldamento e albero di Natale** (26/12).
   - **Gli errori veri.** casa-server li raccoglie tutti in un file (`errori.py`) e li manda all'app con la frase e il rimedio; l'app li legge in `lib/errors.dart`. La carta «Stato» guarda tutta la casa, la riga di una luce dice la causa in due parole («Vuole la password», «Troppo carico») e la sua pagina la frase intera. La grafica non cambia: solo i testi, e in rosso la riga di una luce guasta.
   - **La carta «Riscaldamento»** si tocca dappertutto, non solo sull'icona.
   - **Un interruttore per ogni scenario** nella pagina «Riscaldamento», anche per «Fuori casa»: è quello delle luci, nella stessa posizione. Spento, lo scenario resta nell'elenco più tenue ed esce dalla settimana disegnata.
   - **L'albero di Natale** nella casa 3D, dalla foto dell'albero vero: `casa3d/src/tree.js`, senza file da fuori (aghi, legno e stelline sono disegnati). Cassetta di legno a mosaico con gli angoli d'acciaio, 58 × 58 × 48 cm; abete alto 2,25 m con la cassetta, rami all'insù; 171 lucine calde, palline blu, bianche con le stelle, oro, argento, verdi e nere, fiocchi oro e in cima quello bordeaux. Sta tra il fianco dei primi gradini e la parete attrezzata (`TREE` in `data.js`).
     - Per casa-server è un posto a sé, `albero`: nel modello c'è finché una luce è assegnata a lui (`data-rooms`), e le lucine seguono quella Shelly (`data-lit="albero:1"`). Finite le feste basta togliere l'assegnazione.
     - Accendendolo la casa va da lui (`data-view="room" data-room="albero"`), dal suo lato; poi torna al piano com'era. Da fuori, con solo l'albero acceso, le finestre del soggiorno si vedono appena accese.
     - Il pavimento lucido non specchia più le lampade come una palla di luce: resta solo il chiarore.
   - **La graniglia della sala, uguale per pavimento e scala** (dalla stessa foto, e da quello che hai detto): pietra rossa e nera a grani di circa un centimetro, disegnata una volta sola (`granite` in `embed.js`).
     - La scala del primo piano ha lastre che sporgono di 3 cm, alzate della stessa pietra e fianchi chiari (`stone` in `STAIRS`, `data.js`). Il filo della lastra è più chiaro e l'alzata più scura, se no i gradini si confondono. La scala dal piano terra resta com'era: nella foto non si vede.
     - Con la sala accesa la pietra si schiarisce così com'è, pavimento e gradini insieme: prima il pavimento diventava arancione. Misurati di sera vicino alla scala: pavimento 84,41,31, gradini 92,42,31.
     - Da lontano i grani si fondono (mipmap ammorbidite), così la casa in movimento non sfarfalla: quota di pixel che cambia tra due fotogrammi, al massimo 8,8% di giorno (prima 10,1%) e 6,0% di sera (come prima). Primo fotogramma 0%, tempo di costruzione uguale (125 ms, prima 129).
     - Bozza sul canvas della casa 3D, pagina «Albero di Natale» (https://claude.ai/artifact/PsZB2Jb8G63oAfYAczeeJX). Le inquadrature di prima sono rimaste identiche (confronto delle posizioni della telecamera, prima e dopo).
19. **Per quanto si può ancora scaldare, «Led Cucina», touchpad** (26/12). Bozze sul canvas del termostato, pagina «Gas · il tempo che resta» (https://claude.ai/artifact/WnKh6s5vne1ivMs7qP8SDR#page-tempo): costruita la A.
   - **La carta «Riscaldamento» in Casa** dice per quanto si può ancora accendere oggi, e sotto quanto resta nel mese e fino a fine contratto. Oltre la parte di oggi, in ambra e di quanto. Il conto lo fa casa-server (`gas.py`): quello che manca alla soglia, diviso fra tutti i giorni secondo il freddo previsto.
   - **La carta «Gas»** sta nel Primo piano, sotto il termostato. La sua pagina comincia dal tempo che resta (oggi, settimana, mese, in tutto) e dai prossimi sette giorni con i gradi fuori.
   - **La prova con gli Smc.** A ogni scenario si danno gli Smc al mese, scrivendoli o con il cursore: sotto, quanta caldaia al giorno fanno; sopra, il totale contro il massimo per stare nel contratto e dove si arriva a fine anno. Prende il posto dell'elenco dei costi.
   - **Un «Led Cucina» solo:** le due uscite della stessa Shelly si uniscono sul server (`"con"` in `devices.json`), l'app vede un interruttore.
   - **L'avvio senza la scritta «Casa»:** resta la casa con la finestra che si accende, al centro, e dura 0,4 secondi in meno.
   - **Il touchpad della TV** manda di quanto si è spostato il dito, non più raffiche di frecce: il server tiene premuta la freccia finché il puntatore non ha fatto quella strada (`puntatore.py`). Provato con un dito simulato e una TV finta: la freccia parte dopo 17–50 millesimi di secondo.

20. **Il riscaldamento nelle scene e gli avvisi sul telefono** (27/12). Bozze sul canvas «Scene e automazioni — bozze», pagine «Riscaldamento nella scena» e «Avvisi sul telefono» (https://claude.ai/artifact/YPoPShcFHuAnVtas9rspzL): costruite le due A.
   - **Nel foglio della scena** il riscaldamento è una riga come le luci: non lo tocca, spento o i gradi, con la temperatura e l'ora in cui riprende la settimana. L'ora di fine c'è sempre, se non la si toglie: senza, la settimana resterebbe ferma. Per la luna e il letto propone 17° fino alle 7.
   - **Impostazioni → Avvisi:** l'interruttore per questo telefono, quattro gruppi (termostato, gas di oggi, luci, Raspberry) e un avviso di prova. Toccando un avviso si apre la pagina di cui parla.
   - Chi riceve gli avvisi ad app chiusa è `web/avvisi/sw.js`. Sta in una cartella sua perché Flutter, a ogni avvio, toglie i service worker della pagina.
   - Il messaggio ha il formato che gli iPhone recenti mostrano da soli («Declarative Web Push»); gli altri lo passano al service worker.

21. **Le Impostazioni per categorie** (27/12, sera). Tutte le voci stavano in una pagina sola, lunga. Bozze sul canvas «Impostazioni — bozze» (https://claude.ai/artifact/NaAaAHjt4eHZrLU54qUeae), tre modi: elenco, tessere, schede; costruita la A.
   - **L'elenco** sta in uno schermo: l'account in cima, «Casa» (Luci e stanze, Entro in casa), «Questo telefono» (Avvisi, Aspetto). Ogni voce dice com'è messa e apre la sua pagina, che entra da destra. In fondo se il server risponde e di quando è l'app.
   - **Luci e stanze:** prima c'era una carta per Shelly, intitolata con il codice («SNSW-102P16EU»), perché le Shelly di casa non hanno un nome loro. Ora si leggono i nomi delle luci, piano per piano; quella che non va è in cima, con da quando e che cosa fare; codici e indirizzi stanno in «Dati tecnici». Un'uscita libera sta sotto «Senza stanza», senza allarmi.
   - **Entro in casa** ha la stessa pagina dalle Impostazioni e dalla sua tessera nella Casa (`arrival.dart`); il foglio delle scene non se ne occupa più.
   - **Aspetto:** il tema si sceglie guardandolo.
   - Sullo schermo largo l'elenco resta a sinistra e la pagina si apre accanto.

## File

| File | Cos'è |
|---|---|
| `canvas/project/canvas.json` | Indice del canvas: 6 schermate, uguale a quello pubblicato. |
| `canvas/project/*.dc.html` | Le schermate, identiche a quelle pubblicate (`Main` = Casa, `Stanza`, `Shelly`, `ShellyStanza`, `Accesso`, `Tablet`). Se le modifichi nel canvas a mano, queste copie restano indietro. |
| `casa3d/src/embed.js` | Sorgente del modulo 3D. |
| `casa3d/src/tree.js` | L'albero di Natale (punto 18). |
| `casa3d/src/data.js`, `casa3d/src/parete.json` | Le misure della casa e la parete attrezzata. Nati l'11/12/2026 come copia del primo modello, che dal 28/12/2026 non è più in questo repository: ora si modificano qui. |
| `casa3d/dist/casa3d.js` | Il modulo compilato, three.js r187 compreso (664 KB). Copiato uguale in `casa_app/web/casa3d.js`. |
| `casa3d/dist/test.html` | Pagina di prova con cinque viste diverse e alcuni pulsanti. |
| `casa3d/dist/vista.html` | Una sola casa a tutta pagina, con gli attributi presi dall'indirizzo: `vista.html?view=floor&floor=1&lit=soggiorno:1`. Comoda per guardare i dettagli. |
| `casa3d/plastico/` | Il sorgente e il modulo compilato della versione «plastico bianco», prima della resa realistica. |
| `casa3d/package.json`, `casa3d/pnpm-lock.yaml` | Dipendenze: three 0.187, esbuild 0.28. |
| `../.claude/launch.json` | Nuovo: configurazione «casa3d-prova», serve `design/casa3d/dist` sulla porta 8765. |

## Come si usa il modulo

```html
<script src="casa3d.js"></script>
<canvas data-casa3d="1" data-view="floor" data-floor="1" data-lit="soggiorno:1,camera-retro:0.6"
        style="display:block;width:100%;height:320px"></canvas>
```

| Attributo | Valori |
|---|---|
| `data-view` | `out` (esterno), `all` (tutta la casa), `floor` (un piano), `room` (una stanza) |
| `data-floor` | `0`, `1`, `2` per la vista `floor` |
| `data-room` | id della stanza per la vista `room` (gli stessi di casa-server: `cucina`, `camera-retro`…) |
| `data-select` | stanza da contornare senza spostare la telecamera; vuoto: nessuna |
| `data-lit` | stanze accese e quanto: `soggiorno:1,camera-retro:0.6` |
| `data-dark` | `true` per il tema sera |
| `data-bg` | colore di fondo della pagina, così la casa ci si appoggia senza bordo |
| `data-fit` | distanza della telecamera: `1` come nel modello, sotto 1 più vicina (nell'app: 0,92 da fuori e per un piano) |
| `data-labels`, `data-controls`, `data-zoom` | `false` per togliere nomi, rotazione o zoom con la rotella |
| `data-rooms` | stanze che possono accendersi, preparate subito: `autorimessa,cucina,soggiorno,camera-retro`; con `albero` c'è anche l'albero di Natale |

Al tocco su una stanza il clic porta `event.casaRoom`, il canvas riceve `data-pick` e parte l'evento `casa3d:pick` con `detail.room`. Basta cambiare gli attributi e il modello si aggiorna da solo.

## Come ricompilare e provare

```powershell
cd design\casa3d
pnpm install
.\node_modules\.bin\esbuild src/embed.js --bundle --minify --format=iife --target=es2020 --legal-comments=none "--banner:js=/*! Casa 3D - three.js r187, MIT License, Copyright 2010-2026 three.js authors */" --outfile=dist/casa3d.js
```

Per la prova: in Claude Code avvia «casa3d-prova» e apri `test.html`, oppure `python -m http.server 8765 --directory dist`. Aperta direttamente come file, la pagina non esegue gli script.

Dopo una ricompilazione, `casa3d.js` va ricaricato sul canvas: cambia l'indirizzo `/_blob/…`, che sta nel `<head>` di tutte e sei le schermate.

## Da fare

- [x] Pubblicare `canvas/project/canvas.json` sul canvas.
- [x] **Casa** (`Main.dc.html`, telefono 390 × 844, interattiva).
- [x] **Stanza** (`Stanza.dc.html`): Casa aperta sulla Camera sul retro, dimmer al 60%.
- [x] **Shelly e stanze** (`Shelly.dc.html`) e, in più, **Scegli la stanza di una luce** (`ShellyStanza.dc.html`).
- [x] **Accesso** (`Accesso.dc.html`).
- [x] **Tablet a muro, di sera** (`Tablet.dc.html`, pagina 1280 × 800).
- [x] Rendere la casa più naturale e meno pixelata (punto 6).
- [ ] Aprire il canvas e guardare che il modello 3D compaia in tutte le schermate, con la resa nuova, e che il tocco su una stanza funzioni con Play.
- [x] Portare il modulo nell'app Flutter (web) e collegarlo alle luci: fatto in `casa_app`, provato nel browser con la versione di prova il 14/12 (punto 7).
- [ ] Se serve il canvas allineato all'app: caricare il `casa3d.js` nuovo sul canvas e cambiare il `/_blob/…` nelle sei schermate.
- [ ] Nell'Accesso del canvas la frase dice ancora «Entra con l'account FitAI…». Dal 14/12 l'app usa gli account del Raspberry e dice «Entra con il tuo account di casa…».
- [ ] Il canvas «App Casa con la casa 3D» mostra ancora la grafica di prima (grafite, Barlow, ambra): dal 14/12 l'app segue la proposta 6 «Sistem» (punto 8) e, sul telefono, la bozza A con le carte (punto 10).
- [x] Scene («Sera») e automazioni sul server, con «Entro in casa» uguale su tutti i telefoni (punto 16).
- [ ] Quando casa-server li saprà comandare: cancello e tonalità della luce, come nella proposta 6.
- [x] Scegliere una delle tre bozze del punto 9: scelta la A, nell'app con le carte (punto 10).
- [ ] Provare l'app con le Shelly vere, dopo averla copiata sul Raspberry (README, «Aggiornare»).
- [ ] Confermare con l'utente le pareti delle strisce LED (soggiorno: sinistra; cucina: fondo e sinistra): vengono da un disegno a mano.
- [ ] Sull'iPhone vero, dopo aver tolto e rimesso l'app nella schermata Home: la striscia dietro l'orologio ha il colore del tema e cambia con il tema; la fine della Casa resta sopra l'indicatore Home (punto 11).

### Dati di esempio previsti

| Stanza | Luce | Stato |
|---|---|---|
| Autorimessa | Luce garage | spenta |
| Cucina | Tapparella | ferma al 50% |
| Soggiorno | Lampadario | spento |
| Soggiorno | Faretti | accesi, 42 W |
| Camera sul retro | Lampada (dimmer) | accesa al 60% |

In più, la Shelly del Portico non risponde.

### Colori e caratteri

Dal 14/12 l'app usa quelli della proposta 6 «Sistem» (punto 8, `casa_app/lib/theme.dart`). Questi sotto sono quelli del canvas.

| | Chiaro | Sera |
|---|---|---|
| Fondo | `#f6f4f0` | `#131517` |
| Carte | `#ffffff` | `#1c1f22` |
| Testo | `#1b1d20` | `#ecebe7` |
| Testo secondario | `#5b6066` | `#a4a7ac` |
| Linee | `#e3ded5` | `#2b2e32` |
| Ambra (luce accesa) | `#e3a13b`, testo `#8a5a12` | `#f0b453`, testo `#f2c26b` |

Carattere: Barlow 400, 500, 600 e 700, lo stesso del modello 3D.

## Note

- Dal 14/12 SmartHome ha un repository git suo, su GitHub: https://github.com/CristiPerciun/SmartHome (privato, ramo `main`). Restano fuori `backup/`, le dipendenze e `design/claude-skills.tgz` (vedi `.gitignore`).
- Dal 14/12 l'accesso non usa più Firebase: gli account stanno sul Raspberry, in `casa-server/data/casa.db`, e si gestiscono con `utenti.py` (README, «Account»). Le schermate non cambiano, solo la frase dell'Accesso e, a sessione chiusa, la pagina «Accesso scaduto» con «Entra di nuovo».
- La cartella temporanea dove ho lavorato può essere cancellata, qui c'è tutto. Fa eccezione `node_modules`: si rifà con `pnpm install`.
