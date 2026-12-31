#include <windows.h>
#include <stdio.h>

int wmain(int argc, wchar_t **argv)
{
    int failed = 0;
    for (int i = 1; i < argc; i++) {
        HMODULE module = LoadLibraryExW(argv[i], NULL, LOAD_WITH_ALTERED_SEARCH_PATH);
        if (module) {
            wprintf(L"ok   %ls\n", argv[i]);
        } else {
            wprintf(L"FAIL %ls (error %lu)\n", argv[i], GetLastError());
            failed = 1;
        }
    }
    return failed || argc < 2;
}
