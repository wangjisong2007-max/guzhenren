@echo off
setlocal enabledelayedexpansion
title GuZhenRen - AI System Diagnostic Tool
echo ============================================
echo   GuZhenRen - AI System Diagnostics
echo ============================================
echo.

set "MODEL_DIR=llama\models"
set "LLAMA_EXE=llama\llama-server.exe"
set "MODEL_FILE=llama\models\qwen2.5-1.5b-instruct-q4_k_m.gguf"
set "PORT=8080"

echo [1/6] Checking llama-server.exe...
if exist "%LLAMA_EXE%" (
    echo   [OK] %LLAMA_EXE% found.
) else (
    echo   [MISSING] %LLAMA_EXE% not found!
    echo   Download llama.cpp from: https://github.com/ggerganov/llama.cpp/releases
    echo   Extract llama-server.exe to: %cd%\%LLAMA_EXE%
    echo.
)

echo [2/6] Checking model file...
if exist "%MODEL_FILE%" (
    for %%A in ("%MODEL_FILE%") do echo   [OK] %MODEL_FILE% found ^(%%~zA bytes^)
) else (
    echo   [MISSING] %MODEL_FILE% not found!
    echo   Download qwen2.5-1.5b-instruct-q4_k_m.gguf from HuggingFace
    echo   Place it in: %cd%\%MODEL_DIR%\
    echo.
)

echo [3/6] Checking port %PORT%...
for /f "tokens=5" %%a in ('netstat -ano ^| findstr ":%PORT% " 2^>nul') do (
    set "PID=%%a"
    goto :port_found
)
goto :port_free

:port_found
echo   [WARNING] Port %PORT% is already in use! (PID: !PID!)
for /f "tokens=1" %%b in ('tasklist /fi "PID eq !PID!" /fo csv /nh 2^>nul') do (
    echo   Process using port: %%b
)
echo   If it's llama-server.exe, server is already running - no action needed.
echo   If it's another app, stop it or change the port in start_ai_server.bat.
goto :port_done

:port_free
echo   [OK] Port %PORT% is free.

:port_done
echo.

echo [4/6] Checking VC++ Redistributable (x64)...
reg query "HKLM\SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64" > nul 2>&1
if %errorlevel% equ 0 (
    echo   [OK] VC++ Redistributable x64 appears installed.
) else (
    reg query "HKLM\SOFTWARE\WOW6432Node\Microsoft\VisualStudio\14.0\VC\Runtimes\x64" > nul 2>&1
    if %errorlevel% equ 0 (
        echo   [OK] VC++ Redistributable x64 (WOW6432Node) appears installed.
    ) else (
        echo   [WARNING] VC++ Redistributable x64 may not be installed.
        echo   If llama-server.exe fails to start, download from:
        echo   https://aka.ms/vs/17/release/vc_redist.x64.exe
    )
)
echo.

echo [5/6] Checking working directory (no spaces or CJK chars)...
set "CURDIR=%cd%"
echo   Current directory: !CURDIR!

:: Check for spaces
echo !CURDIR! | findstr /C:" " > nul
if %errorlevel% equ 0 (
    set "PATH_ISSUE=1"
    echo   [WARNING] Path contains spaces!
)

:: Check for Chinese/CJK characters using PowerShell
powershell -Command "exit ([regex]::IsMatch('%cd%', '[一-鿿㐀-䶿]'))" 2>nul
if %errorlevel% equ 1 (
    set "PATH_ISSUE=1"
    echo   [WARNING] Path contains Chinese characters!
)

if "!PATH_ISSUE!"=="1" (
    echo   This may cause issues with llama.cpp model loading.
    echo   Consider moving to a path without spaces or Chinese characters.
    echo   For example: F:\guzhenren\
) else (
    echo   [OK] Path has no spaces or Chinese characters.
)
echo.

echo [6/6] System resources check...
for /f "tokens=2 delims==" %%a in ('wmic OS get TotalVisibleMemorySize /value 2^>nul') do set "TOTAL_RAM=%%a"
for /f "tokens=2 delims==" %%a in ('wmic OS get FreePhysicalMemory /value 2^>nul') do set "FREE_RAM=%%a"
if defined TOTAL_RAM (
    set /a TOTAL_RAM_GB=!TOTAL_RAM! / 1024 / 1024 + 1
    echo   Total RAM: ~!TOTAL_RAM_GB! GB
)
if defined FREE_RAM (
    set /a FREE_RAM_MB=!FREE_RAM! / 1024
    if !FREE_RAM_MB! LSS 500 (
        echo   [WARNING] Free memory low (~!FREE_RAM_MB! MB). AI model may not load.
    ) else (
        echo   [OK] Free memory adequate (~!FREE_RAM_MB! MB available).
    )
)
echo.

echo ============================================
echo   Diagnostic complete.
echo ============================================
echo.
echo If all checks passed, run: start_ai_server.bat
echo If checks failed, see messages above for fixes.
echo.
pause
