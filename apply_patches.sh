#!/bin/bash
# Apply low-memory LineageOS 24 / Android 17 build patches.
# Usage: ./apply_patches.sh [android-source-root]
set -euo pipefail

MY_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PATCH_DIRS=(
    "build/soong"
    "build/blueprint"
)

find_repo_root() {
    local start
    for start in "${1:-}" "$PWD" "$MY_DIR"; do
        [[ -n "$start" ]] || continue
        local dir
        dir="$(cd "$start" 2>/dev/null && pwd)" || continue
        while [[ "$dir" != "/" ]]; do
            if [[ -d "$dir/.repo" ]] || [[ -f "$dir/build/make/core/main.mk" ]]; then
                echo "$dir"
                return 0
            fi
            dir="$(dirname "$dir")"
        done
    done
    return 1
}

extract_subject() {
    python3 - "$1" <<'PY'
import email, re, sys
with open(sys.argv[1], "rb") as f:
    msg = email.message_from_binary_file(f)
subj = msg.get("Subject", "")
subj = " ".join(subj.splitlines())
subj = re.sub(r"^\[PATCH[^\]]*\]\s*", "", subj).strip()
print(subj)
PY
}

REPO_ROOT="$(find_repo_root "${1:-}")" || {
    echo "Could not locate Android source root; pass it as the first argument." >&2
    exit 1
}

for patch_dir in "${PATCH_DIRS[@]}"; do
    project_path="$REPO_ROOT/$patch_dir"
    if [[ ! -d "$project_path" && ! -f "$project_path/.git" ]]; then
        echo "Warning: $project_path is not a git project, skipping" >&2
        continue
    fi

    echo "Checking patches for $patch_dir"
    for patch in "$MY_DIR/$patch_dir"/*.patch; do
        [[ -e "$patch" ]] || continue
        bn="$(basename "$patch")"
        subj="$(extract_subject "$patch")"

        if [[ -n "$subj" ]] && git -C "$project_path" log -n 30 --format=%s | grep -Fqx "$subj"; then
            echo "  [SKIP] Already applied: $bn"
            continue
        fi

        echo "  Applying $bn"
        if ! (cd "$project_path" && git am --3way --signoff < "$patch"); then
            echo "Failed to apply $patch to $patch_dir" >&2
            (cd "$project_path" && git am --abort 2>/dev/null || true)
            exit 1
        fi
    done
done

if [[ -f "$MY_DIR/build_lowmem.sh" ]]; then
    if [[ ! -f "$REPO_ROOT/build_lowmem.sh" ]]; then
        install -m 0755 "$MY_DIR/build_lowmem.sh" "$REPO_ROOT/build_lowmem.sh"
        echo "Installed $REPO_ROOT/build_lowmem.sh"
    elif ! cmp -s "$MY_DIR/build_lowmem.sh" "$REPO_ROOT/build_lowmem.sh"; then
        echo "Note: existing $REPO_ROOT/build_lowmem.sh differs; left unchanged"
    fi
fi

echo "Low-memory patches applied."
