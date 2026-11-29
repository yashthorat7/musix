@echo off
setlocal enabledelayedexpansion

echo ========================================================
echo  Musix - Release Builder
echo ========================================================
echo.

cd /d "%~dp0\.."

set "INTERACTIVE=1"
if not "%~1"=="" (
    set "INPUT_VERSION=%~1"
    set "INTERACTIVE=0"
) else (
    set /p "INPUT_VERSION=Enter release version (e.g. 1.0.0): "
)
if "%INPUT_VERSION%"=="" (
    echo [ERROR] Version cannot be empty.
    exit /b 1
)

if /i "%INPUT_VERSION:~0,1%"=="v" (
    set "VERSION=%INPUT_VERSION:~1%"
) else (
    set "VERSION=%INPUT_VERSION%"
)

set "RELEASE_NAME=musix v%VERSION%"
set "RELEASE_DIR=installer\%RELEASE_NAME%"

echo.
echo [1/4] Updating project version to %VERSION% (%RELEASE_NAME%)...

call npm version "%VERSION%" --no-git-tag-version --allow-same-version >nul
if %errorlevel% neq 0 (
    echo [ERROR] Failed to update package.json version.
    exit /b %errorlevel%
)

powershell -NoProfile -ExecutionPolicy Bypass -Command "$v = $env:VERSION; $q = [char]34; $bt = [char]96; $utf8NoBom = New-Object System.Text.UTF8Encoding($false); $tauriPath = (Resolve-Path 'src-tauri\tauri.conf.json').Path; $tauri = [System.IO.File]::ReadAllText($tauriPath); $tauri = [regex]::Replace($tauri, ('(' + $q + 'version' + $q + '\s*:\s*' + $q + ')[^' + $q + ']+(' + $q + ')'), ('${1}' + $v + '${2}'), 1); [System.IO.File]::WriteAllText($tauriPath, $tauri, $utf8NoBom); $cargoPath = (Resolve-Path 'src-tauri\Cargo.toml').Path; $cargo = [System.IO.File]::ReadAllText($cargoPath); $cargo = [regex]::Replace($cargo, ('(?m)^(version\s*=\s*' + $q + ')[^' + $q + ']+(' + $q + ')'), ('${1}' + $v + '${2}'), 1); [System.IO.File]::WriteAllText($cargoPath, $cargo, $utf8NoBom); if (Test-Path 'README.md') { $readmePath = (Resolve-Path 'README.md').Path; $readme = [System.IO.File]::ReadAllText($readmePath); $readme = [regex]::Replace($readme, 'musix_[0-9]+\.[0-9]+\.[0-9]+(?:-[0-9A-Za-z.-]+)?_x64-setup\.exe', ('musix_' + $v + '_x64-setup.exe')); [System.IO.File]::WriteAllText($readmePath, $readme, $utf8NoBom); }; if (Test-Path 'RELEASE_NOTES.md') { $notesPath = (Resolve-Path 'RELEASE_NOTES.md').Path; $notes = [System.IO.File]::ReadAllText($notesPath); $notes = [regex]::Replace($notes, '(?m)^(# Musix v)[0-9]+\.[0-9]+\.[0-9]+(?:-[0-9A-Za-z.-]+)?', ('${1}' + $v)); $notes = [regex]::Replace($notes, ('(\*\*Tag:\*\*\s*' + $bt + 'v)[0-9]+\.[0-9]+\.[0-9]+(?:-[0-9A-Za-z.-]+)?(' + $bt + ')'), ('${1}' + $v + '${2}')); $notes = [regex]::Replace($notes, 'musix_[0-9]+\.[0-9]+\.[0-9]+(?:-[0-9A-Za-z.-]+)?_x64-setup\.exe', ('musix_' + $v + '_x64-setup.exe')); [System.IO.File]::WriteAllText($notesPath, $notes, $utf8NoBom); }"
if %errorlevel% neq 0 (
    echo [ERROR] Failed to update version files!
    exit /b %errorlevel%
)

echo.
echo [2/4] Building frontend assets with Vite...
call npm run build
if %errorlevel% neq 0 (
    echo [ERROR] Frontend build failed!
    exit /b %errorlevel%
)

echo.
echo [3/4] Compiling Tauri release binary and NSIS Installer...
call npm run tauri build -- --bundles nsis
if %errorlevel% neq 0 (
    echo [ERROR] Tauri build failed!
    exit /b %errorlevel%
)

echo.
echo [4/4] Packaging release assets into "%RELEASE_DIR%"...
if exist "installer" rmdir /s /q "installer"
mkdir "%RELEASE_DIR%"
mkdir "%RELEASE_DIR%\musix-portable"

copy /y "src-tauri\target\release\bundle\nsis\musix_%VERSION%_x64-setup.exe" "%RELEASE_DIR%\" >nul
if %errorlevel% neq 0 (
    echo [ERROR] Could not find NSIS installer for v%VERSION%!
    exit /b %errorlevel%
)

copy /y "src-tauri\target\release\musix.exe" "%RELEASE_DIR%\musix-portable\" >nul
copy /y "src-tauri\target\release\WebView2Loader.dll" "%RELEASE_DIR%\musix-portable\" >nul
powershell -NoProfile -ExecutionPolicy Bypass -Command "Compress-Archive -Path '%RELEASE_DIR%\musix-portable\*' -DestinationPath '%RELEASE_DIR%\musix-portable.zip' -Force"
rmdir /s /q "%RELEASE_DIR%\musix-portable"

echo.
echo ========================================================
echo  SUCCESS! Release ready: %CD%\%RELEASE_DIR%
echo  Files:
echo    - musix_%VERSION%_x64-setup.exe
echo    - musix-portable.zip
echo ========================================================
echo.
echo Next git steps:
echo   git add .
echo   git commit -m "release v%VERSION%"
echo   git tag -a v%VERSION% -m "Musix v%VERSION%"
echo   git push origin main --tags
echo.
if "%INTERACTIVE%"=="1" pause
