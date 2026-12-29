@echo off
setlocal

set PARAMS=%*

call compile.bat %PARAMS%
if %errorlevel% neq 0 (
	exit /b %errorlevel%
)

.\gamei.exe

endlocal