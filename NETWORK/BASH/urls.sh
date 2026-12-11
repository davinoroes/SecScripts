#!/bin/bash
#
# extract_js_urls.sh
# Uso: ./extract_js_urls.sh https://alvo.com
#
# Busca a página informada, encontra todos os arquivos .js referenciados
# (mesma origem ou externos), baixa cada um e extrai URLs presentes no
# conteúdo. Saída: somente as URLs encontradas (uma por linha, sem duplicatas).

set -euo pipefail

if [ $# -lt 1 ]; then
    echo "Uso: $0 <url-alvo>" >&2
    exit 1
fi

TARGET_URL="$1"
UA="Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36"
TMPDIR=$(mktemp -d)
trap 'rm -rf "$TMPDIR"' EXIT

# Extrai esquema://host (base) da URL alvo, para resolver caminhos relativos
BASE=$(echo "$TARGET_URL" | grep -oE '^[a-zA-Z]+://[^/]+')

# 1. Baixa o HTML da página alvo
HTML_FILE="$TMPDIR/page.html"
curl -s -k -L -A "$UA" "$TARGET_URL" -o "$HTML_FILE" || {
    echo "Erro ao baixar $TARGET_URL" >&2
    exit 1
}

# 2. Extrai referências a arquivos .js (src="...js", href="...js", ou strings soltas terminando em .js)
JS_LIST="$TMPDIR/js_list.txt"
grep -oE '(src|href)=["'"'"'][^"'"'"']+\.js[^"'"'"']*["'"'"']' "$HTML_FILE" \
    | sed -E 's/^(src|href)=["'"'"']//; s/["'"'"']$//' \
    > "$JS_LIST" || true

# Também captura .js soltos em qualquer lugar do HTML (ex: dentro de JS inline)
grep -oE '["'"'"'\(]([^"'"'"'\(\)]+\.js)(\?[^"'"'"'\)]*)?["'"'"'\)]' "$HTML_FILE" \
    | sed -E 's/^["'"'"'\(]//; s/["'"'"'\)]$//' \
    >> "$JS_LIST" || true

sort -u -o "$JS_LIST" "$JS_LIST"

# 3. Normaliza cada caminho de JS para URL absoluta
RESOLVED_JS="$TMPDIR/resolved_js.txt"
> "$RESOLVED_JS"
while IFS= read -r js; do
    [ -z "$js" ] && continue
    case "$js" in
        http://*|https://*)
            echo "$js" >> "$RESOLVED_JS"
            ;;
        //*)
            SCHEME=$(echo "$BASE" | grep -oE '^[a-zA-Z]+')
            echo "${SCHEME}:${js}" >> "$RESOLVED_JS"
            ;;
        /*)
            echo "${BASE}${js}" >> "$RESOLVED_JS"
            ;;
        *)
            echo "${BASE}/${js}" >> "$RESOLVED_JS"
            ;;
    esac
done < "$JS_LIST"

sort -u -o "$RESOLVED_JS" "$RESOLVED_JS"

# 4. Baixa cada arquivo .js e extrai URLs de dentro deles
OUTPUT="$TMPDIR/urls_found.txt"
> "$OUTPUT"

while IFS= read -r jsurl; do
    [ -z "$jsurl" ] && continue
    JS_CONTENT="$TMPDIR/$(echo "$jsurl" | md5sum | cut -d' ' -f1).js"
    curl -s -k -L -A "$UA" "$jsurl" -o "$JS_CONTENT" 2>/dev/null || continue

    # Extrai URLs completas (http/https)
    grep -oE 'https?://[a-zA-Z0-9./?=_%:&#-]+[a-zA-Z0-9/]' "$JS_CONTENT" >> "$OUTPUT" || true

    # Extrai caminhos relativos entre aspas que parecem endpoints (ex: "/api/user")
    grep -oE '["'"'"'](/[a-zA-Z0-9_/.\?=&%-]+)["'"'"']' "$JS_CONTENT" \
        | sed -E 's/^["'"'"']//; s/["'"'"']$//' >> "$OUTPUT" || true
done < "$RESOLVED_JS"

# 5. Ordena, remove duplicatas e imprime somente as URLs
sort -u "$OUTPUT"
