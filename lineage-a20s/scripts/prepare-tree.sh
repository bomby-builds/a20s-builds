#!/bin/bash
# Prepare LineageOS 24.0 tree for A20s full ROM build.
# Env: WORK, REPO_ROOT (org a20s-builds checkout containing
# vendor-build/ + lineage-a20s/), BLOB_VENDOR_IMG_URL (optional),
# KERNEL_REPO_URL, KERNEL_BRANCH
set -euxo pipefail
WORK="${WORK:-$HOME/lineage}"
REPO_ROOT="${REPO_ROOT:-$GITHUB_WORKSPACE}"
KERNEL_REPO_URL="${KERNEL_REPO_URL:-https://github.com/bomby-builds/android_kernel_samsung_a20s}"
KERNEL_BRANCH="${KERNEL_BRANCH:-a20s-infinityx-4.9}"
mkdir -p "$WORK" && cd "$WORK"
df -h .; free -h; nproc

if ! command -v repo >/dev/null; then
  mkdir -p "$HOME/bin"
  curl -s https://storage.googleapis.com/git-repo-downloads/repo > "$HOME/bin/repo"
  chmod a+x "$HOME/bin/repo"
  export PATH="$HOME/bin:$PATH"
fi
git config --global user.email "bomby@muse.ai"
git config --global user.name "bomby-muse"
# Authenticated googlesource avoids anonymous 429 quota
if [ -n "${GITCOOKIES:-}" ]; then
  printf '%s\n' "$GITCOOKIES" > "$HOME/.gitcookies"; chmod 600 "$HOME/.gitcookies"
  git config --global http.cookiefile "$HOME/.gitcookies"
fi
# Authenticated GitHub fetches avoid 429 rate limit on repo sync
if [ -n "${GH_TOKEN:-}" ]; then
  git config --global url."https://x-access-token:${GH_TOKEN}@github.com/".insteadOf "https://github.com/"
fi

repo init --depth=1 --no-repo-verify --git-lfs \
  -u https://github.com/LineageOS/android.git \
  -b lineage-24.0 \
  -g default,msm8953,-mips,-darwin,-notdefault,-cts,-vts
mkdir -p .repo/local_manifests
cp "$REPO_ROOT/lineage-a20s/local-manifests/a20s-lineage.xml" \
   .repo/local_manifests/a20s-lineage.xml
for attempt in 1 2 3; do
  repo sync -c --no-clone-bundle --no-tags --optimized-fetch --prune \
    --force-sync -j4 && break
  echo "repo sync attempt $attempt failed (429?), retry in 60s"
  sleep 60
done
df -h .; du -sh . || true

# Sanity: LineageOS common config path
test -f vendor/lineage/config/common_full_phone.mk || {
  echo "ERROR: vendor/lineage/config/common_full_phone.mk missing - manifest changed?"
  ls vendor/ || true; exit 1; }
# VNDK/sepolicy patch applied after device inject below.
