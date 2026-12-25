# android_build_low_memory_patches

Low-memory patches for LineageOS 24 / Android 17 `soong_build` builds on
memory-constrained hosts (tested on a 4-core, 19.5 GB RAM machine targeting
`lineage_a3y17lte-cp2a-userdebug`).

## Contents

- `build/soong/0001-soong-add-low-memory-on-demand-variants-and-pruning.patch`
  - Creates non-primary OS, image, arch, link, and version variants on demand.
  - Frontloads only variants visible to Make/Android.mk, including
    Make-exported OS/arch variants and image/link suffixes named in
    `PRODUCT_PACKAGES`.
  - Adds opt-in graph pruning, action dropping, and memory statistics to
    `soong_build`.
  - Forwards `GOGC`, `GOMEMLIMIT`, and `GODEBUG` through the clean environment
    used to launch `soong_build`.
- `build/blueprint/0001-blueprint-add-low-memory-variant-pruning.patch`
  - Adds opt-in module-type skipping, unreachable-variant pruning, action
    dropping, memory statistics, and Make-visible module retention.
- `build_lowmem.sh` — wrapper that sets the low-memory environment and runs
  `breakfast` plus `m`.
- `apply_patches.sh` — applies the patches with `git am` and installs
  `build_lowmem.sh` into the Android source root.

## Usage

From a clean LineageOS 24 source tree:

```bash
/path/to/android_build_low_memory_patches/apply_patches.sh /path/to/android
cd /path/to/android
./build_lowmem.sh
```

Extra useful environment variables:

```bash
SOONG_LOWMEM_STATS=1 SOONG_LOWMEM_SKIP_VERSION_KATI=1 ./build_lowmem.sh
```

The patches are LLM-assisted; the patch commits include the LineageOS
`Assisted-by: LLM` trailer.
