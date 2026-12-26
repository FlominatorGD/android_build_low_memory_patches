# android_build_low_memory_patches

Universal low-memory patches for LineageOS 24 / Android 17 `soong_build`
builds on memory-constrained hosts (tested on a 4-core, 19.5 GB RAM machine).
The patches live on the `lineage-24.0` branch.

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
- `build/soong/0002-soong-cc-skip-ndk-sysroot-timestamp-dependency-for-stubs.patch`
  - Skips the NDK sysroot `ndk_base.timestamp` dependency for stub libraries,
    avoiding a dependency cycle between NDK stub links and the NDK sysroot
    timestamp rule.
- `build/soong/0003-soong-track-low-memory-knobs-in-environment-deps.patch`
  - Tracks low-memory environment knobs as Soong environment dependencies so
    changing them reruns `soong_build` instead of reusing a stale module graph.
- `build/blueprint/0001-blueprint-add-low-memory-variant-pruning.patch`
  - Adds opt-in module-type skipping, unreachable-variant pruning, action
    dropping, memory statistics, and Make-visible module retention.
- `build_lowmem.sh` — wrapper that sets the low-memory environment and runs
  `breakfast` (when `LUNCH_TARGET` is set) plus `m`.
- `apply_patches.sh` — applies the patches with `git am` and installs
  `build_lowmem.sh` into the Android source root.

## Usage

Clone this repository anywhere and apply the patches to an existing
LineageOS 24 source tree:

```bash
git clone https://github.com/FlominatorGD/android_build_low_memory_patches.git
cd android_build_low_memory_patches
./apply_patches.sh /path/to/android
```

You can also clone it directly inside the Android source tree and run it
without passing the path:

```bash
cd /path/to/android
git clone https://github.com/FlominatorGD/android_build_low_memory_patches.git
./android_build_low_memory_patches/apply_patches.sh
```

Then build from the Android source root. Set `LUNCH_TARGET` to a `breakfast`
target (device codename or full lunch combo), or run `lunch` yourself first and
omit `LUNCH_TARGET`:

```bash
cd /path/to/android
LUNCH_TARGET=<codename> ./build_lowmem.sh
# or, after `source build/envsetup.sh && lunch <target>`:
./build_lowmem.sh
```

`./build_lowmem.sh systemimage` passes `systemimage` to `m`.

Extra useful environment variables:

```bash
LUNCH_TARGET=<codename> SOONG_LOWMEM_STATS=1 SOONG_LOWMEM_SKIP_VERSION_KATI=1 ./build_lowmem.sh
```

The patches are LLM-assisted; the patch commits include the LineageOS
`Assisted-by: LLM` trailer.
