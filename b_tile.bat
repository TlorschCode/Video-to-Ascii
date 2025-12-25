@echo off
:: Clean previous binary
if exist tile_ascii.exe del /f /q tile_ascii.exe

:: Compile and link CUDA + C++ code
nvcc -std=c++17 ^
    -arch=sm_86 ^
    -I lib\opencv\build\include ^
    -I lib\stb ^
    -Xcompiler "/O2 /Ob2 /MD /EHsc" ^
    -use_fast_math ^
    src\create_ascii.cu ^
    -L lib\opencv\build\x64\vc16\lib ^
    -lopencv_world4120 ^
    -o tile_ascii.exe

:: Run the program after successful build
if exist tile_ascii.exe (
    echo.
    echo --- Running tile_ascii.exe ---
    echo.
    tile_ascii.exe
) else (
    echo Build failed.
)

cmd /k
