#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <flutter_windows.h>
#include <shobjidl.h>
#include <windows.h>

#include "flutter_window.h"
#include "utils.h"

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // Give the taskbar a stable application identity so Windows does not group
  // this window under the generic Flutter runner identity.
  SetCurrentProcessExplicitAppUserModelID(
      L"TristanR1903.PokemonEasyRandomize");

  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  RECT work_area{};
  if (!SystemParametersInfoW(SPI_GETWORKAREA, 0, &work_area, 0)) {
    work_area = {0, 0, GetSystemMetrics(SM_CXSCREEN),
                 GetSystemMetrics(SM_CYSCREEN)};
  }
  const POINT center = {(work_area.left + work_area.right) / 2,
                        (work_area.top + work_area.bottom) / 2};
  const HMONITOR monitor = MonitorFromPoint(center, MONITOR_DEFAULTTONEAREST);
  const double scale = FlutterDesktopGetDpiForMonitor(monitor) / 96.0;
  const double work_width = (work_area.right - work_area.left) / scale;
  const double work_height = (work_area.bottom - work_area.top) / scale;
  // Half the work-area width and height gives the window one quarter of the
  // available screen area. Keep it centered and fixed-size on every launch.
  Win32Window::Point origin(
      static_cast<int>(work_area.left / scale + work_width / 4),
      static_cast<int>(work_area.top / scale + work_height / 4));
  Win32Window::Size size(static_cast<unsigned int>(work_width / 2),
                         static_cast<unsigned int>(work_height / 2));
  if (!window.Create(L"Pok\u00E9mon Easy Randomize", origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
