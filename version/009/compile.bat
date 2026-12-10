@echo off
setlocal

set PARAMS=%*

E:\dev\jai\jai-beta-3-001\jai\bin\jai.exe .\build.jai - %PARAMS%

if %errorlevel% neq 0 (
	echo Compilation failed
	exit /b %errorlevel%
)

echo ~~~~~~~~~~~~~~~~~~~~~~~~
echo 	Successful Compile
echo ~~~~~~~~~~~~~~~~~~~~~~~~

endlocal