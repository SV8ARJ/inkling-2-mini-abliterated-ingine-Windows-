@echo off
set TK=L:\opencode\inkling-2-mini-abliterated-ingine\.cuda-toolkit-win\nvidia\cu13
set PATH=%TK%\bin\x86_64;%PATH%
cd /d L:\opencode\inkling-2-mini-abliterated-ingine
native\build-win\apps\serve\ingine-serve.exe --model-dir models\Inkling-2-Mini --engine ^
  --ablation models\Inkling-2-Mini\inkling-2-mini-abliterated.safetensors ^
  --dense-fp8 --kv-fp8 --spec --max-ctx 262144 --host 127.0.0.1 --port 8003
