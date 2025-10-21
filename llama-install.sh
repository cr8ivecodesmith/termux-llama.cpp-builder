#!/bin/bash
set -euo pipefail

BASE_DIR="$HOME/Projects/oss"
VULKAN_SRC="$BASE_DIR/Vulkan-Headers"
LLAMA_SRC="$BASE_DIR/llama.cpp"
LLAMA_OUT="$HOME/.opt/llama.cpp"

REPO_VULKAN="https://github.com/KhronosGroup/Vulkan-Headers.git"
REPO_LLAMA="https://github.com/ggerganov/llama.cpp.git"

log() { printf '\n==> %s\n' "$*"; }

clone_or_update() {
  local repo_url="$1"
  local dst="$2"

  if [[ -d "$dst/.git" ]]; then
    log "Updating existing repo at $dst"
    git -C "$dst" fetch --prune
    # Use a safe, predictable update; prefer fast-forward if possible.
    if git -C "$dst" rev-parse --verify -q @{u} >/dev/null 2>&1; then
      git -C "$dst" pull --ff-only
    else
      # If no upstream is set (unlikely for freshly cloned repos), set origin/main or origin/master.
      default_branch="$(git -C "$dst" remote show origin | awk '/HEAD branch/ {print $NF}')"
      git -C "$dst" branch --set-upstream-to="origin/${default_branch}" "${default_branch}"
      git -C "$dst" pull --ff-only
    fi
  else
    if [[ -e "$dst" && ! -d "$dst" ]]; then
      echo "Error: $dst exists but is not a directory." >&2
      exit 1
    fi
    if [[ -d "$dst" && ! -e "$dst/.git" ]]; then
      echo "Warning: $dst exists but is not a git repo; moving aside."
      mv "$dst" "${dst}.bak.$(date +%Y%m%d%H%M%S)"
    fi
    log "Cloning $repo_url into $dst"
    git clone "$repo_url" "$dst"
  fi
}

main() {
  mkdir -p "$BASE_DIR" "$LLAMA_OUT"

  clone_or_update "$REPO_VULKAN" "$VULKAN_SRC"
  clone_or_update "$REPO_LLAMA"  "$LLAMA_SRC"

  log "Configuring llama.cpp (clean build dir)"
  rm -rf "$LLAMA_SRC/build"
  cmake -S "$LLAMA_SRC" -B "$LLAMA_SRC/build" \
    -DGGML_VULKAN=ON \
    -DVulkan_LIBRARY=/system/lib64/libvulkan.so \
    -DVulkan_INCLUDE_DIR="$VULKAN_SRC/include"

  log "Building llama.cpp"
  cmake --build "$LLAMA_SRC/build" --config Release

  log "Publishing binaries to $LLAMA_OUT/bin"
  rm -rf "$LLAMA_OUT/bin"
  mv "$LLAMA_SRC/build/bin" "$LLAMA_OUT"

  log "Done."
}

main "$@"
