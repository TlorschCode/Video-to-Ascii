@echo off
:: Clean extracted frames
if exist extracted_frames (
    cd extracted_frames
    del /f /q *.*
    cd ../
) else (
    mkdir extracted_frames
)

:: Compile and link CUDA + C++ code with aggressive optimizations
:: from project root; adjust include/lib paths to your OpenCV and CUDA installs

nvcc -std=c++17 ^
    -arch=sm_86 ^
    -Xcompiler "/O2 /Ob2 /MD" ^
    -use_fast_math ^
    -I lib\opencv\build\include ^
    src\process_video.cu ^
    -L lib\opencv\build\x64\vc16\lib ^
    -lopencv_world4120 ^
    -o process_video.exe

:: Run the program if build succeeded, passing command-line arguments
if exist process_video.exe (
    echo.
    echo --- Running process_video.exe with arguments ---
    echo.
    process_video.exe %*
) else (
    echo Build failed.
)

cmd /k
