#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include "flutter_window.h"
#include "utils.h"

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command)
{
  bool is_flutter_run = ::AttachConsole(ATTACH_PARENT_PROCESS);
  bool is_debugger = ::IsDebuggerPresent();

  // Save the state globally for the current running process
  g_IsDevelopmentMode = is_flutter_run || is_debugger;

  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!is_flutter_run && is_debugger)
  {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  // Use Skia for now until Impeller more stable and uses less resources under windows
  project.set_impeller_switch(flutter::ImpellerSwitch::Disabled);

  std::vector<std::string> command_line_arguments = GetCommandLineArguments();

  bool is_server_mode = false;
  for (const auto &arg : command_line_arguments)
  {
    if (arg == "--server")
    {
      is_server_mode = true;
      break;
    }
  }

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);

  Win32Window::Point origin = is_server_mode
                                  ? Win32Window::Point(0, 0)
                                  : Win32Window::Point(10, 10);
                                  
  Win32Window::Size size = is_server_mode
                               ? Win32Window::Size(1, 1)
                               : Win32Window::Size(1600, 900);


  if (!window.Create(L"JXLedger", origin, size))
  {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  if (is_server_mode)
  {
    // Hide the 1x1 server window from desktop/taskbar focus and trim unused pages
    ::ShowWindow(window.GetHandle(), SW_HIDE);
    ::SetProcessWorkingSetSize(::GetCurrentProcess(),
                               static_cast<SIZE_T>(-1),
                               static_cast<SIZE_T>(-1));
  }

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0))
  {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
