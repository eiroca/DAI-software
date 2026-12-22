# DAI Software

New software for DAI Personal Computer

## Build

Requires Retro Assembler (`retroassembler.dll`) and DTcli.

```bash
./build.sh                      # build every project
./build.sh helloworld           # build a single project
./build.sh prog/helloworld utility/cpudiag
./build.sh clean                # remove generated .dai/.wav files and intermediates
```

Each `<project>/<project>.8080.asm` is assembled to `<project>.prg`, converted by
DTcli to `<project>.dai` and `<project>.wav`, and written to
`$BUILD_PATH/<section>/` (default `./dist`, e.g. `./dist/prog/helloworld.dai`),
where `<section>` is the parent project directory such as `prog` or `utility`.
Project base directories default to
`demo prog utility development` and can be overridden with the
whitespace-separated `PROJECT_DIRS` environment variable. Override tools with
`RETROASSEMBLER=/path/to/retroassembler.dll` and `DTCLI=/path/to/dtcli`.

Before compiling each project, if the project directory contains `setup.sh`
(Linux) or `setup.bat` (Windows), it is executed with that directory as the
current directory; a nonzero exit status aborts the build.

On Windows, use `build.bat` with the same arguments and environment variables.

## Index
* [General purpose programs](docs/prog.md)
* [Software utilities](docs/utility.md)
* [Games](docs/games.md)
* [Graphic & Sound demos](docs/demo.md)
* [DAI Software Development](development.md)
