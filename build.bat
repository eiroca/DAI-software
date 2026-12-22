@echo off
setlocal EnableExtensions EnableDelayedExpansion

rem Build DAI binaries and tape images with Retro Assembler and DTcli.
rem
rem Usage:
rem   build.bat                         build every project (from PROJECT_DIRS)
rem   build.bat helloworld              build only the given project(s)
rem   build.bat prog\helloworld utility\cpudiag
rem   build.bat clean                   remove generated output and artifacts
rem   build.bat -h | --help             show this help
rem
rem Environment:
rem   RETROASSEMBLER  assembler executable (default: retroassembler)
rem   DTCLI           DTcli executable (default: DTcli)
rem   BUILD_PATH      output base directory (default: .\dist)
rem   PROJECT_DIRS    project base directories, space-separated and
rem                   relative to the repository root
rem                   (default: demo prog utility development)
rem
rem Each project directory <name>\ must contain <name>.8080.asm. Before
rem building, <name>\setup.bat is executed if present (with the project
rem directory as cwd). The assembler produces <name>.prg, which is converted
rem by DTcli into <name>.dai and <name>.wav in %BUILD_PATH%\<section>\, where
rem <section> is the parent project group directory (e.g. prog, utility, demo,
rem development).

set "ROOT=%~dp0"
if "%ROOT:~-1%"=="\" set "ROOT=%ROOT:~0,-1%"
if not defined RETROASSEMBLER set "RETROASSEMBLER=retroassembler"
if not defined DTCLI set "DTCLI=DTcli"
if not defined BUILD_PATH set "BUILD_PATH=.\dist"
if "%BUILD_PATH:~-1%"=="\" set "BUILD_PATH=%BUILD_PATH:~0,-1%"
if not defined PROJECT_DIRS set "PROJECT_DIRS=demo prog utility development"
set "OUT_ROOT=%BUILD_PATH%"

if "%~1"=="" goto build_all

if /i "%~1"=="-h" goto usage
if /i "%~1"=="--help" goto usage
if /i "%~1"=="clean" goto clean

:target_loop
if "%~1"=="" goto finish
call :handle_target "%~1"
shift
goto target_loop

:build_all
for %%B in (%PROJECT_DIRS%) do (
	if exist "%ROOT%\%%~B\" (
		for /d %%D in ("%ROOT%\%%~B\*") do call :build_one "%%~fD"
	) else (
		if exist "%%~B\" for /d %%D in ("%%~B\*") do call :build_one "%%~fD"
	)
)
goto finish

:handle_target
set "TARGET=%~1"
if exist "%ROOT%\%TARGET%\" (
	call :build_one "%ROOT%\%TARGET%"
	exit /b 0
)
if exist "%TARGET%\" (
	call :build_one "%TARGET%"
	exit /b 0
)
for %%B in (%PROJECT_DIRS%) do (
	if exist "%ROOT%\%%~B\%TARGET%\" (
		call :build_one "%ROOT%\%%~B\%TARGET%"
		exit /b 0
	)
	if exist "%%~B\%TARGET%\" (
		call :build_one "%%~B\%TARGET%"
		exit /b 0
	)
)
echo error: not a directory or known project: %TARGET% 1>&2
set "BUILD_FAILED=1"
exit /b 0

:build_one
set "DIR=%~1"
if "%DIR:~-1%"=="\" set "DIR=%DIR:~0,-1%"
for %%I in ("%DIR%") do set "NAME=%%~nxI"
for %%I in ("%DIR%\..") do set "PARENT=%%~fI"
for %%I in ("%PARENT%") do set "SECTION=%%~nxI"
set "OUT_DIR=%OUT_ROOT%\%SECTION%"
if not exist "%DIR%\%NAME%.8080.asm" (
	echo error: missing source: %DIR%\%NAME%.8080.asm 1>&2
	set "BUILD_FAILED=1"
	exit /b 0
)

echo ^>^> %NAME%
call :run_setup "%DIR%"
if not "%SETUP_RC%"=="0" (
	echo error: setup failed for %NAME% 1>&2
	set "BUILD_FAILED=1"
	exit /b 0
)
if not exist "%OUT_DIR%\" mkdir "%OUT_DIR%"
if not exist "%OUT_DIR%\" (
	echo error: cannot create output directory: %OUT_DIR% 1>&2
	set "BUILD_FAILED=1"
	exit /b 0
)

if exist "%DIR%\%NAME%.prg" del /q "%DIR%\%NAME%.prg"
if exist "%DIR%\%NAME%.sbin" del /q "%DIR%\%NAME%.sbin"
if exist "%DIR%\%NAME%.dai" del /q "%DIR%\%NAME%.dai"
if exist "%DIR%\%NAME%.wav" del /q "%DIR%\%NAME%.wav"
if exist "%DIR%\metadata.json" del /q "%DIR%\metadata.json"

pushd "%DIR%"
call "%RETROASSEMBLER%" -x "%NAME%.8080.asm"
set "ASM_RC=%ERRORLEVEL%"
popd
if not "%ASM_RC%"=="0" (
	echo error: assembler failed for %NAME% 1>&2
	call :build_cleanup
	set "BUILD_FAILED=1"
	exit /b 0
)
if not exist "%DIR%\%NAME%.prg" (
	echo error: assembler did not produce %DIR%\%NAME%.prg 1>&2
	call :build_cleanup
	set "BUILD_FAILED=1"
	exit /b 0
)
move /y "%DIR%\%NAME%.prg" "%DIR%\%NAME%.sbin" >nul
if errorlevel 1 (
	echo error: cannot create %DIR%\%NAME%.sbin 1>&2
	call :build_cleanup
	set "BUILD_FAILED=1"
	exit /b 0
)

pushd "%DIR%"
call "%DTCLI%" "%NAME%.sbin" -c DAI_(basic)
set "DT_RC=%ERRORLEVEL%"
if not "%DT_RC%"=="0" (
	popd
	echo error: DTcli failed for %NAME% 1>&2
	call :build_cleanup
	set "BUILD_FAILED=1"
	exit /b 0
)
call "%DTCLI%" "%NAME%.dai" -c wav
set "DT_RC=%ERRORLEVEL%"
if not "%DT_RC%"=="0" (
	popd
	echo error: DTcli failed for %NAME% 1>&2
	call :build_cleanup
	set "BUILD_FAILED=1"
	exit /b 0
)
popd

if not exist "%DIR%\%NAME%.dai" (
	echo error: DTcli did not produce %DIR%\%NAME%.dai 1>&2
	call :build_cleanup
	set "BUILD_FAILED=1"
	exit /b 0
)
if not exist "%DIR%\%NAME%.wav" (
	echo error: DTcli did not produce %DIR%\%NAME%.wav 1>&2
	call :build_cleanup
	set "BUILD_FAILED=1"
	exit /b 0
)
move /y "%DIR%\%NAME%.dai" "%OUT_DIR%\%NAME%.dai" >nul
if errorlevel 1 (
	echo error: cannot write output for %NAME% 1>&2
	call :build_cleanup
	set "BUILD_FAILED=1"
	exit /b 0
)
move /y "%DIR%\%NAME%.wav" "%OUT_DIR%\%NAME%.wav" >nul
if errorlevel 1 (
	echo error: cannot write output for %NAME% 1>&2
	call :build_cleanup
	set "BUILD_FAILED=1"
	exit /b 0
)
call :build_cleanup
echo     -^> %OUT_DIR%\%NAME%.dai
echo     -^> %OUT_DIR%\%NAME%.wav
exit /b 0

:run_setup
set "SETUP_RC=0"
if not exist "%~1\setup.bat" exit /b 0
echo     setup: setup.bat
pushd "%~1"
call "setup.bat"
set "SETUP_RC=%ERRORLEVEL%"
popd
exit /b 0

:build_cleanup
if exist "%DIR%\%NAME%.prg" del /q "%DIR%\%NAME%.prg"
if exist "%DIR%\%NAME%.sbin" del /q "%DIR%\%NAME%.sbin"
if exist "%DIR%\%NAME%.dai" del /q "%DIR%\%NAME%.dai"
if exist "%DIR%\%NAME%.wav" del /q "%DIR%\%NAME%.wav"
if exist "%DIR%\metadata.json" del /q "%DIR%\metadata.json"
exit /b 0

:clean
if exist "%OUT_ROOT%\" (
	for %%F in ("%OUT_ROOT%\*.dai" "%OUT_ROOT%\*.wav") do if exist "%%~fF" del /q "%%~fF"
	for /d %%S in ("%OUT_ROOT%\*") do (
		for %%F in ("%%~fS\*.dai" "%%~fS\*.wav") do if exist "%%~fF" del /q "%%~fF"
	)
)
for %%B in (%PROJECT_DIRS%) do (
	if exist "%ROOT%\%%~B\" (
		call :clean_base "%ROOT%\%%~B"
	) else (
		call :clean_base "%%~B"
	)
)
goto finish

:clean_base
if exist "%~1\" (
	for /d %%D in ("%~1\*") do call :clean_project "%%~fD"
)
exit /b 0

:clean_project
set "PDIR=%~1"
for %%I in ("%PDIR%") do set "PNAME=%%~nxI"
for %%E in (prg sbin dai wav) do if exist "%PDIR%\%PNAME%.%%E" del /q "%PDIR%\%PNAME%.%%E"
if exist "%PDIR%\metadata.json" del /q "%PDIR%\metadata.json"
exit /b 0

:usage
echo Usage: build.bat [project ... ^| clean ^| -h ^| --help]
echo   Build every project in the PROJECT_DIRS directories when no project is given.
echo   PROJECT_DIRS defaults to "demo prog utility development".
echo   Output goes to %%BUILD_PATH%%\^<section^>^\^<project^>.dai and .wav
echo   BUILD_PATH defaults to .\dist
exit /b 0

:finish
if defined BUILD_FAILED exit /b 1
exit /b 0
