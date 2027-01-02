@echo off
setlocal

set "CYGBIN=C:\cygwin64\bin"

set "SRC=src/*.c src/core/*.c"
set "OUT=main"

"%CYGBIN%\bash.exe" -lc "cd \"$(cygpath -u '%~dp0')\" && gcc -Wall -Wextra -Wno-unused-parameter -g -o '%OUT%.exe' %SRC% -lSDL2_image -lSDL2 && './%OUT%.exe'"

echo.
echo Exit code: %ERRORLEVEL%
exit /b %ERRORLEVEL%