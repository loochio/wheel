@echo off
setlocal

cd /d "%~dp0"

set "SRC=src/main.c src/core/engine.c src/core/net.c"
set "OUTDIR=build\web"
set "OUT=%OUTDIR%\index.html"

if not exist "%OUTDIR%" mkdir "%OUTDIR%"

call emcc -Wall -Wextra -Wno-unused-parameter -g %SRC% -o "%OUT%" -sUSE_SDL=2 -sUSE_SDL_IMAGE=2 -sSDL2_IMAGE_FORMATS=png --preload-file assets
if errorlevel 1 (
	echo.
	echo Build failed.
	pause
	exit /b 1
)

echo.
echo Build complete: %OUT%
call emrun "%OUT%"
