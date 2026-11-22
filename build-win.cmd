@echo off
set TK=L:\opencode\inkling-2-mini-abliterated-ingine\.cuda-toolkit-win\nvidia\cu13
call "C:\Program Files\Microsoft Visual Studio\2022\Professional\Common7\Tools\VsDevCmd.bat" -arch=x64 -no_logo || exit /b 1
set PATH=%TK%\bin\x86_64;%PATH%
"%TK%\bin\nvcc.exe" -gencode arch=compute_120a,code=sm_120a -c C:\Users\george\AppData\Local\Temp\opencode\cvttest.cu -o C:\Users\george\AppData\Local\Temp\opencode\cvttest.obj || exit /b 1
echo CVT OK
cmake -S native -B native\build-win -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_CUDA_ARCHITECTURES=120a "-DCMAKE_CUDA_COMPILER=%TK%\bin\nvcc.exe" "-DCUDAToolkit_ROOT=%TK%" -DINGINE_BUILD_TESTS=OFF -DINGINE_BUILD_APPS=ON || exit /b 1
cmake --build native\build-win
