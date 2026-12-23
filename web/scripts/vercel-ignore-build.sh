#!/usr/bin/env bash
# Ignored Build Step for the web project: decides whether a Git-triggered
# deployment needs to build at all.
#
# Exit-code contract (the reverse of most CI tools): exit 0 skips the build,
# exit 1 builds. Every uncertain case builds, so a failure here can waste a
# build but can never silently drop a deploy.
#
# This runs inside the project's Root Directory (web/), so the pathspec that
# means "the web app" is `-- .`, never `./web`.
#
# Base commit selection:
#   1. VERCEL_GIT_PREVIOUS_SHA is the last successful deployment of this
#      branch. It is only exposed when an Ignored Build Step is configured,
#      and it is empty on a branch's first deployment. If it names the
#      current commit, this is a redeploy of the same code and must build.
#      If it is set but absent from the clone — Vercel clones shallow
#      (--depth=10), so the base drifts out of reach after enough skipped
#      builds — build once, which resets the base for the next deployment.
#   2. With no previous deployment, fall back to HEAD^. On a stacked branch
#      HEAD^ is the parent branch's tip, so the diff is this branch's own
#      tip commit. A multi-commit branch whose web change sits in an
#      earlier commit can be skipped by this fallback; the
#      VERCEL_GIT_PREVIOUS_SHA path covers every later push.
#   3. No usable base: build.

set -u

build() {
  echo "vercel-ignore-build: $1 — building"
  exit 1
}

head_sha="$(git rev-parse HEAD 2>/dev/null)" || build "cannot resolve HEAD"
previous_sha="${VERCEL_GIT_PREVIOUS_SHA:-}"

if [ -n "$previous_sha" ]; then
  if [ "$previous_sha" = "$head_sha" ]; then
    build "previous deployment is this commit ($head_sha)"
  fi
  if git cat-file -e "$previous_sha^{commit}" 2>/dev/null; then
    base="$previous_sha"
    base_source="VERCEL_GIT_PREVIOUS_SHA"
  else
    build "previous deployment $previous_sha is not in this clone"
  fi
elif git rev-parse --verify --quiet 'HEAD^' >/dev/null 2>&1; then
  base="$(git rev-parse 'HEAD^')"
  base_source="HEAD^ (no previous deployment)"
else
  build "no previous deployment and no parent commit"
fi

echo "vercel-ignore-build: diffing $base ($base_source) against $head_sha"

git diff --quiet "$base" HEAD -- .
diff_status=$?

case "$diff_status" in
  0)
    echo "vercel-ignore-build: no web changes since $base — skipping build"
    exit 0
    ;;
  1)
    echo "vercel-ignore-build: web changed since $base — building"
    exit 1
    ;;
  *)
    build "git diff failed with exit $diff_status"
    ;;
esac
