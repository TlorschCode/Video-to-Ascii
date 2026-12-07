@echo off
setlocal
cd /d "%~dp0"

set "VS_VCVARS=%ProgramFiles%\Microsoft Visual Studio\2022\Community\VC\Auxiliary\Build\vcvars64.bat"
if not exist "%VS_VCVARS%" (
    echo Visual Studio 2022 C++ tools not found: "%VS_VCVARS%"
    exit /b 1
)
call "%VS_VCVARS%" >nul
if errorlevel 1 (
    echo Failed to initialize the Visual Studio C++ environment.
    exit /b 1
)
set "PATH=%CD%\lib\opencv\build\x64\vc16\bin;%PATH%"

set "VIDEO_PATH=%~1"
if not defined VIDEO_PATH set "VIDEO_PATH=src\assets\rickroll.mp4"
if not exist "%VIDEO_PATH%" (
    echo Video file not found: "%VIDEO_PATH%"
    echo Usage: %~nx0 [video-path] [scaleX scaleY]
    exit /b 1
)
if not "%~2"=="" if "%~3"=="" (
    echo Provide both scaleX and scaleY, or neither.
    echo Usage: %~nx0 [video-path] [scaleX scaleY]
    exit /b 1
)
if "%~2"=="" if not "%~3"=="" (
    echo Provide both scaleX and scaleY, or neither.
    echo Usage: %~nx0 [video-path] [scaleX scaleY]
    exit /b 1
)
if not "%~4"=="" (
    echo Too many arguments.
    echo Usage: %~nx0 [video-path] [scaleX scaleY]
    exit /b 1
)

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
