#!/bin/bash
# Cross-compiles libdart_bridge.so for one Android ABI against one CPython install.
#
# Usage: NDK_HOME=<ndk> android/build.sh <python install dir> <abi> [<output dir>]
#
#   <python install dir>  has include/python3.X/ and lib/libpython3.X.so, such as
#                         python-build's install/android/<abi>/python-<version>/
#   <abi>                 arm64-v8a, armeabi-v7a or x86_64
#   <output dir>          default: dist
#
# Writes <output dir>/libdart_bridge-android-<abi>-py3.X.so. The library links to
# libpython3.X.so, so it works only with that Python minor version.
set -euo pipefail

python_dir=$(realpath "${1:?python install dir}")
abi=${2:?abi: arm64-v8a, armeabi-v7a or x86_64}
out_dir=${3:-dist}
: "${NDK_HOME:?path to an Android NDK}"

case "$abi" in
    arm64-v8a) target=aarch64-linux-android ;;
    armeabi-v7a) target=armv7a-linux-androideabi ;;
    x86_64) target=x86_64-linux-android ;;
    *) echo "Unknown ABI: '$abi'" >&2; exit 1 ;;
esac
api=21

include_dir=$(find "$python_dir/include" -maxdepth 1 -type d -name "python3.*" | head -n1)
test -n "$include_dir"
python_short=${include_dir##*/python}
libpython=$python_dir/lib/libpython$python_short.so
test -f "$libpython"

toolchain=$(echo "$NDK_HOME"/toolchains/llvm/prebuilt/*)
cc=$toolchain/bin/$target$api-clang

src_dir=$(dirname "$(realpath "$0")")/../src
mkdir -p "$out_dir"
out=$out_dir/libdart_bridge-android-$abi-py$python_short.so

"$cc" -shared -fPIC -fvisibility=hidden \
    -DDART_SHARED_LIB \
    -I "$include_dir" \
    -I "$src_dir" \
    "$src_dir/dart_bridge.c" "$src_dir/serious_python_run.c" "$src_dir/dart_api/dart_api_dl.c" \
    -L "$(dirname "$libpython")" \
    "$libpython" \
    -ldl \
    -llog \
    -Wl,-z,max-page-size=16384 \
    -o "$out"

echo "DT_NEEDED entries (should include libpython$python_short.so):"
"$toolchain/bin/llvm-readelf" -d "$out" | grep NEEDED || true
echo "Built $out"
