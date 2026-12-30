// Start the unmodified Windows VICE executable with the same drive and
// control settings as tools/stress.py --tier dungeon --play.
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <shellapi.h>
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

static const char* requestStartupFocus(const PROCESS_INFORMATION& child, HWND previous,
                                       HWND& gameWindow) {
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
            gameWindow = candidate;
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
            // once and leave the desktop pointer alone until selected.
            FLASHWINFO flash{sizeof(FLASHWINFO), candidate, FLASHW_TRAY, 3, 0};
            FlashWindowEx(&flash);
            return "activation declined";
        }
        candidate = match.handle;
    }
    return "no visible game window within 7.5 seconds";
}

// A successful activation request isn't proof of keyboard focus. Check the
// input queue of the actual C64 window after GTK finishes changing modes.
static bool hasGameFocus(HWND window, DWORD childPid) {
    DWORD pid = 0;
    const DWORD thread = GetWindowThreadProcessId(window, &pid);
    GUITHREADINFO info{};
    info.cbSize = sizeof(info);
    return thread && pid == childPid && GetForegroundWindow() == window &&
           IsWindowEnabled(window) && !IsIconic(window) &&
           GetGUIThreadInfo(thread, &info) && info.hwndActive == window &&
           info.hwndFocus && GetAncestor(info.hwndFocus, GA_ROOT) == window &&
           !(info.flags & (GUI_INMENUMODE | GUI_INMOVESIZE | GUI_POPUPMENUMODE));
}

static bool grabEnabled(HWND window) {
    // GTK3 VICE 3.8 appends a release hint when capture is on. Respect a
    // player who has already used Alt+M during the startup handoff.
    wchar_t title[256]{};
    GetWindowTextW(window, title, ARRAYSIZE(title));
    return wcsstr(title, L"mouse grab") != nullptr;
}

static const char* captureAtFirstFocus(const PROCESS_INFORMATION& child, HWND window) {
    // A game launched from the background may wait for the player to
    // select its taskbar button. Never request foreground a second time.
    unsigned stable = 0;
    while (WaitForSingleObject(child.hProcess, 75) == WAIT_TIMEOUT) {
        if (!IsWindow(window))
            return "window closed";
        if (!hasGameFocus(window, child.dwProcessId) ||
            (GetAsyncKeyState(VK_MENU) & 0x8000) ||
            (GetAsyncKeyState(VK_SHIFT) & 0x8000) ||
            (GetAsyncKeyState(VK_CONTROL) & 0x8000)) {
            stable = 0;
            continue;
        }
        if (grabEnabled(window))
            return "already captured";
        if (++stable < 3)
            continue;
        // Only the new emulator receives the private VICE accelerator.
        // No desktop keystrokes, monitor server or change to user settings.
        const LPARAM key = 1 | (MapVirtualKeyW(VK_F13, MAPVK_VK_TO_VSC) << 16);
        if (!hasGameFocus(window, child.dwProcessId)) {
            stable = 0;
            continue;
        }
        if (!PostMessageW(window, WM_KEYDOWN, VK_F13, key))
            return "shortcut unavailable";
        PostMessageW(window, WM_KEYUP, VK_F13, key | 0xc0000000L);
        // This is a toggle. Never retry it or undo the player's choices.
        for (int i = 0; i < 20; ++i) {
            if (WaitForSingleObject(child.hProcess, 50) != WAIT_TIMEOUT)
                return "emulator stopped";
            if (grabEnabled(window))
                return "captured";
        }
        return "capture unconfirmed";
    }
    return "emulator stopped";
}

int WINAPI wWinMain(HINSTANCE, HINSTANCE, PWSTR, int) {
    const HWND previous = GetForegroundWindow();
    // Some launchers append whitespace to the command line or quote the flag.
    int count = 0;
    LPWSTR* arguments = CommandLineToArgvW(GetCommandLineW(), &count);
    if (!arguments)
        return fail(L"Windows could not read the DaemonC64 startup options.");
    const bool windowed = count == 2 && lstrcmpiW(arguments[1], L"--windowed") == 0;
    LocalFree(arguments);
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
    const auto hotkeys = app / L"daemon.vhk";
    std::error_code error;
    if (!fs::is_regular_file(vice, error) || !fs::is_regular_file(program, error) ||
        !fs::is_regular_file(config, error) || !fs::is_regular_file(hotkeys, error))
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
    // VICE 3.8 can grab the desktop pointer before its window gets focus.
    // Keep the 1351 attached but wait for keyboard focus before capture.
    std::wstring command = quote(vice) + L" -config " + quote(config) +
        L" -hotkeyfile " + quote(hotkeys) +
        L" +saveres -debugcart -logfile " + quote(data / L"vice.log") +
        L" +drive8truedrive -virtualdev8 -device8 1 -fs8 " + quote(saves) +
        L" -model ntsc -speed 100 +warp -autostartprgmode 1"
        L" -controlport1device 3 +mouse -sound";
    command += windowed ? L" +VICIIfull" : L" -VICIIfull +fullscreen-decorations";
    command += L" -autostart " + quote(program);
    STARTUPINFOW startup{};
    startup.cb = sizeof(startup);
    startup.dwFlags = STARTF_USESHOWWINDOW;
    startup.wShowWindow = SW_SHOWNORMAL;
    // GTK3 VICE 3.8 can mix scaled coordinates with physical pixels when
    // recentering the grabbed pointer at 2x. Keep them in the same units.
    // This environment belongs only to this launcher and its VICE child.
    SetEnvironmentVariableW(L"GDK_SCALE", L"1");
    PROCESS_INFORMATION child{};
    if (!CreateProcessW(vice.c_str(), command.data(), nullptr, nullptr, FALSE, 0,
                        nullptr, vice.parent_path().c_str(), &startup, &child))
        return fail(L"Could not start VICE 3.8. Run DaemonC64 Setup again to repair it.");

    CloseHandle(child.hThread);
    HWND window = nullptr;
    const char* focus = requestStartupFocus(child, previous, window);
    // A short local diagnostic for startup reports. Do not record any
    // window names, paths or input from the player's desktop.
    {
        std::ofstream log(data / L"startup.log");
        log << "Mode: " << (windowed ? "windowed" : "fullscreen")
            << "\nStartup focus: " << focus << std::endl;
        const char* mouse = "manual";
        if (!windowed && window)
            mouse = captureAtFirstFocus(child, window);
        log << "Startup mouse: " << mouse << '\n';
    }
    WaitForSingleObject(child.hProcess, INFINITE);
    DWORD result = 1;
    GetExitCodeProcess(child.hProcess, &result);
    CloseHandle(child.hProcess);
    CloseHandle(game);
    if (result)
        return fail(L"VICE stopped unexpectedly. See %LOCALAPPDATA%\\DaemonC64\\vice.log.");
    return 0;
}
