# Icona dell'app Casa

Il 15 dicembre 2026 è stata scelta la proposta A, «Finestra accesa»: la casa color inchiostro con la finestra accesa, sul fondo crema dell'app. Riprende l'icona di prima (la casa bianca con la finestra gialla su fondo blu) con i colori di Sistem (`casa_app/lib/theme.dart`).

## File

- `gen_icons.py`: le quattro proposte (A Finestra accesa, B Tre piani, C Interruttore, D Striscia LED) come SVG 1024×1024 a tutta superficie. Il secondo argomento è la scala del disegno: 1.1 per iOS, 0.9 per le icone maskable di Android.
- `svg/`: le quattro proposte, come nel canvas.
- `make_png.sh`: rigenera le immagini dell'app da una proposta, di base la A: `sh design/icona/make_png.sh`. Scrive in `casa_app/web` le icone `icons/Icon-192.png` e `icons/Icon-512.png` a tutta superficie (iOS arrotonda gli angoli da sé), le maskable `icons/Icon-maskable-192.png` e `icons/Icon-maskable-512.png` con il disegno dentro il cerchio sicuro di Android, e `favicon.png`. Serve Windows con Edge e Python con Pillow.

## L'animazione d'avvio

La casa della A è anche quella dell'animazione d'avvio in `casa_app/web/index.html`: se l'icona cambia, va cambiata anche lì.

## Origine

- Le quattro proposte sul canvas: https://claude.ai/artifact/JxWYvzEqDuH3xkEwswdgoG
- L'animazione d'avvio, in Claude Motion: https://claude.ai/artifact/8Gvyf48fcTkV3d4rmXCFiJ
