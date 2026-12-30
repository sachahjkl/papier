@echo off
rem Shortcut: build.bat [debug|release] is papiertool build.
rem Every other step: build\papiertool.exe <command> (help lists them).
cd /d "%~dp0"
if not exist build mkdir build
formula build --emit obj --target windows --collection trame=ext/trame/src --collection vendor=ext/trame/vendor tools\papiertool -o build\papiertool.obj
if errorlevel 1 exit /b 1
lld-link build\papiertool.obj kernel32.lib user32.lib advapi32.lib shell32.lib ws2_32.lib bcrypt.lib ole32.lib winhttp.lib shlwapi.lib ntdll.lib /SUBSYSTEM:CONSOLE /OUT:build\papiertool.exe
if errorlevel 1 exit /b 1
del /q build\papiertool.obj
build\papiertool.exe build %*
