#include "flutter_window.h"

#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>
#include <shellapi.h>
// Ajout de winspool pour interroger physiquement les imprimantes sous Windows
#include <winspool.h>
#pragma comment(lib, "winspool.lib") // Demande au compilateur de lier la librairie Spooler
#include <fstream>
#include <vector>
#include <memory>
#include <iostream>
#include <optional>
#include <variant>

#include "flutter/generated_plugin_registrant.h"

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  
  RegisterPlugins(flutter_controller_->engine());

  // Initialisation du canal membre (déclaré dans le .h)
  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      flutter_controller_->engine()->messenger(),
      "com.votre_app/printer_status",
      &flutter::StandardMethodCodec::GetInstance());

  channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
        
        const flutter::EncodableValue* arguments_value = call.arguments();
        const flutter::EncodableMap* arguments = nullptr;
        if (arguments_value &&
            std::holds_alternative<flutter::EncodableMap>(*arguments_value)) {
          arguments = &std::get<flutter::EncodableMap>(*arguments_value);
        }

        if (call.method_name() == "getRealStatus") {
          std::wstring printer_name;
          if (arguments) {
            auto printer_it = arguments->find(flutter::EncodableValue("printerName"));
            if (printer_it != arguments->end()) {
              const std::string* printer_value = std::get_if<std::string>(&printer_it->second);
              if (printer_value) {
                // Conversion propre de l'UTF-8 venant de Flutter vers std::wstring pour Windows
                int size_needed = MultiByteToWideChar(CP_UTF8, 0, &printer_value->at(0), (int)printer_value->size(), NULL, 0);
                if (size_needed > 0) {
                  std::wstring wstrTo(size_needed, 0);
                  MultiByteToWideChar(CP_UTF8, 0, &printer_value->at(0), (int)printer_value->size(), &wstrTo[0], size_needed);
                  printer_name = wstrTo;
                }
              }
            }
          }

          if (printer_name.empty()) {
             result->Error("BAD_ARGS", "Missing printerName");
             return;
          }

          // Variables de l'API Windows Spooler
          HANDLE hPrinter = NULL;
          PRINTER_DEFAULTSW pd = { NULL, NULL, PRINTER_ACCESS_USE };
          
          // Tente d'ouvrir la communication avec l'imprimante
          if (OpenPrinterW(const_cast<LPWSTR>(printer_name.c_str()), &hPrinter, &pd)) {
            DWORD cbNeeded = 0;
            // Premier appel pour récupérer la taille de la mémoire nécessaire
            GetPrinterW(hPrinter, 2, NULL, 0, &cbNeeded);
            
            if (cbNeeded > 0) {
              std::vector<BYTE> buffer(cbNeeded);
              // Deuxième appel pour obtenir les infos détaillées (PRINTER_INFO_2)
              if (GetPrinterW(hPrinter, 2, buffer.data(), cbNeeded, &cbNeeded)) {
                PRINTER_INFO_2W* pInfo = reinterpret_cast<PRINTER_INFO_2W*>(buffer.data());
                std::string statusStr = "READY"; // Par défaut, prête
                
                // Analyse des Flags physiques de l'imprimante
                if (pInfo->Attributes & PRINTER_ATTRIBUTE_WORK_OFFLINE) {
                  statusStr = "OFFLINE";
                } else if (pInfo->Status & PRINTER_STATUS_OFFLINE) {
                  statusStr = "OFFLINE";
                } else if (pInfo->Status & PRINTER_STATUS_ERROR) {
                  statusStr = "ERROR";
                } else if (pInfo->Status & PRINTER_STATUS_PAPER_JAM) {
                  statusStr = "PAPER_JAM";
                } else if (pInfo->Status & PRINTER_STATUS_PAPER_OUT) {
                  statusStr = "PAPER_OUT";
                } else if (pInfo->Status & PRINTER_STATUS_PAUSED) {
                  statusStr = "PAUSED";
                } else if (pInfo->Status & PRINTER_STATUS_NOT_AVAILABLE) {
                  statusStr = "OFFLINE";
                }
                
                result->Success(flutter::EncodableValue(statusStr));
                ClosePrinter(hPrinter);
                return;
              }
            }
            ClosePrinter(hPrinter);
            result->Success(flutter::EncodableValue("READY")); 
          } else {
            // Si OpenPrinter échoue, l'imprimante est introuvable ou déconnectée
            result->Success(flutter::EncodableValue("OFFLINE"));
          }
          return;
        }

        if (call.method_name() == "printDocument") {
          if (!arguments) {
            result->Error("BAD_ARGS", "Missing arguments");
            return;
          }

          auto document_bytes_it =
              arguments->find(flutter::EncodableValue("documentBytes"));
          if (document_bytes_it == arguments->end()) {
            result->Error("BAD_ARGS", "Missing documentBytes");
            return;
          }

          const std::vector<uint8_t>* document_bytes =
              std::get_if<std::vector<uint8_t>>(&document_bytes_it->second);
          if (!document_bytes) {
            result->Error("BAD_ARGS", "Invalid documentBytes format");
            return;
          }

          // Écriture du fichier PDF temporaire
          const std::string temp_path = "C:\\temp_print.pdf";
          std::ofstream outfile(temp_path, std::ios::binary);
          if (!outfile) {
            result->Error("IO_ERROR", "Could not write temp file");
            return;
          }
          outfile.write(reinterpret_cast<const char*>(document_bytes->data()),
                        static_cast<std::streamsize>(document_bytes->size()));
          outfile.close();

          std::wstring printer_name;
          auto printer_it =
              arguments->find(flutter::EncodableValue("printerName"));
          if (printer_it != arguments->end()) {
            const std::string* printer_value =
                std::get_if<std::string>(&printer_it->second);
            if (printer_value) {
              // Conversion UTF-8 propre
              int size_needed = MultiByteToWideChar(CP_UTF8, 0, &printer_value->at(0), (int)printer_value->size(), NULL, 0);
              if (size_needed > 0) {
                std::wstring wstrTo(size_needed, 0);
                MultiByteToWideChar(CP_UTF8, 0, &printer_value->at(0), (int)printer_value->size(), &wstrTo[0], size_needed);
                printer_name = wstrTo;
              }
            }
          }

          HINSTANCE h = ShellExecuteW(
              nullptr, L"printto",
              std::wstring(temp_path.begin(), temp_path.end()).c_str(),
              printer_name.empty() ? nullptr : printer_name.c_str(), nullptr,
              SW_HIDE);
              
          if (reinterpret_cast<intptr_t>(h) > 32) {
            result->Success(flutter::EncodableValue(true));
          } else {
            result->Error("PRINT_FAIL", "Failed to invoke ShellExecute");
          }
          return;
        }

        result->NotImplemented();
      });

  SetChildContent(flutter_controller_->view()->GetNativeWindow());
  
  // LA LIGNE MAGIQUE POUR AFFICHER LA FENÊTRE !
  this->Show();
  
  return true;
}

void FlutterWindow::OnDestroy() {
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }
  Win32Window::OnDestroy();
}

LRESULT FlutterWindow::MessageHandler(HWND hwnd, UINT const message, WPARAM const wparam, LPARAM const lparam) noexcept {
  if (flutter_controller_) {
    std::optional<LRESULT> result = flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam, lparam);
    if (result) {
      return *result;
    }
  }
  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}