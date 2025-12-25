@echo off
:: Clean previous binary
if exist tile_ascii.exe del /f /q tile_ascii.exe

:: Run the program after successful build
if exist tile_ascii.exe (
    echo.
    echo --- Running tile_ascii.exe ---
    echo.
    tile_ascii.exe
) else (
    echo Not Built.
)

cmd /k
