#!/bin/bash
# Compare the helper going into the APK with the one riders can already have.
set -euo pipefail
cd "$(dirname "$0")/.."

gradle=android/helper/build.gradle.kts
inputs=(android/helper android/helper-contract android/island assets/fonts
        ':!android/helper/src/test' ':!android/helper/src/androidTest')
version_code() {
  sed -nE 's/^[[:space:]]*versionCode = ([0-9]+)[[:space:]]*$/\1/p'
}
current=$(version_code < "$gradle")
[[ "$current" =~ ^[0-9]+$ ]] || { echo "Cannot read the helper versionCode in $gradle" >&2; exit 1; }

check_release() {
  local tag="$1" previous changed
  # Releases before the helper was introduced have no installed version.
  if [[ -z "$(git ls-tree "$tag" -- "$gradle")" ]]; then return; fi
  previous=$(git show "$tag:$gradle" | version_code)
  [[ "$previous" =~ ^[0-9]+$ ]] || { echo "Cannot read the helper versionCode in $tag" >&2; exit 1; }
  if ((current > previous)); then return; fi
  changed=$(git diff --name-only "$tag" -- "${inputs[@]}")
  local added
  added=$(git ls-files --others --exclude-standard -- "${inputs[@]}")
  if ((current < previous)) || [[ -n "$changed$added" ]]; then
    echo "OpenDash Helper changed since $tag (versionCode $previous). Increase versionCode in $gradle." >&2
    exit 1
  fi
}

latest=$(git describe --first-parent --tags --match 'v[0-9]*' --abbrev=0 HEAD)
check_release "$latest"
# On the release tag itself also compare with the preceding release.
if [[ "$(git rev-parse "$latest^{commit}")" == "$(git rev-parse HEAD)" ]]; then
  previous_tag=$(git describe --first-parent --tags --match 'v[0-9]*' --abbrev=0 HEAD^)
  check_release "$previous_tag"
fi
