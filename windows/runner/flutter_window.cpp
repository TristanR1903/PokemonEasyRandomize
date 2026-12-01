#include "flutter_window.h"

#include <optional>
#include <objbase.h>
#include <shobjidl.h>
#include <string>
#include <vector>

#include "flutter/generated_plugin_registrant.h"

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  window_channel_ = std::make_unique<
      flutter::MethodChannel<flutter::EncodableValue>>(
      flutter_controller_->engine()->messenger(),
      "pokemon_easy_randomize/window",
      &flutter::StandardMethodCodec::GetInstance());
  window_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        const HWND window = GetHandle();
        if (call.method_name() == "pickPath") {
          const HRESULT com_result = CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
          if (FAILED(com_result) && com_result != RPC_E_CHANGED_MODE) {
            result->Error("picker_failed", "Could not initialize the Windows file picker.");
            return;
          }
          struct ComScope {
            bool owns_initialization;
            ~ComScope() {
              if (owns_initialization) CoUninitialize();
            }
          } com_scope{SUCCEEDED(com_result)};
          const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
          bool is_folder = false;
          if (args != nullptr) {
            const auto it = args->find(flutter::EncodableValue("folder"));
            if (it != args->end()) {
              const auto* value = std::get_if<bool>(&it->second);
              is_folder = value != nullptr && *value;
            }
          }
          IFileDialog* dialog = nullptr;
          const HRESULT created = CoCreateInstance(
              CLSID_FileOpenDialog, nullptr, CLSCTX_INPROC_SERVER,
              IID_PPV_ARGS(&dialog));
          if (FAILED(created)) {
            result->Error("picker_failed", "Could not open the Windows file picker.");
            return;
          }
          DWORD options = 0;
          dialog->GetOptions(&options);
          options |= FOS_FORCEFILESYSTEM | FOS_PATHMUSTEXIST;
          if (is_folder) {
            options |= FOS_PICKFOLDERS;
          } else {
            options |= FOS_FILEMUSTEXIST;
          }
          dialog->SetOptions(options);
          const HRESULT shown = dialog->Show(window);
          if (shown == HRESULT_FROM_WIN32(ERROR_CANCELLED)) {
            dialog->Release();
            result->Success();
            return;
          }
          IShellItem* item = nullptr;
          PWSTR path = nullptr;
          if (SUCCEEDED(shown) && SUCCEEDED(dialog->GetResult(&item)) &&
              SUCCEEDED(item->GetDisplayName(SIGDN_FILESYSPATH, &path))) {
            const int length = WideCharToMultiByte(CP_UTF8, 0, path, -1, nullptr,
                                                   0, nullptr, nullptr);
            std::vector<char> utf8_buffer(length > 0 ? length : 1, '\0');
            if (length > 1) {
              WideCharToMultiByte(CP_UTF8, 0, path, -1, utf8_buffer.data(),
                                  length, nullptr, nullptr);
            }
            const std::string utf8_path(utf8_buffer.data());
            result->Success(flutter::EncodableValue(utf8_path));
            CoTaskMemFree(path);
            item->Release();
          } else {
            result->Error("picker_failed", "Could not read the selected path.");
          }
          dialog->Release();
        } else if (call.method_name() == "minimize") {
          ShowWindow(window, SW_MINIMIZE);
        } else if (call.method_name() == "close") {
          PostMessage(window, WM_CLOSE, 0, 0);
        } else if (call.method_name() == "drag") {
          dragging_window_ = GetCursorPos(&drag_start_cursor_) &&
                             GetWindowRect(window, &drag_start_bounds_);
          if (dragging_window_) {
            SetCapture(window);
          }
        } else {
          result->NotImplemented();
          return;
        }
        result->Success();
      });

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  window_channel_.reset();
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  if (dragging_window_) {
    if (message == WM_MOUSEMOVE) {
      POINT cursor{};
      if (GetCursorPos(&cursor)) {
        SetWindowPos(hwnd, nullptr,
                     drag_start_bounds_.left + cursor.x - drag_start_cursor_.x,
                     drag_start_bounds_.top + cursor.y - drag_start_cursor_.y,
                     0, 0, SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE);
      }
      return 0;
    }
    if (message == WM_LBUTTONUP || message == WM_CAPTURECHANGED ||
        message == WM_CANCELMODE) {
      dragging_window_ = false;
      if (GetCapture() == hwnd) {
        ReleaseCapture();
      }
      return 0;
    }
  }

  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}

