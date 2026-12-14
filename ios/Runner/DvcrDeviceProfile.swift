import Flutter
import Foundation

/// RAM iPhone — même contrat que `dvcr/device` Android (`runtimeProfile`).
enum DvcrDeviceProfile {
  static func register(registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "dvcr/device",
      binaryMessenger: registrar.messenger()
    )
    channel.setMethodCallHandler { call, result in
      guard call.method == "runtimeProfile" else {
        result(FlutterMethodNotImplemented)
        return
      }
      result(snapshot())
    }
  }

  static func snapshot() -> [String: Any] {
    let total = ProcessInfo.processInfo.physicalMemory
    let totalMb = total / (1024 * 1024)
    let low = totalMb > 0 && totalMb <= 3072
    let memoryClass: Int
    if totalMb <= 3072 {
      memoryClass = 192
    } else if totalMb <= 4096 {
      memoryClass = 256
    } else {
      memoryClass = 384
    }
    return [
      "lowRam": low,
      "memoryClass": memoryClass,
      "availMem": UInt64(0),
      "totalMem": total,
    ]
  }
}
