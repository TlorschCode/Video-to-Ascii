@echo off
:: Clean extracted frames
if exist extracted_frames (
    cd extracted_frames
    del /f /q *.*
    cd ../
) else (
    mkdir extracted_frames
)

:: Run the program if build succeeded, passing command-line arguments
if exist process_video.exe (
    echo.
    echo --- Running process_video.exe with arguments ---
    echo.
    process_video.exe %*
) else (
    echo Not Built.
)

cmd /k
