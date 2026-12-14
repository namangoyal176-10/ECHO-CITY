# ECHO CITY: The Silent Apocalypse — engine setup

- Local project: `ECHOCITY` (the existing checkout directory)
- Setup date: December 14, 2026
- Upstream baseline: `a9d1805b7f8a18ad987d38fb57b775ebfa3c3300` (`Add CI`)

## Checkout and provenance

ECHOCITY was empty, including hidden entries. Git originally discovered a separate parent repository. I cloned LambdaEngine2D directly into ECHOCITY, giving it its own Git root. The clone is non-shallow and all 12 commits on upstream `main` are present. The baseline includes the original MIT `LICENSE`, `THIRD_PARTY.md`, and the original raylib patch. The separate parent repository and older LambdaEngine2D checkout were left untouched.

| Remote | Fetch and push URL |
| --- | --- |
| `origin` | `https://github.com/namangoyal176-10/ECHO-CITY.git` |
| `upstream` | `https://github.com/devesh95official/LambdaEngine2D.git` |

GitHub reported the destination empty before publication. The authenticated account had admin access.

## Mac toolchain and dependencies

| Item | Verified locally |
| --- | --- |
| Host | Apple silicon (`arm64`), macOS 27.2.1 (`26B131`) |
| CMake | 4.4.4. The project requires 3.28 or newer. |
| Ninja | 1.13.2 |
| C/C++ | Apple Clang 21.0.0, with Apple Command Line Tools and macOS SDK 26.5 |
| Other tooling | Git 2.56.0, system `patch`, Python 3.14.6 available |
| Deployment target | CMake defaults to macOS 13.3 for native macOS builds. The local check covers the installed macOS version. |

The engine builds in C++20 using Ninja presets. Its baseline dependencies are raylib 6.0 at `dbc56a87` (zlib/libpng), nlohmann/json 3.12.0 (MIT), and doctest 2.5.3 (MIT, tests only). CMake pins the archives by SHA-256 and applies a pinned three-hunk raylib patch. The repository documents the licenses of raylib's bundled components in `THIRD_PARTY.md` and points to their notices in raylib's source tree. No system dependency installation was necessary.

## Architecture reviewed

| Area | Baseline implementation |
| --- | --- |
| Application and ECS | `src/core/app` runs a fixed-timestep application with ordered system stages and plugin registration. `src/ecs` provides generational entities, sparse-set component pools, views, deferred commands, snapshots, and state hashes. Deterministic replay is scoped to the same binary, seed, and inputs. |
| Rendering | `lam_render` manages 2D cameras, virtual resolution, sprites, render queues, batching, and 2D lighting. `lam_render_rl` implements the raylib rendering backend. `lam_platform` manages the native window. |
| Physics | `lam_physics` is raylib-independent and implements 2D collision shapes and tile queries, broadphase, bodies, contact solving, and character motors. |
| Input | `lam_input` maps and latches named actions per simulation tick, supports intents and replay, and uses `lam_input_rl` to poll raylib devices. |
| Build composition | Root CMake declares modules, examples, and tests. `cmake/LamHelpers.cmake` builds reusable static libraries and exposes `lam_add_game`, which can keep a game's simulation in a separate static target. `lam_engine` bundles the default plugins. |

## Native 3D project boundary

The proposed first development milestone is a small native 3D target linked through the existing CMake game-target pattern, once the baseline is verified. Keep simulation data and fixed-tick systems usable headlessly and keep native rendering and device input at the backend boundary. That structure supports offline single-player and gives future multiplayer code a way to drive the same simulation through inputs. The baseline's replay checks do not establish cross-platform multiplayer determinism.

The shipped math, render and collision modules use 2D data. CMake disables raylib's model and camera modules, so 3D rendering, camera and physics each need deliberate integration. The upstream CMake has an Android-specific raylib/OpenGL ES 3 path, but the repository has no demonstrated Android game packaging or device build here. Android SDK/NDK, packaging, touch controls, device testing and multiplayer networking remain future game work.

## Release build and validation

| Check | Observed result |
| --- | --- |
| `cmake --preset release` | Passed on retry. CMake verified the fetched dependencies and generated Ninja build files. |
| `cmake --build --preset release --parallel 1` | Passed. The retry finished the remaining link steps, including the engine's examples and test executables. The platformer binary is native arm64 Mach-O. |
| `ctest --preset release -LE 'gpu\|bench' --output-on-failure` | Passed on retry, 21 of 21 targets in 11.84 seconds. This uses the upstream CI filter. |
| `ctest --preset release -L bench --output-on-failure` | Passed, 1 of 1 (`lam_physics_bench`). |
| `ctest --preset release -L gpu --timeout 20 --verbose` | Two timeouts. `lam_render_gpu_tests` and `lam_audio_rl_tests` both stalled during native window initialization and logged macOS human-interface service connection errors. Rendering and hardware audio remain unverified. |
| Graphical skeleton example | `skeleton_demo --frames 180` stalled during the same native window initialization and was terminated by a 20-second watchdog. |
| Headless platformer example | Exit 0. The bot reached the goal after 522 simulation ticks, scored 2,250, and produced state hash `384cc663100828b0`. The 3,000-frame argument is an upper limit. |

Of the 24 CTest targets registered by the release preset, 22 passed and 2 timed out. The first configuration ran out of disk space while extracting raylib. The first build also ran out of space during parallel linking, and the first test run reported filesystem write failures. Retrying configuration as space became available, deleting this checkout's cached raylib download after extraction, and linking one job at a time completed the build. The headless suite passed once the disk had room for test fixtures. The setup required no changes to the upstream engine source or CMake configuration.

CMake warned that macOS OpenGL is deprecated, and Apple Clang warned about a pointer comparison in raylib's bundled `stb_vorbis.c`. The Release build completed with both warnings. The debug and sanitizer presets, older macOS versions, and Android builds remain unverified.

Run from the ECHOCITY Git root:

```sh
cmake --preset release
cmake --build --preset release --parallel 1
ctest --preset release -LE 'gpu|bench' --output-on-failure
ctest --preset release -L bench --output-on-failure
build/release/examples/games/06_platformer/platformer --headless --bot --frames 3000 --hash-every 3000
```

From a macOS desktop session with window and audio access, the graphical checks are:

```sh
ctest --preset release -L gpu --timeout 60 --output-on-failure
build/release/examples/basics/01_skeleton/skeleton_demo --frames 180
```

## GitHub Actions setup

GitHub canceled the first post-push workflow before any steps ran because the upstream `macos-14` runner had retired. The workflow now uses the supported `macos-26` Apple-silicon runner and retains the upstream Release configure, build, and test commands. [GitHub runner retirement notice](https://blog.github.com/changelog/2026-10-01-github-actions-macos-14-runner-image-retirement/)
