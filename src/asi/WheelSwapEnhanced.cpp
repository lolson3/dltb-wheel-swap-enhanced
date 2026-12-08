#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <bcrypt.h>

#include <array>
#include <cstring>
#include <cwchar>

namespace {

constexpr wchar_t gameDll[] = L"gamedll_ph_x64_rwdi.dll";
constexpr wchar_t logName[] = L"WheelSwapEnhanced.log";
constexpr std::array<UCHAR, 32> stockHash{
    0x4F, 0x42, 0x15, 0x09, 0xF2, 0x88, 0x81, 0xC4,
    0xDD, 0x8A, 0x74, 0x4C, 0x06, 0xD5, 0xCC, 0xAB,
    0x28, 0x01, 0x74, 0x22, 0x22, 0x48, 0x09, 0x81,
    0x4E, 0xEA, 0xEF, 0x12, 0x7D, 0xD0, 0x75, 0xA1
};
constexpr std::array<BYTE, 5> noOperation{0x90, 0x90, 0x90, 0x90, 0x90};

// Loaded .text addresses for Steam build 26402545. The legacy installer uses file offsets.
struct CallSite {
    DWORD rva;
    std::array<BYTE, 5> original;
};
constexpr std::array<CallSite, 2> callSites{{
    {0x01B14D49, {0xE8, 0x52, 0xD7, 0x25, 0xFF}}, // Wheel opens.
    {0x01A72BE9, {0xE8, 0xB2, 0xF8, 0x2F, 0xFF}}, // Wheel closes.
}};

void Log(const char* message)
{
    OutputDebugStringA(message);

    HMODULE plugin = nullptr;
    if (!GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS |
                            GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT,
                            reinterpret_cast<LPCWSTR>(&stockHash), &plugin)) {
        return;
    }
    wchar_t path[MAX_PATH]{};
    const DWORD length = GetModuleFileNameW(plugin, path, ARRAYSIZE(path));
    if (!length || length >= ARRAYSIZE(path)) {
        return;
    }
    wchar_t* filename = wcsrchr(path, L'\\');
    if (!filename || wcscpy_s(filename + 1, ARRAYSIZE(path) - (filename + 1 - path), logName)) {
        return;
    }
    HANDLE file = CreateFileW(path, FILE_APPEND_DATA, FILE_SHARE_READ | FILE_SHARE_WRITE,
                              nullptr, OPEN_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
    if (file != INVALID_HANDLE_VALUE) {
        DWORD written = 0;
        WriteFile(file, message, static_cast<DWORD>(strlen(message)), &written, nullptr);
        CloseHandle(file);
    }
}

bool IsStockBuild(HMODULE module)
{
    wchar_t path[MAX_PATH]{};
    const DWORD length = GetModuleFileNameW(module, path, ARRAYSIZE(path));
    if (!length || length >= ARRAYSIZE(path)) {
        return false;
    }
    HANDLE file = CreateFileW(path, GENERIC_READ, FILE_SHARE_READ, nullptr, OPEN_EXISTING,
                              FILE_ATTRIBUTE_NORMAL, nullptr);
    if (file == INVALID_HANDLE_VALUE) {
        return false;
    }

    std::array<UCHAR, stockHash.size()> digest{};
    bool matches = false;
    LARGE_INTEGER lengthOnDisk{};
    if (GetFileSizeEx(file, &lengthOnDisk) && lengthOnDisk.QuadPart == 62091840) {
        HANDLE mapping = CreateFileMappingW(file, nullptr, PAGE_READONLY, 0, 0, nullptr);
        if (mapping) {
            auto* bytes = static_cast<PUCHAR>(MapViewOfFile(mapping, FILE_MAP_READ, 0, 0, 0));
            if (bytes) {
                matches = BCryptHash(BCRYPT_SHA256_ALG_HANDLE, nullptr, 0, bytes,
                                     static_cast<ULONG>(lengthOnDisk.QuadPart), digest.data(),
                                     static_cast<ULONG>(digest.size())) == 0 && digest == stockHash;
                UnmapViewOfFile(bytes);
            }
            CloseHandle(mapping);
        }
    }
    CloseHandle(file);
    return matches;
}

void ApplyMovementPatch(HMODULE module)
{
    if (!IsStockBuild(module)) {
        Log("Wheel Swap Enhanced: movement skipped. Stock Steam build 26402545 is required.\r\n");
        return;
    }

    auto* base = reinterpret_cast<BYTE*>(module);
    for (const auto& site : callSites) {
        if (memcmp(base + site.rva, site.original.data(), site.original.size()) != 0) {
            Log("Wheel Swap Enhanced: movement skipped. A wheel instruction was already changed.\r\n");
            return;
        }
    }

    std::array<DWORD, callSites.size()> previousProtection{};
    size_t writableSites = 0;
    for (const auto& site : callSites) {
        if (!VirtualProtect(base + site.rva, site.original.size(), PAGE_EXECUTE_READWRITE,
                            &previousProtection[writableSites])) {
            break;
        }
        ++writableSites;
    }

    const bool ready = writableSites == callSites.size();
    bool flushed = false;
    if (ready) {
        for (const auto& site : callSites) {
            memcpy(base + site.rva, noOperation.data(), noOperation.size());
        }
        flushed = true;
        for (const auto& site : callSites) {
            if (!FlushInstructionCache(GetCurrentProcess(), base + site.rva, site.original.size())) {
                flushed = false;
            }
        }
        if (!flushed) {
            for (const auto& site : callSites) {
                memcpy(base + site.rva, site.original.data(), site.original.size());
                FlushInstructionCache(GetCurrentProcess(), base + site.rva, site.original.size());
            }
        }
    }

    while (writableSites) {
        const auto index = --writableSites;
        const auto& site = callSites[index];
        DWORD unused = 0;
        if (!VirtualProtect(base + site.rva, site.original.size(), previousProtection[index], &unused)) {
            Log("Wheel Swap Enhanced: could not restore a code page's protection.\r\n");
        }
    }

    Log(ready && flushed
        ? "Wheel Swap Enhanced: movement patch applied for Steam build 26402545.\r\n"
        : "Wheel Swap Enhanced: movement skipped. Could not update both wheel instructions.\r\n");
}

DWORD WINAPI WaitForGameDll(void*)
{
    const ULONGLONG deadline = GetTickCount64() + 30000;
    do {
        if (HMODULE module = GetModuleHandleW(gameDll)) {
            ApplyMovementPatch(module);
            return 0;
        }
        Sleep(25);
    } while (GetTickCount64() < deadline);

    Log("Wheel Swap Enhanced: movement skipped. Game DLL did not load within 30 seconds.\r\n");
    return 0;
}

} // namespace

extern "C" __declspec(dllexport) void InitializeASI()
{
    static LONG initialized = 0;
    if (InterlockedExchange(&initialized, 1) != 0) {
        return;
    }
    if (HMODULE module = GetModuleHandleW(gameDll)) {
        ApplyMovementPatch(module);
        return;
    }
    HANDLE worker = CreateThread(nullptr, 0, WaitForGameDll, nullptr, 0, nullptr);
    if (worker) {
        CloseHandle(worker);
    } else {
        Log("Wheel Swap Enhanced: movement skipped. Could not start initialization.\r\n");
    }
}
