@echo off
rem Makes the Bike the Hood models and saves them in assets\.
rem Double-click to make everything, or run from a command prompt with names:
rem     make_models.bat street
rem     make_models.bat lamp_post bench
rem     make_models.bat --list
rem If Blender isn't found, set BLENDER to its blender.exe, for example:
rem     set BLENDER=D:\Apps\Blender\blender.exe

setlocal enabledelayedexpansion
set "HERE=%~dp0"

if defined BLENDER goto run

for /f "delims=" %%B in ('where blender 2^>nul') do (
    set "BLENDER=%%B"
    goto run
)
rem Newest Blender in the usual install folders (the last one listed wins)
for /d %%D in ("%ProgramFiles%\Blender Foundation\Blender*") do (
    if exist "%%D\blender.exe" set "BLENDER=%%D\blender.exe"
)
if defined BLENDER goto run
for %%P in ("%ProgramFiles(x86)%\Steam\steamapps\common\Blender\blender.exe") do (
    if exist %%P set "BLENDER=%%~P"
)
if defined BLENDER goto run

echo Couldn't find Blender. Install it from https://www.blender.org/download/
echo or set BLENDER to the full path of blender.exe and run this again.
pause
exit /b 1

:run
echo Using "%BLENDER%"
"%BLENDER%" --background --factory-startup --python "%HERE%generate_models.py" -- %*
if errorlevel 1 (
    echo.
    echo Something went wrong. Scroll up to see the error.
)
pause
