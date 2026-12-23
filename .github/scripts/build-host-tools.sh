set -euo pipefail
meson setup build-native --buildtype=release \
  -Dvulkan-drivers= -Dgallium-drivers= -Dplatforms= -Dglx=disabled -Degl=disabled \
  -Dopengl=false -Dgles1=disabled -Dgles2=disabled -Dllvm=enabled \
  -Dmesa-clc=enabled -Dmesa-clc-bundle-headers=enabled \
  -Dprecomp-compiler=enabled -Dinstall-mesa-clc=true
ninja -C build-native src/compiler/clc/mesa_clc src/compiler/spirv/vtn_bindgen2
echo "$PWD/build-native/src/compiler/clc" >> "$GITHUB_PATH"
echo "$PWD/build-native/src/compiler/spirv" >> "$GITHUB_PATH"
