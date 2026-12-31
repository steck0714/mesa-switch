set -euo pipefail
case "${2:-arm64}" in
  arm64) triple=aarch64 processor=ARM64 ;;
  x64) triple=x86_64 processor=AMD64 ;;
  x86) triple=i686 processor=x86 ;;
esac
tag=vulkan-sdk-1.4.363.0
work="$RUNNER_TEMP/vk"
mkdir -p "$work"
git clone -q --depth 1 --branch "$tag" https://github.com/KhronosGroup/Vulkan-Headers "$work/headers"
git clone -q --depth 1 --branch "$tag" https://github.com/KhronosGroup/Vulkan-Loader "$work/loader"
cat > "$work/toolchain.cmake" <<CMAKE
set(CMAKE_SYSTEM_NAME Windows)
set(CMAKE_SYSTEM_PROCESSOR $processor)
set(CMAKE_C_COMPILER "$TC/bin/$triple-w64-mingw32-clang")
set(CMAKE_CXX_COMPILER "$TC/bin/$triple-w64-mingw32-clang++")
set(CMAKE_ASM_COMPILER "$TC/bin/$triple-w64-mingw32-clang")
set(CMAKE_RC_COMPILER "$TC/bin/$triple-w64-mingw32-windres")
set(CMAKE_AR "$TC/bin/llvm-ar")
set(CMAKE_RANLIB "$TC/bin/llvm-ranlib")
set(CMAKE_FIND_ROOT_PATH "$TC/$triple-w64-mingw32" "$work/install")
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)
set(CMAKE_SHARED_LINKER_FLAGS_INIT "-static")
CMAKE
common=(-G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_TOOLCHAIN_FILE="$work/toolchain.cmake" -DCMAKE_INSTALL_PREFIX="$work/install")
cmake -S "$work/headers" -B "$work/b-headers" "${common[@]}"
cmake --install "$work/b-headers"
cmake -S "$work/loader" -B "$work/b-loader" "${common[@]}" -DCMAKE_PREFIX_PATH="$work/install" \
  -DBUILD_TESTS=OFF -DUPDATE_DEPS=OFF -DLOADER_USE_UNSAFE_FILE_SEARCH=ON
cmake --build "$work/b-loader"
cp "$work/b-loader/loader/vulkan-1.dll" "$1/"
