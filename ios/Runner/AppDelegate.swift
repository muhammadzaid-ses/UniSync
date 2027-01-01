import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, UIDocumentPickerDelegate {
  private var pending: FlutterResult?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(name: "pk.unisync/photo",
        binaryMessenger: engineBridge.applicationRegistrar.messenger())
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "pick" else { result(FlutterMethodNotImplemented); return }
      guard let self = self, self.pending == nil,
            let view = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
              .flatMap({ $0.windows }).first(where: { $0.isKeyWindow })?.rootViewController
      else { result(FlutterError(code: "picker", message: "Picker unavailable", details: nil)); return }
      self.pending = result
      let picker = UIDocumentPickerViewController(documentTypes: ["public.png", "public.jpeg"], in: .open)
      picker.delegate = self
      view.present(picker, animated: true)
    }
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    pending?(nil)
    pending = nil
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    guard let result = pending else { return }
    pending = nil
    guard let url = urls.first else { result(nil); return }
    DispatchQueue.global(qos: .userInitiated).async {
      let accessed = url.startAccessingSecurityScopedResource()
      defer { if accessed { url.stopAccessingSecurityScopedResource() } }
      do {
        let maxSize = 5 * 1024 * 1024
        let handle = try FileHandle(forReadingFrom: url)
        defer { handle.closeFile() }
        let data = handle.readData(ofLength: maxSize + 1)
        guard data.count <= maxSize else { throw CocoaError(.fileReadTooLarge) }
        DispatchQueue.main.async { result(FlutterStandardTypedData(bytes: data)) }
      } catch {
        DispatchQueue.main.async { result(FlutterError(code: "image", message: "Cannot read image", details: nil)) }
      }
    }
  }
}
