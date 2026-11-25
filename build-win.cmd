@echo off
rem Paths are relative to this script, so the tree can live anywhere.
set ROOT=%~dp0
set ROOT=%ROOT:~0,-1%
set TK=%ROOT%\.cuda-toolkit-win\nvidia\cu13
call "C:\Program Files\Microsoft Visual Studio\2022\Professional\Common7\Tools\VsDevCmd.bat" -arch=x64 -no_logo || exit /b 1
set PATH=%TK%\bin\x86_64;%PATH%
rem Sanity check: this toolkit's ptxas must assemble the sm_120a FP4 conversions the kernels use (CUDA 13.4+).
"%TK%\bin\nvcc.exe" -gencode arch=compute_120a,code=sm_120a -c "%ROOT%\native\tools\win\cvttest.cu" -o "%TEMP%\ingine-cvttest.obj" || exit /b 1
echo CVT OK
cmake -S "%ROOT%\native" -B "%ROOT%\native\build-win" -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_CUDA_ARCHITECTURES=120a "-DCMAKE_CUDA_COMPILER=%TK%\bin\nvcc.exe" "-DCUDAToolkit_ROOT=%TK%" -DINGINE_BUILD_TESTS=OFF -DINGINE_BUILD_APPS=ON || exit /b 1
cmake --build "%ROOT%\native\build-win"
