@echo off
set TK=L:\opencode\inkling-2-mini-abliterated-ingine\.cuda-toolkit-win\nvidia\cu13
set PATH=%TK%\bin\x86_64;%PATH%
cd /d L:\opencode\inkling-2-mini-abliterated-ingine
native\build-win\apps\bench\ingine-bench.exe --model-dir models\Inkling-2-Mini ^
  --ablation models\Inkling-2-Mini\inkling-2-mini-abliterated.safetensors ^
  --dense-fp8 --kv-fp8 --spec --tokens 1024 --runs 6 --long-prompt 20000
