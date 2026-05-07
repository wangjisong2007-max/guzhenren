@echo off
cd /d "%~dp0"
title GuZhenRen AI Server
echo ============================================
echo   GuZhenRen - Local AI Server
echo ============================================
echo.
if not exist "llama\llama-server.exe" (
    echo [ERROR] llama-server.exe not found!
    echo Path: %cd%\llama\llama-server.exe
    pause
    exit /b 1
)
if not exist "llama\models\qwen2.5-1.5b-instruct-q4_k_m.gguf" (
    echo [ERROR] Model file not found!
    echo Path: %cd%\llama\models\qwen2.5-1.5b-instruct-q4_k_m.gguf
    pause
    exit /b 1
)
echo [INFO] Starting AI server...
echo [INFO] Loading model, please wait 10-30 seconds...
echo [INFO] Service URL: http://127.0.0.1:8080
echo.
echo Keep this window open while playing.
echo ============================================
echo.
llama\llama-server.exe -m llama\models\qwen2.5-1.5b-instruct-q4_k_m.gguf -c 2048 --ctx-size 1024 --threads 4 --host 127.0.0.1 --port 8080
echo.
echo [INFO] AI server stopped.
pause