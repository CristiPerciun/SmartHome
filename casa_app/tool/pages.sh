#!/bin/sh
# Rifà docs/, la cartella che GitHub Pages pubblica (Settings → Pages: «main», «/docs»), con l'app di adesso:
#   sh casa_app/tool/pages.sh https://<il-tuo-dominio>/casa/api/
# Va fatto dopo ogni modifica dell'app, prima del push: se no online resta la versione di prima.
# Compila in casa_app/build/pages e poi copia in docs/, tenendo docs/.nojekyll. Lascia fuori i .symbols e
# .last_build_id, che servono solo al debug. Non compilare con -o ../docs: Flutter svuota la cartella.
set -e
api=${1:?"serve l'indirizzo di casa-server, per esempio https://<il-tuo-dominio>/casa/api/"}
cd "$(dirname "$0")/.."
versione=$(date +%Y%m%d-%H%M%S) # si legge anche in fondo a Impostazioni
MSYS_NO_PATHCONV=1 flutter build web --release --base-href /SmartHome/ --dart-define=CASA_API="$api" --dart-define=CASA_VERSIONE="$versione" -o build/pages
# la versione nella pagina: un'app lasciata aperta la confronta e si ricarica da sola (web/index.html)
sed -i "s/name=\"casa-versione\" content=\"prova\"/name=\"casa-versione\" content=\"$versione\"/" build/pages/index.html
grep -q 'content="prova"' build/pages/index.html && { echo "la versione non è entrata in index.html"; exit 1; }
cd ..
test -f docs/.nojekyll || touch docs/.nojekyll
find docs -mindepth 1 -maxdepth 1 ! -name .nojekyll -exec rm -rf {} +
cp -r casa_app/build/pages/. docs/
find docs -name '*.symbols' -delete
rm -f docs/.last_build_id
echo "docs/ rifatta: ora commit e push"
