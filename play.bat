@echo off
:: Clean previous binary
if exist ascii_player.exe del /f /q ascii_player.exe

:: Compile with g++ and aggressive optimizations
g++ -std=c++17 ^
    -Ofast -march=native -flto -funroll-loops ^
    -ftree-vectorize -ftree-loop-distribute-patterns -ftree-loop-vectorize ^
    -fomit-frame-pointer -fno-exceptions -fstrict-aliasing -Wno-unused-result ^
    -floop-parallelize-all -ffast-math -fno-math-errno ^
    -fno-rounding-math -flifetime-dse -fbranch-target-load-optimize ^
    -fprefetch-loop-arrays ^
    src/read_ascii.cpp ^
    -o play_ascii.exe

:: Run program if build succeeded
if exist play_ascii.exe (
    echo --- Built play_ascii.exe ---
) else (
    echo Build failed.
)

@REM cmd /k
