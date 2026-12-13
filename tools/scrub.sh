#!/bin/sh
# Fails if any line of a private deny list (one word per line, matched as a whole word, kept OUTSIDE this repo) appears in
# the repo, or if a file holds a home path, an email address, or PNG text metadata.
# Usage: tools/scrub.sh <denylist>
deny="${1:?usage: tools/scrub.sh <denylist>}"
cd "$(dirname "$0")/.." || exit 2
bad=0
while IFS= read -r w; do
  [ -z "$w" ] && continue
  hits=$(grep -rIilwF --exclude-dir=.git -e "$w" .)
  [ -n "$hits" ] && { echo "FOUND \"$w\" in:"; echo "$hits"; bad=1; }
done < "$deny"
if grep -rInE --exclude-dir=.git --exclude=scrub.sh -e '/Users/|/home/[a-z]|[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\.[a-z]{2,}' .; then bad=1; fi
for f in $(find . -name '*.png' -not -path './.git/*'); do
  if strings "$f" | grep -qE 'tEXt|iTXt|/Users/'; then echo "PNG metadata: $f"; bad=1; fi
done
if [ $bad = 0 ]; then echo "scrub: clean"; else echo "scrub: FAILED"; exit 1; fi
