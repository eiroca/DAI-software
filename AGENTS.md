# AGENTS.md

## Build

- Use root `./build.sh` (Linux) or `build.bat` (Windows). They discover projects under `PROJECT_DIRS` (default `demo prog utility development`), assemble each `<name>/<name>.8080.asm` with Retro Assembler into `<name>.prg`, then convert with DTcli to `<name>.dai` and `<name>.wav` in `$BUILD_PATH/<section>/` (default `./dist`, where `<section>` is the parent group directory such as `prog` or `utility`).
- Build one project by bare name or path: `./build.sh helloworld`, `./build.sh prog/helloworld`, `./build.sh clean`. `clean` removes generated `.dai`/`.wav` plus intermediate `.prg`/`.sbin`/`metadata.json`.
- Before building a project, both build scripts run the project-local hook `setup.sh` (`build.sh`) or `setup.bat` (`build.bat`) if present, with the project directory as cwd; a nonzero exit fails the build. Extend build steps in these hooks rather than duplicating them in the root scripts.
- Required tools are external: `RETROASSEMBLER` (default `~/tools/retroassembler/retroassembler.dll`) and `DTCLI` (default `DTcli`). On Linux the assembler must be run through the DLL as `dotnet --roll-forward Major "$RETROASSEMBLER" -x <src>` (there is no usable `dotnet --version`/SDK and no `retroassembler` on PATH). Set `DTCLI` if `DTcli` is not on `PATH`.
- Use `PROJECT_DIRS` (space-separated, relative to repo root or absolute) when adding new project groups/directories.
- Root `compile.bat` and per-project `compile.bat` files are legacy Windows-only flows; root `compile.bat` hardcodes an older subset of projects and misses newer ones such as `demo/fakescroll`. Prefer `build.sh`/`build.bat`.
- No host-side test suite exists. Verification is assembling/building projects (`./build.sh <project>`), plus inspecting generated `.dai`/`.wav`; `utility/cpudiag`, `utility/testmem`, and `utility/DAIexerciser` are DAI target diagnostics.

## Project structure and assembler conventions

- Sources are RetroAssembler syntax targeting 8080 (`.target "8080"`, `.format "prg"`, `.setting "OmitUnusedFunctions", true`). Files use tab size 10 and typically include `; compile with RetroAssembler` / `; Tab Size = 10` headers.
- Every buildable program directory `<name>/` must contain `<name>.8080.asm` whose base name equals the directory name. Shared code lives in `lib/`; projects include it via relative paths such as `.include "../../lib/libConst.8080.asm"` (paths resolve relative to the including file).
- DAI programs include the DAI stack in this order: `lib/libConst.8080.asm`, `lib/DAI/libDAI.8080.asm`, `lib/DAI/libDAIext.8080.asm`, then `lib/libApp.8080.asm` (and `lib/libZx.8080.asm` where needed). `libDAI` defines `IS_DAI = 1`; `libApp` uses it to set `PROGSTART` (`$03EC` with the BASIC loader, `$0400` when `APP_LOADR = 0`). `lib/CPM/` is the CP/M variant and is not used by current DAI projects.
- `demo/space1999/res/` contains checked-in compressed frame resources referenced by `.incbin`; `res/buildres.bat` is a separate Windows resource-generation script, not part of the normal build.
- Preserve existing license headers; they are not uniform across the repo (most sources are AGPL-3.0-or-later, but e.g. `lib/libCRC.8080.asm` is GPL-2.0-or-later and `lib/libZx.8080.asm` is BSD-3-Clause with upstream notices).
- Never commit generated artifacts (`*.prg`, `*.sbin`, `*.dai`, `*.wav`, `metadata.json`); keep `dist/placeholder` untouched. `build.sh clean` only removes generated outputs and leaves the placeholder.
