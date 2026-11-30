import CoreMediaIO
import Foundation

/// Reports when any camera on the system starts or stops being used by any
/// app. Only reads CoreMediaIO device state, so no camera permission is needed.
@MainActor
final class CameraMonitor {
    var onChange: ((Bool) -> Void)?
    private(set) var isCameraRunning = false
    private var task: Task<Void, Never>?

    func start() {
        guard task == nil else { return }
        isCameraRunning = false
        task = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                self.poll()
                try? await Task.sleep(for: .seconds(1.5))
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
        isCameraRunning = false
    }

    private func poll() {
        let running = Self.anyCameraRunning()
        guard running != isCameraRunning else { return }
        isCameraRunning = running
        onChange?(running)
    }

    nonisolated static func anyCameraRunning() -> Bool {
        var devicesAddress = CMIOObjectPropertyAddress(
            mSelector: CMIOObjectPropertySelector(kCMIOHardwarePropertyDevices),
            mScope: CMIOObjectPropertyScope(kCMIOObjectPropertyScopeGlobal),
            mElement: CMIOObjectPropertyElement(kCMIOObjectPropertyElementMain)
        )
        let system = CMIOObjectID(kCMIOObjectSystemObject)

        var dataSize: UInt32 = 0
        guard CMIOObjectGetPropertyDataSize(system, &devicesAddress, 0, nil, &dataSize) == noErr,
              dataSize > 0 else { return false }

        var devices = [CMIOObjectID](repeating: 0, count: Int(dataSize) / MemoryLayout<CMIOObjectID>.size)
        var dataUsed: UInt32 = 0
        guard CMIOObjectGetPropertyData(system, &devicesAddress, 0, nil, dataSize, &dataUsed, &devices) == noErr else {
            return false
        }

        var runningAddress = CMIOObjectPropertyAddress(
            mSelector: CMIOObjectPropertySelector(kCMIODevicePropertyDeviceIsRunningSomewhere),
            mScope: CMIOObjectPropertyScope(kCMIOObjectPropertyScopeGlobal),
            mElement: CMIOObjectPropertyElement(kCMIOObjectPropertyElementMain)
        )
        for device in devices {
            var running: UInt32 = 0
            var used: UInt32 = 0
            let status = CMIOObjectGetPropertyData(
                device, &runningAddress, 0, nil, UInt32(MemoryLayout<UInt32>.size), &used, &running
            )
            if status == noErr, running != 0 { return true }
        }
        return false
    }
}
