@echo off
cd /d "%~dp0"
start "" "%~dp0tools\Godot_v4.8-stable_win64.exe" --editor --path "%~dp0."
