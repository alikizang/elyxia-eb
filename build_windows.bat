@echo off
setlocal
echo ========================================================
echo   Compilation d'Elyxia EB pour Windows Release
echo ========================================================
echo.

:: S'assurer que les outils sont dans le PATH
set "PATH=C:\tools\flutter\bin;C:\tools\git\cmd;C:\tools\InnoSetup;%PATH%"

echo [1/3] Recuperation des dependances Flutter...
call flutter pub get
if %errorlevel% neq 0 (
    echo.
    echo [ERREUR] Echec lors de 'flutter pub get'.
    pause
    exit /b %errorlevel%
)

echo.
echo [2/3] Compilation de la version Release Windows...
call flutter build windows --release
if %errorlevel% neq 0 (
    echo.
    echo [ERREUR] Echec lors de la compilation Flutter Windows.
    pause
    exit /b %errorlevel%
)

echo.
echo [3/3] Creation de l'installeur Windows (.exe) avec Inno Setup...
if exist "C:\tools\InnoSetup\ISCC.exe" (
    "C:\tools\InnoSetup\ISCC.exe" windows_installer.iss
    if %errorlevel% equ 0 (
        echo.
        echo Installeur cree avec succes dans :
        echo   build\windows\installer\Elyxia_EB_Setup.exe
    ) else (
        echo [ATTENTION] La creation de l'installeur a echoue, mais les binaires Release sont prets.
    )
)

echo.
echo ========================================================
echo   Compilation terminee avec succes !
echo   - Binaires Release : build\windows\x64\runner\Release\
echo   - Installeur Setup : build\windows\installer\Elyxia_EB_Setup.exe
echo ========================================================
pause
