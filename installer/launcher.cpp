// Start the unmodified Windows VICE executable with the same drive and
// control settings as tools/stress.py --tier dungeon --play.
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <shlobj.h>
#include <filesystem>
#include <fstream>
#include <string>

namespace fs = std::filesystem;

static int fail(const wchar_t* message) {
    MessageBoxW(nullptr, message, L"DaemonC64", MB_OK | MB_ICONERROR);
    return 1;
}

static std::wstring quote(const fs::path& path) {
    return L"\"" + path.native() + L"\"";
}

// GTK creates helper windows before it maps the emulator. Look only at
// the new child's visible, unowned application windows. Never focus an
// unrelated VICE session or a hidden window behind a modal dialog.
struct ViceWindow {
    DWORD pid;
    HWND handle;
};

static BOOL CALLBACK findViceWindow(HWND window, LPARAM param) {
    auto& match = *reinterpret_cast<ViceWindow*>(param);
    DWORD pid = 0;
    GetWindowThreadProcessId(window, &pid);
    if (pid != match.pid || !IsWindowVisible(window) || !IsWindowEnabled(window) ||
        IsIconic(window) || GetWindow(window, GW_OWNER) ||
        (GetWindowLongPtrW(window, GWL_EXSTYLE) & (WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE)))
        return TRUE;

    RECT area{};
    if (!GetClientRect(window, &area) || area.right < 200 || area.bottom < 150)
        return TRUE;
    match.handle = window;
    return FALSE;
}

static const char* requestStartupFocus(const PROCESS_INFORMATION& child, HWND previous) {
    // Windows controls foreground permission. Give VICE a chance to
    // activate normally first, including its switch to fullscreen.
    AllowSetForegroundWindow(child.dwProcessId);
    HWND candidate = nullptr;
    for (int poll = 0; poll < 100; ++poll) {
        if (WaitForSingleObject(child.hProcess, 75) != WAIT_TIMEOUT)
            return "emulator stopped";
        ViceWindow match{child.dwProcessId, nullptr};
        EnumWindows(findViceWindow, reinterpret_cast<LPARAM>(&match));
        if (match.handle && candidate == match.handle) {
            HWND active = GetForegroundWindow();
            if (active == candidate)
                return "already active";
            // Respect a switch to another application during startup.
            // Start or Setup may have closed its own window meanwhile.
            if (active && active != previous && IsWindow(previous))
                return "foreground changed";
            if (SetForegroundWindow(candidate))
                return "activated";

            // A background launch can be denied. Prompt via the taskbar
            // once, never loop on activation or simulate user input.
            FLASHWINFO flash{sizeof(FLASHWINFO), candidate, FLASHW_TRAY, 3, 0};
            FlashWindowEx(&flash);
            return "activation declined";
        }
        candidate = match.handle;
    }
    return "no visible game window within 7.5 seconds";
}

int WINAPI wWinMain(HINSTANCE, HINSTANCE, PWSTR arguments, int) {
    const HWND previous = GetForegroundWindow();
    const bool windowed = lstrcmpiW(arguments, L"--windowed") == 0;
    // Remain alive until VICE exits. This also lets Inno detect a running
    // game before replacing files and keeps two sessions off the same save.
    HANDLE game = CreateMutexW(nullptr, FALSE, L"Local\\DaemonC64.Game");
    if (!game || GetLastError() == ERROR_ALREADY_EXISTS)
        return fail(L"Cannot start another session. Close DaemonC64 and try again.");

    wchar_t exe[32768];
    DWORD length = GetModuleFileNameW(nullptr, exe, ARRAYSIZE(exe));
    if (!length || length == ARRAYSIZE(exe))
        return fail(L"Windows could not locate the DaemonC64 folder.");
    const auto app = fs::path(exe).parent_path();
    const auto vice = app / L"GTK3VICE-3.8-win64" / L"bin" / L"x64sc.exe";
    const auto program = app / L"DaemonC64.prg";
    const auto config = app / L"vice.ini";
    std::error_code error;
    if (!fs::is_regular_file(vice, error) || !fs::is_regular_file(program, error) ||
        !fs::is_regular_file(config, error))
        return fail(L"Game files are missing. Run DaemonC64 Setup again to repair them.");

    PWSTR local = nullptr;
    if (FAILED(SHGetKnownFolderPath(FOLDERID_LocalAppData, 0, nullptr, &local)))
        return fail(L"Windows could not locate your Local AppData folder.");
    const auto data = fs::path(local) / L"DaemonC64";
    CoTaskMemFree(local);
    const auto saves = data / L"Saves";
    fs::create_directories(saves, error);
    if (error)
        return fail(L"Could not create the DaemonC64 save folder in Local AppData.");

    // Pass absolute paths directly to CreateProcess, without a shell or PATH
    // lookup. The private config keeps the player's own VICE settings intact.
    std::wstring command = quote(vice) + L" -config " + quote(config) +
        L" +saveres -debugcart -logfile " + quote(data / L"vice.log") +
        L" +drive8truedrive -virtualdev8 -device8 1 -fs8 " + quote(saves) +
        L" -model ntsc -speed 100 +warp -autostartprgmode 1"
        L" -controlport1device 3 -mouse -sound";
    command += windowed ? L" +VICIIfull" : L" -VICIIfull +fullscreen-decorations";
    command += L" -autostart " + quote(program);
    STARTUPINFOW startup{};
    startup.cb = sizeof(startup);
    PROCESS_INFORMATION child{};
    if (!CreateProcessW(vice.c_str(), command.data(), nullptr, nullptr, FALSE, 0,
                        nullptr, vice.parent_path().c_str(), &startup, &child))
        return fail(L"Could not start VICE 3.8. Run DaemonC64 Setup again to repair it.");

    CloseHandle(child.hThread);
    const char* focus = requestStartupFocus(child, previous);
    // A short local diagnostic for startup reports. Do not record any
    // window names, paths or input from the player's desktop.
    std::ofstream(data / L"startup.log")
        << "Mode: " << (windowed ? "windowed" : "fullscreen")
        << "\nStartup focus: " << focus << '\n';
    WaitForSingleObject(child.hProcess, INFINITE);
    DWORD result = 1;
    GetExitCodeProcess(child.hProcess, &result);
    CloseHandle(child.hProcess);
    CloseHandle(game);
    if (result)
        return fail(L"VICE stopped unexpectedly. See %LOCALAPPDATA%\\DaemonC64\\vice.log.");
    return 0;
}
