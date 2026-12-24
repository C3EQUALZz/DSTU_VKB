#include <windows.h>
#include <stdio.h>
int main(void) {
    const char* keyPath = "Software\\WOW6432Node\\Crack7";
    HKEY hKey = NULL;
    DWORD value = 10;
    LONG rc = RegOpenKeyExA(HKEY_LOCAL_MACHINE, keyPath, 0, KEY_SET_VALUE, &hKey);
    if (rc == ERROR_SUCCESS) {
        rc = RegSetValueExA(hKey, "Crack7", 0, REG_DWORD, (const BYTE*)&value, sizeof(value));
        RegCloseKey(hKey);
    }
    if (rc == ERROR_SUCCESS) {
        printf("Registry HKLM\\%s\\Crack7 set to 10\n", keyPath);
    } else {
        printf("Failed to modify registry, error %ld\n", rc);
    }
    fflush(stdout);
    Sleep(1500);
    char cmd[] = "C:\\Lab5\\Lab_5_2.exe";
    STARTUPINFOA si; PROCESS_INFORMATION pi;
    ZeroMemory(&si, sizeof(si)); si.cb = sizeof(si);
    ZeroMemory(&pi, sizeof(pi));
    if (CreateProcessA(NULL, cmd, NULL, NULL, FALSE, 0, NULL, "C:\\Lab5", &si, &pi)) {
        printf("Launched %s\n", cmd);
        fflush(stdout);
        Sleep(12000);
        CloseHandle(pi.hThread);
        CloseHandle(pi.hProcess);
    } else {
        printf("CreateProcess failed: %lu\n", GetLastError());
    }
    return 0;
}
