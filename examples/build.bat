@echo on
setlocal

set ODIN=odin
set EXAMPLE=simple

if not "%~1"=="" (
	set "EXAMPLE=%~1"
)

%ODIN% run %EXAMPLE% -vet-semicolon -vet-cast -vet-unused-imports -collection:resources=resources -o:none -integer-division-by-zero:trap -debug