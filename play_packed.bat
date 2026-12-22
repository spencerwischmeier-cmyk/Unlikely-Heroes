@echo off
rem load599: pull, then play from a pack with compiled scripts (about 2.5 s sooner to the title than the project folder).
rem  - When the godot folder changed since the last pack (or there is no pack yet), the pack is rebuilt first:
rem      godot --headless --path godot --export-pack "PC Pack" build\game.pck
rem    The first build after an update also imports any new assets, so it can take a few minutes.
rem  - When it is the same, the last pack starts right away (o626: also after an update that leaves the game alone).
rem  - When the pack cannot be built, the game starts from the project folder as before.
rem Which Godot: the GODOT variable if it is set, else the first line of build\godot_path.txt, else "godot" on PATH.
rem Anything after play_packed.bat is passed on to the game.
setlocal EnableExtensions
cd /d "%~dp0"
if not defined GODOT if exist "build\godot_path.txt" set /p GODOT=<"build\godot_path.txt"
if not defined GODOT set "GODOT=godot"
if not defined PACK_PRESET set "PACK_PRESET=PC Pack"
set "PCK=%~dp0build\game.pck"
set "NEW=%~dp0build\game.new.pck"

rem A pull that stops on untracked .uid files (the export writes these caches; an update may bring the same ones)
rem removes only those and pulls again.
if not defined NO_PULL git pull --ff-only || (git clean -fq -- "*.uid" & git pull --ff-only)

set "HEAD="
for /f "delims=" %%h in ('git rev-parse --verify -q HEAD:godot 2^>nul') do set "HEAD=%%h"
set "LAST="
if exist "build\game.pck.head" set /p LAST=<"build\game.pck.head"
if exist "%PCK%" if defined HEAD if "%HEAD%"=="%LAST%" goto play

echo Building the game pack for %HEAD% ...
if not exist build mkdir build
if exist "build\game.pck.head" del /q "build\game.pck.head"
if exist "%NEW%" del /q "%NEW%"
"%GODOT%" --headless --path godot --export-pack "%PACK_PRESET%" "%NEW%" > "build\export.log" 2>&1
if errorlevel 1 goto folder
if not exist "%NEW%" goto folder
for %%f in ("%NEW%") do if %%~zf LSS 1000000 goto folder
move /y "%NEW%" "%PCK%" > nul || goto folder
if defined HEAD (>"build\game.pck.head" echo %HEAD%)

:play
"%GODOT%" --main-pack "%PCK%" %*
goto :eof

:folder
echo The pack could not be built (see build\export.log). Starting from the project folder instead.
if exist "%NEW%" del /q "%NEW%"
"%GODOT%" --path godot %*
