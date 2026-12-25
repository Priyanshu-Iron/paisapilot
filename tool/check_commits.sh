#!/bin/sh
# Fails if a commit after the baseline has another author or committer, or a co-author line.
# Commits up to the baseline are left alone. Pass a revision to check something other than HEAD.
set -eu
export LC_ALL=C
cd "$(dirname "$0")/.."

baseline=d50c10d5127e4e79da7607b779a59aa5af2bf2ec
owner='Priyanshu kumar Singh <81368657+Priyanshu-Iron@users.noreply.github.com>'
head=$(git rev-parse --verify "${1:-HEAD}^{commit}")

if ! git merge-base --is-ancestor "$baseline" "$head"; then
  echo "Can't check $head: the baseline $baseline is missing or isn't part of its history." >&2
  echo "In a shallow clone, run 'git fetch --unshallow' first." >&2
  exit 1
fi

commits=$(git rev-list "$baseline..$head")
checked=0
failed=0
for commit in $commits; do
  checked=$((checked + 1))
  author=$(git show -s --no-show-signature --format='%an <%ae>' "$commit")
  committer=$(git show -s --no-show-signature --format='%cn <%ce>' "$commit")
  message=$(git show -s --no-show-signature --format='%B' "$commit")

  if [ "$author" != "$owner" ]; then
    echo "$commit: author is $author" >&2
    failed=1
  fi
  if [ "$committer" != "$owner" ]; then
    echo "$commit: committer is $committer" >&2
    failed=1
  fi
  if printf '%s\n' "$message" |
    grep -Eiq '^[[:space:]]*co-?author(s|ed)?(-by)?[[:space:]]*:'; then
    echo "$commit: message has a co-author line" >&2
    failed=1
  fi
done

echo "Checked $checked commit(s) after the baseline."
exit "$failed"
