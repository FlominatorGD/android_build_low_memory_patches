#!/bin/bash
# Build LineageOS 24 / Android 17 on a low-memory host (~20 GB RAM).
#
# Why: soong_build (the Android.bp analysis step) normally lets its Go heap
# grow until the machine runs out of RAM + swap. On this 19.5 GB machine it
# grew past 70 GB and was OOM-killed (exit 137) after hours of swapping.
#
# GOGC / GOMEMLIMIT cap soong_build's heap. soong_build is started by ninja
# under `env -i`, so build/soong/ui/build/soong.go was patched locally to
# forward these variables into that empty environment.
#
# Usage:
#   LUNCH_TARGET=<codename|full-lunch-target> ./build_lowmem.sh
#   ./build_lowmem.sh                  # builds bacon; reuses existing lunch
#   ./build_lowmem.sh systemimage      # any other m target(s)
#
# Overridable environment variables:
#   LUNCH_TARGET           breakfast target (device codename or full lunch combo);
#                          if unset, an existing lunch environment is required
#   ANDROID_ROOT           Android source root (auto-detected from PWD/script path)
#   JOBS=3                 job slots passed to m (-j)
#   GOGC=40                Go GC target (lower = less heap, more GC CPU)
#   GOMEMLIMIT=10GiB       soft Go heap limit for soong_build
#   NINJA_HIGHMEM_NUM_JOBS=1
#
# SOONG_ON_DEMAND_VARIANTS (local patches in build/soong): only analyze
# non-primary module variants that something actually depends on, instead of
# frontloading every variant of every module. Cuts soong_build's live heap
# several-fold; the full-variant graph did not fit in this machine's RAM.
set -euo pipefail

find_android_root() {
    local start
    for start in "${ANDROID_ROOT:-${LOS_DIR:-}}" "$PWD" "$(dirname "$(readlink -f "$0")")"; do
        [[ -n "$start" ]] || continue
        local dir
        dir="$(cd "$start" 2>/dev/null && pwd)" || continue
        while [[ "$dir" != "/" ]]; do
            if [[ -f "$dir/build/envsetup.sh" && -f "$dir/build/make/core/main.mk" ]]; then
                printf '%s\n' "$dir"
                return 0
            fi
            dir="$(dirname "$dir")"
        done
    done
    return 1
}

ANDROID_ROOT="$(find_android_root)" || {
    echo "Could not locate the Android source root. Run from the tree or set ANDROID_ROOT." >&2
    exit 1
}
cd "$ANDROID_ROOT"

export GOGC="${GOGC:-40}"
export GOMEMLIMIT="${GOMEMLIMIT:-10GiB}"
export GODEBUG="${GODEBUG:-}"
export NINJA_HIGHMEM_NUM_JOBS="${NINJA_HIGHMEM_NUM_JOBS:-1}"
export SOONG_ON_DEMAND_VARIANTS="${SOONG_ON_DEMAND_VARIANTS:-true}"
export SOONG_SPLIT_OPT_IN_VARIANTS_ON_DEMAND="${SOONG_SPLIT_OPT_IN_VARIANTS_ON_DEMAND:-true}"
# Extra local Soong heap / graph reductions:
#  - create non-primary module variants only when depended on
#  - do not frontload test or product-installed variants
#  - do not frontload link stub variants
#  - drop module logic after mutators (freed eagerly during action generation)
#  - drop build actions for variants unreachable from the product/host tools
#  - omit test modules that are not part of a product build
#    (java_test_helper_library and cc_test_library are not skipped: non-test
#    modules and host build tools depend on them, e.g. DeviceLockController's
#    grpc-interface-lib uses devicelockcontroller-stats, and host libinput /
#    libandroid_runtime use the libstatspull/libstatssocket fakes)
export SOONG_LOWMEM_SKIP_TEST_FRONTLOAD="${SOONG_LOWMEM_SKIP_TEST_FRONTLOAD:-1}"
export SOONG_LOWMEM_SKIP_INSTALLED_FRONTLOAD="${SOONG_LOWMEM_SKIP_INSTALLED_FRONTLOAD:-1}"
export SOONG_LOWMEM_SKIP_LINK_STUBS="${SOONG_LOWMEM_SKIP_LINK_STUBS:-1}"
export SOONG_LOWMEM_SKIP_CLONE="${SOONG_LOWMEM_SKIP_CLONE:-1}"
export SOONG_LOWMEM_DROP_UNNEEDED_ACTIONS="${SOONG_LOWMEM_DROP_UNNEEDED_ACTIONS:-1}"
# Make-visible cc libraries referenced only from Android.mk can need image or
# link variants that no Soong dependency requests. Frontload those dimensions
# for just these modules instead of creating all image/link variants globally.
export SOONG_LOWMEM_MAKE_FRONTLOAD_MODULES="${SOONG_LOWMEM_MAKE_FRONTLOAD_MODULES:-libaudioroute,libion,libcurl}"
DEFAULT_SKIP_TYPES="android_ravenwood_test,android_robolectric_test,android_test,android_test_helper_app,android_test_import,apex_test,cc_benchmark,cc_benchmark_host,cc_fuzz,cc_test,cc_test_host,cc_prebuilt_test_binary,cc_prebuilt_test_library_shared,java_fuzz,java_test,java_test_host,java_test_import,override_android_test,python_test,python_test_host,rule_builder_test,rust_benchmark,rust_benchmark_host,rust_fuzz,rust_fuzz_host,rust_test,rust_test_host,sh_test,sh_test_host,test_module_config,test_module_config_host,test_package,test_suite_package,compatibility_test_suite_package,blueprint_test_module,fuzzer_bindings_test,vendor_fuzzer_bindings_test,cc_cmake_snapshot"
export SOONG_LOWMEM_SKIP_MODULE_TYPES="${SOONG_LOWMEM_SKIP_MODULE_TYPES:-$DEFAULT_SKIP_TYPES}"
JOBS="${JOBS:-3}"

if [ "$#" -eq 0 ]; then
    set -- bacon
fi

# shellcheck disable=SC1091
. build/envsetup.sh

if [[ -n "${LUNCH_TARGET:-}" ]]; then
    breakfast "$LUNCH_TARGET"
elif [[ -z "${TARGET_PRODUCT:-}" || -z "${TARGET_BUILD_VARIANT:-}" ]]; then
    echo "No lunch target configured. Set LUNCH_TARGET=<codename|full-lunch-target>, or run 'source build/envsetup.sh && lunch <target>' first." >&2
    exit 1
fi

m -j"${JOBS}" "$@"
