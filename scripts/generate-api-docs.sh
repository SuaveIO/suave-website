#!/usr/bin/env bash
# Generate the Suave API reference into content/reference using fsdocs, from a
# Suave checkout (its source and XML docs):
#   scripts/generate-api-docs.sh ../suave
#   SUAVE_SRC=../suave scripts/generate-api-docs.sh
# "Source on GitHub" links point at the checkout's tag when it is on one (a
# release), else at SUAVE_REF (default master).
# Absolute project paths are required (Ionide ProjInfo URI resolution).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SUAVE_SRC="${1:-${SUAVE_SRC:-}}"
[[ -n "$SUAVE_SRC" && -f "$SUAVE_SRC/src/Suave/Suave.fsproj" ]] || {
  echo "usage: scripts/generate-api-docs.sh <path to a Suave checkout>" >&2; exit 1; }
SUAVE_SRC="$(cd "$SUAVE_SRC" && pwd)"
SUAVE_REF="$(git -C "$SUAVE_SRC" describe --tags --exact-match 2>/dev/null || echo "${SUAVE_REF:-master}")"
cd "$ROOT"

dotnet tool restore

echo "Building libraries (Release) in $SUAVE_SRC ..."
(cd "$SUAVE_SRC" && dotnet tool restore && dotnet paket restore)
dotnet build -c Release "$SUAVE_SRC/src/Suave/Suave.fsproj"
dotnet build -c Release "$SUAVE_SRC/src/Suave.Json/Suave.Json.fsproj"
dotnet build -c Release "$SUAVE_SRC/src/Suave.DotLiquid/Suave.DotLiquid.fsproj"

OUT_TMP="$ROOT/tmp/fsdocs-out"
DEST="$ROOT/content/reference"
rm -rf "$OUT_TMP"
mkdir -p "$OUT_TMP"

# fsdocs names the collection (shown in page titles) after the folder it runs
# in, so it runs in one named suave, whatever the checkout is called.
echo "Running fsdocs (source links at $SUAVE_REF)..."
mkdir -p "$ROOT/tmp/suave"
cd "$ROOT/tmp/suave"
dotnet fsdocs build \
  --input "$ROOT/docs-api" \
  --output "$OUT_TMP" \
  --projects \
    "$SUAVE_SRC/src/Suave/Suave.fsproj" \
    "$SUAVE_SRC/src/Suave.Json/Suave.Json.fsproj" \
    "$SUAVE_SRC/src/Suave.DotLiquid/Suave.DotLiquid.fsproj" \
  --parameters root /reference/ \
  --sourcefolder "$SUAVE_SRC" \
  --sourcerepo "https://github.com/SuaveIO/suave/tree/$SUAVE_REF" \
  --properties Configuration=Release
cd "$ROOT"

echo "Installing into $DEST ..."
rm -rf "$DEST"
mkdir -p "$DEST"
# API HTML lives under output/reference/
cp -R "$OUT_TMP/reference/." "$DEST/"
# Tips / search assets
if [[ -d "$OUT_TMP/content" ]]; then
  cp -R "$OUT_TMP/content" "$DEST/content"
fi

# fsdocs emits links as {root}reference/...; with root=/reference/ that becomes
# /reference/reference/... — rewrite after flattening into content/reference.
find "$DEST" -type f \( -name '*.html' -o -name '*.js' -o -name '*.json' \) -print0 \
  | xargs -0 perl -pi -e 's#/reference/reference/#/reference/#g'

# Keep tips.js for member tooltips; drop the stock layout CSS (incompatible with our chrome).
if [[ -d "$DEST/content" ]]; then
  find "$DEST/content" -maxdepth 1 -type f \( -name 'fsdocs-default.css' -o -name 'fsdocs-generated.css' -o -name 'fsdocs-theme*.css' -o -name 'fsdocs-tips.css' \) -delete
fi

# Drop fsdocs extras that must not ship with the site
rm -f "$DEST/Dockerfile" "$DEST/NuGet.config" 2>/dev/null || true
rm -f "$OUT_TMP/Dockerfile" "$OUT_TMP/NuGet.config" 2>/dev/null || true

# Each page's canonical address and og:url (fsdocs has no variable for a page's own URL).
find "$DEST" -type f -name '*.html' -print0 | while IFS= read -r -d '' f; do
  rel="${f#"$DEST"/}"
  [[ "$rel" == "index.html" ]] && rel=""
  url="https://suave.io/reference/$rel"
  URL="$url" perl -0pi -e 's#</head>#  <link rel="canonical" href="$ENV{URL}">\n  <meta property="og:url" content="$ENV{URL}">\n</head>#' "$f"
done

"$ROOT/scripts/generate-sitemap.sh"

echo "API docs ready at content/reference ($(find "$DEST" -name '*.html' | wc -l | tr -d ' ') HTML files)."
