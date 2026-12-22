# shellcheck shell=bash disable=SC2034
godot_version=4.6
godot_release=https://github.com/godotengine/godot/releases/download/$godot_version-stable
godot_templates=("$godot_release/Godot_v$godot_version-stable_export_templates.tpz" 3b30ac8c1772f25f5dfa5f65922cab0a90e7b960176891237c5772515ebccc46)
# The release Godot's misc/scripts/install_swappy_android.py names for the pinned source.
godot_swappy=(https://github.com/godotengine/godot-swappy/releases/download/from-source-2025-01-31/godot-swappy.zip 2dd05484de29a3040106658d6f95915778fd71abc3261130eada6090ed1c153d)
openxr_vendors_version=5.1.0-stable
openxr_vendors=("https://github.com/GodotVR/godot_openxr_vendors/releases/download/$openxr_vendors_version/godotopenxrvendorsaddon.zip" 6a838dbdf4115549e4511ebee0da9a5dcc8f9f6258d4cc2f2ee57a907a3e2911)
godot_source=("$godot_release/godot-$godot_version-stable.tar.xz" 900ad0f6241b8051daa569cee1b07b6e30c4cb4f804471f72256d052334c0550)
# Read by name by toolchains.nix: the official Linux templates' buildroot SDKs (glibc 2.28) and llvm-mingw.
godot_sdk_x86_64=(https://github.com/godotengine/buildroot/releases/download/godot-2023.08.x-4/x86_64-godot-linux-gnu_sdk-buildroot.tar.bz2 b89f173b1f2f2f35f3090bc4efad732f1c0c1c1206e5480cfcb141977010bc94)
godot_sdk_arm64=(https://github.com/godotengine/buildroot/releases/download/godot-2023.08.x-4/aarch64-godot-linux-gnu_sdk-buildroot.tar.bz2 d7b673823e8078ac70ffa202b4471356eca360b80960c6d1a722af0c03aea29d)
llvm_mingw=(https://github.com/mstorsjo/llvm-mingw/releases/download/20251118/llvm-mingw-20251118-ucrt-ubuntu-22.04-x86_64.tar.xz 53a0c22caa46b501e1c089e1c31b24a7c0e0d5a86f8ad12b131aafd4cee01ef4)
openxr_vendors_source=("https://codeload.github.com/GodotVR/godot_openxr_vendors/tar.gz/refs/tags/$openxr_vendors_version" 60199880ae0eb06565979865f55969f5059cc088c8a7a5065366e2f90bce9653)
# The godot-cpp submodule at the pinned vendors release.
godot_cpp_license=(https://raw.githubusercontent.com/godotengine/godot-cpp/58d1de720b8ffe9f8ffcdfe3a85148582cfd2e74/LICENSE.md 26a5b210d90760156ce886267ce9df235787dcc6cebfd7ecd95ef5b6fdcc95bf)
# Only in store APKs.
meta_toolkit_version=1.0.3-stable
meta_toolkit=("https://github.com/godot-sdk-integrations/godot-meta-toolkit/releases/download/$meta_toolkit_version/godotmetatoolkitaddon.zip" cbd23eb9c0ce6868570aa43a674688d749bafeab6b38027f5a588bb21b27d879)
meta_toolkit_license=(https://raw.githubusercontent.com/godot-sdk-integrations/godot-meta-toolkit/7fc223fa4b9a1b43552a53bf287a720c4719ea76/LICENSE.txt aa93a6ef4789abeee26b901f70f5f1c87d01ea0833e9fe6efa63a3cf2ba3e35c)
# The download page serves only the latest, so this pins its binary.
ovr_platform_util=("https://securecdn-sea5-1.oculus.com/binaries/download/?id=28342477365335702&access_token=OC%7C1196467420370658%7C" 05d9e9dc0772ac2a4949913566bfce6bda165a41646175a060bfe433b6aa6219)
# Not a secret.
meta_app_id=1445804081943802
# Only in Steam packages, never committed.
godotsteam_version=4.23
godotsteam=("https://codeberg.org/GodotSteam/GodotSteam/releases/download/v$godotsteam_version-gde/godotsteam-$godotsteam_version-gdextension-plugin-4.4.zip" c1728b4bf330da851a00eaf64dab2e99c506018b1d9f529511b25d7fe7649e97)
# Licence texts for the evaluation core's crates that publish none (scripts/crate_notices.py).
godot_rust_license=(https://raw.githubusercontent.com/godot-rust/gdext/v0.5.5/License.txt 66a3107d5ad6a058aab753eaac2047ccb2ed0e39465dd0fe5844da3e300d5172)
nanoserde_license=(https://raw.githubusercontent.com/not-fl3/nanoserde/80a9b45690c19f8936d4d94155ee8570a9e7f1aa/LICENSE-MIT 7ba57659687d080189c3f520bc032919d62f45270cbb84977560fa7ab6b24eee)
cinzel_license=(https://raw.githubusercontent.com/NDISCOVER/Cinzel/dd598495b0fb2ad84270d5cc75d642d2f1e8eabf/OFL.txt a46624198eeb4c2e442c38b0ff3bd8f52caeefd76675c36f410e2fb69014a239)
android_ndk_version=28.1.13356709
android_ndk_notice_sha256=faf0dc52cf6ce9ab09a04b0c074a378dd2565ee1ed9bc1179d83793bcdba012e
android_ndk_toolchain_sha256=789714a9076571c580cf531bdcebec776a4d889c12c3c1108adafc6e4338710a
cache=${XDG_CACHE_HOME:-$HOME/.cache}/cairnfold
mkdir -p "$cache"
# Holds META_APP_SECRET, from the store's Development > API page.
meta_store=${CAIRNFOLD_META_STORE:-${XDG_CONFIG_HOME:-$HOME/.config}/cairnfold/meta-store.env}
android_cert_sha256=b417fa20e582ad40db3284aefc0f5a248366d7e2ebf82c98178fe7e1a4183f61
android_key=${CAIRNFOLD_ANDROID_KEY:-${XDG_CONFIG_HOME:-$HOME/.config}/cairnfold/android-key}

fetch() {
  local file=$cache/$2-${1##*/}
  if ! { [ -f "$file" ] && echo "$2  $file" | sha256sum -c --quiet; }; then
    curl -fsSL --max-time 1800 -o "$file.part" "$1" &&
      echo "$2  $file.part" | sha256sum -c --quiet &&
      mv "$file.part" "$file" || return 1
  fi
  echo "$file"
}

# cache_put SRC DEST moves a finished build into the cache through DEST.part, so DEST never holds a half-copied output
# when SRC is on another filesystem. The lock lets each put clear a .part a killed one left. A directory DEST a
# concurrent build put first is kept.
cache_put() {
  local lock ok=0
  exec {lock}<"$(dirname "$2")"
  flock "$lock"
  rm -rf "$2.part"
  if mv -T "$1" "$2.part" && { mv -T "$2.part" "$2" 2>/dev/null || [ -e "$2" ]; }; then ok=1; fi
  rm -rf "$2.part"
  exec {lock}<&-
  [ "$ok" = 1 ]
}

# The commit count numbers builds and releases; a shallow clone would undercount it.
build_number() {
  [ "$(git -C "$1" rev-parse --is-shallow-repository)" = false ] || { echo "build: shallow clone, fetch --unshallow first" >&2; return 1; }
  git -C "$1" rev-list --count HEAD
}
