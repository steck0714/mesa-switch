set -euo pipefail
curl -fsSL -o "$RUNNER_TEMP/llvm-mingw.tar.xz" \
  "https://github.com/mstorsjo/llvm-mingw/releases/download/$LLVM_MINGW_TAG/$LLVM_MINGW.tar.xz"
tar xf "$RUNNER_TEMP/llvm-mingw.tar.xz" -C "$RUNNER_TEMP"
echo "TC=$RUNNER_TEMP/$LLVM_MINGW" >> "$GITHUB_ENV"
