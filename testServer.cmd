@echo off
setlocal
TITLE INKLING-INGINE-LoopCD Tests

rem Set EXPERIMENT to one of these ten configurations:
rem  1. Plain:                 leave EXPERIMENT empty
rem  2. DSpark:                --spec
rem  3. Logit lens, pass 1:    --loop-cd --loop-cd-pass 1
rem  4. Logit lens, pass 2:    --loop-cd --loop-cd-pass 2
rem  5. Lens, pass 1 + DSpark: --loop-cd --loop-cd-pass 1 --spec
rem  6. Lens, pass 2 + DSpark: --loop-cd --loop-cd-pass 2 --spec
rem  7. Replay, pass 1:        --loop-cd --loop-cd-replay --loop-cd-pass 1
rem  8. Replay, pass 2:        --loop-cd --loop-cd-replay --loop-cd-pass 2
rem  9. Replay, pass 1 + spec: --loop-cd --loop-cd-replay --loop-cd-pass 1 --spec
rem 10. Replay, pass 2 + spec: --loop-cd --loop-cd-replay --loop-cd-pass 2 --spec
rem Vision is on by default. Append --no-vision to EXPERIMENT for text-only testing.
rem The expert always runs all three passes.
rem Pass 1 is the default. DSpark threshold: 0.8 default, 0 widest, 1 narrowest.

rem set "EXPERIMENT=--loop-cd --loop-cd-pass 2 --spec --spec-threshold 0.8"
set "EXPERIMENT=--loop-cd --loop-cd-replay --loop-cd-pass 2 --spec --spec-threshold 0.8"

set "INGINE_HOME=L:\bin\ingine"
set "MODEL_DIR=%INGINE_HOME%\models\Inkling-2-Mini"
set "PATH=%INGINE_HOME%;%PATH%"

"%~dp0native\build-win\apps\serve\ingine-serve.exe" --engine ^
  --model-dir "%MODEL_DIR%" --model-id G-INKLING-FREE-INGINE ^
  --ablation "%MODEL_DIR%\inkling-2-mini-abliterated.safetensors" ^
  --dense-fp8 --kv-fp8 --max-ctx 262000 --park-ram-mb 20480 --default-stream-usage ^
  --temperature 1 --top-p 1 --top-k 0 ^
  --host 127.0.0.1 --port 11435 %EXPERIMENT%
exit /b %errorlevel%
