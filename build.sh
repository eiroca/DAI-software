#!/usr/bin/env bash
#
# Build DAI binaries and tape images with Retro Assembler and DTcli.
# Linux counterpart of the Windows build.bat script.
#
# Usage:
#   ./build.sh                 build every project (from PROJECT_DIRS)
#   ./build.sh helloworld      build only the given project(s)
#   ./build.sh prog/helloworld utility/cpudiag
#   ./build.sh clean           remove generated output and artifacts
#   ./build.sh -h|--help       show this help
#
# Environment:
#   RETROASSEMBLER  path to retroassembler.dll
#                   (default: ~/tools/retroassembler/retroassembler.dll)
#   DOTNET          dotnet executable (default: dotnet)
#   DTCLI           DTcli executable (default: DTcli)
#   BUILD_PATH      output base directory (default: ./dist)
#   PROJECT_DIRS    project base directories, whitespace-separated and
#                   relative to the repository root
#                   (default: "demo prog utility development")
#
# Each project directory <name>/ must contain <name>.8080.asm. Before building,
# <name>/setup.sh is executed if present (with the project directory as cwd).
# The assembler produces <name>.prg, which is converted by DTcli into <name>.dai
# and <name>.wav in $BUILD_PATH/<section>/, where <section> is the parent
# project group directory (e.g. prog, utility, demo, development).
#
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ASSEMBLER="${RETROASSEMBLER:-$HOME/tools/retroassembler/retroassembler.dll}"
DOTNET="${DOTNET:-dotnet}"
DTCLI="${DTCLI:-DTcli}"
BUILD_PATH="${BUILD_PATH:-./dist}"
BUILD_PATH="${BUILD_PATH%/}"
OUT_ROOT="${BUILD_PATH:-.}"
PROJECT_DIRS="${PROJECT_DIRS:-demo prog utility development}"

usage() {
	sed -n '3,28p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

die() {
	echo "error: $*" >&2
	exit 1
}

# Resolve PROJECT_DIRS entries to absolute paths (one per line).
project_bases() {
	local base
	for base in $PROJECT_DIRS; do
		if [[ "$base" = /* ]]; then
			printf '%s\n' "${base%/}"
		else
			printf '%s\n' "$ROOT/${base%/}"
		fi
	done
}

# Print the project directories to build (top-level dirs of PROJECT_DIRS).
discover_projects() {
	local base
	while IFS= read -r base; do
		[[ -d "$base" ]] || continue
		find "$base" -mindepth 1 -maxdepth 1 -type d
	done < <(project_bases) | sort
}

# Resolve a user-supplied target (name, relative or absolute path) to a dir.
resolve_target() {
	local target="$1" dir matches=()
	if [[ -d "$ROOT/$target" ]]; then
		(cd -- "$ROOT/$target" && pwd)
		return 0
	elif [[ -d "$target" ]]; then
		(cd -- "$target" && pwd)
		return 0
	fi

	# Allow bare project names, e.g. "helloworld" for <base>/helloworld.
	while IFS= read -r dir; do
		[[ "$(basename -- "$dir")" == "$target" ]] && matches+=("$dir")
	done < <(discover_projects)

	case "${#matches[@]}" in
	0) die "not a directory or known project: $target" ;;
	1) printf '%s\n' "${matches[0]}" ;;
	*) die "ambiguous project name: $target (${matches[*]})" ;;
	esac
}

build_one() {
	local dir="$1"
	local name section rel src outdir outdir_abs
	name="$(basename -- "$dir")"
	section="$(basename -- "$(dirname -- "$dir")")"
	rel="${dir#"$ROOT"/}"
	src="$name.8080.asm"
	outdir="$OUT_ROOT/$section"

	[[ -f "$dir/$src" ]] || die "missing source: $rel/$src"
	echo "==> $name"
	if [[ -f "$dir/setup.sh" ]]; then
		echo "    setup: setup.sh"
		(cd -- "$dir" && bash setup.sh) || die "setup failed: $rel/setup.sh"
	fi
	mkdir -p -- "$outdir" || die "cannot create output directory: $outdir"
	outdir_abs="$(cd -- "$outdir" && pwd)"
	(
		cd -- "$dir"
		cleanup() {
			rm -f -- "$name.prg" "$name.sbin" "$name.dai" "$name.wav" metadata.json
		}
		trap cleanup EXIT
		cleanup

		"$DOTNET" --roll-forward Major "$ASSEMBLER" -x "$src"
		[[ -f "$name.prg" ]] || die "assembler did not produce: $rel/$name.prg"
		mv -f -- "$name.prg" "$name.sbin"

		"$DTCLI" "$name.sbin" -c 'DAI_(basic)'
		[[ -f "$name.dai" ]] || die "DTcli did not produce: $rel/$name.dai"
		"$DTCLI" "$name.dai" -c wav
		[[ -f "$name.wav" ]] || die "DTcli did not produce: $rel/$name.wav"

		mv -f -- "$name.dai" "$outdir_abs/$name.dai"
		mv -f -- "$name.wav" "$outdir_abs/$name.wav"
	)
	echo "    -> $outdir/$name.dai"
	echo "    -> $outdir/$name.wav"
}

clean() {
	local f base
	shopt -s nullglob

	if [[ -d "$OUT_ROOT" ]]; then
		for f in "$OUT_ROOT"/*.dai "$OUT_ROOT"/*.wav "$OUT_ROOT"/*/*.dai "$OUT_ROOT"/*/*.wav; do
			echo "rm $f"
			rm -f -- "$f"
		done
	fi

	while IFS= read -r base; do
		[[ -d "$base" ]] || continue
		for f in "$base"/*/*.prg "$base"/*/*.sbin "$base"/*/*.dai "$base"/*/*.wav "$base"/*/metadata.json; do
			echo "rm $f"
			rm -f -- "$f"
		done
	done < <(project_bases)
}

main() {
	local targets=() t

	case "${1:-}" in
	-h | --help)
		usage
		return 0
		;;
	clean)
		clean
		return 0
		;;
	esac

	[[ -f "$ASSEMBLER" ]] || die "Retro Assembler not found: $ASSEMBLER (set RETROASSEMBLER=/path/to/retroassembler.dll)"
	command -v -- "$DTCLI" >/dev/null 2>&1 || die "DTcli not found: $DTCLI (set DTCLI=/path/to/dtcli)"

	if (($# > 0)); then
		for t in "$@"; do
			targets+=("$(resolve_target "$t")")
		done
	else
		mapfile -t targets < <(discover_projects)
	fi

	((${#targets[@]} > 0)) || die "no projects found"

	for t in "${targets[@]}"; do
		build_one "$t"
	done
}

main "$@"
