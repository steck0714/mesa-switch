set -euo pipefail
case "$1" in
  arm64) triple=aarch64 family=aarch64 cpu=armv8 ;;
  x64) triple=x86_64 family=x86_64 cpu=x86_64 ;;
  x86) triple=i686 family=x86 cpu=i686 ;;
esac
bin="$TC/bin"
builtin_headers=$(echo "$TC"/lib/clang/*/include)
cat <<INI
[binaries]
c = '$bin/$triple-w64-mingw32-clang'
cpp = '$bin/$triple-w64-mingw32-clang++'
ar = '$bin/llvm-ar'
strip = '$bin/llvm-strip'
windres = '$bin/$triple-w64-mingw32-windres'
rust = ['rustc', '--target=$triple-pc-windows-gnullvm', '-Clinker=$bin/$triple-w64-mingw32-clang']
[properties]
needs_exe_wrapper = true
bindgen_clang_arguments = ['--target=$triple-w64-windows-gnu', '--sysroot=$TC/$triple-w64-mingw32', '-isystem', '$TC/generic-w64-mingw32/include', '-idirafter', '$builtin_headers']
[built-in options]
cpp_link_args = ['-static']
[host_machine]
system = 'windows'
cpu_family = '$family'
cpu = '$cpu'
endian = 'little'
INI
