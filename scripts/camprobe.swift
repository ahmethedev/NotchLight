// Measures how much NotchLight brightens your face on camera.
// Reads frames from the default camera and prints, twice a second, the mean
// luma (0–255) of the whole frame and of the largest detected face.
// Saves no images. See "How much light?" in the README.
//
//   swiftc -O scripts/camprobe.swift -o build/camprobe
//   build/camprobe <seconds> <tag> [--lock]
//
//   --lock  lock exposure after 2 s (if the camera supports it), so the
//           numbers track the light falling on the face instead of being
//           cancelled out by auto-exposure. The built-in FaceTime HD camera
//           doesn't support it.
import AVFoundation
import Foundation
import Vision

setvbuf(stdout, nil, _IONBF, 0)

let args = CommandLine.arguments
let duration = args.count > 1 ? Double(args[1]) ?? 10 : 10
let tag = args.count > 2 ? args[2] : "probe"
let lockExposure = args.contains("--lock")

func log(_ s: String) { print("[\(tag)] \(s)") }

var status = AVCaptureDevice.authorizationStatus(for: .video)
log("auth=\(status.rawValue) (0 notDetermined, 1 restricted, 2 denied, 3 authorized)")
if status == .notDetermined {
    let sem = DispatchSemaphore(value: 0)
    AVCaptureDevice.requestAccess(for: .video) { _ in sem.signal() }
    _ = sem.wait(timeout: .now() + 120)
    status = AVCaptureDevice.authorizationStatus(for: .video)
    log("auth after request=\(status.rawValue)")
}
guard status == .authorized else { log("NO CAMERA ACCESS"); exit(2) }

guard let device = AVCaptureDevice.default(for: .video) else { log("no camera"); exit(3) }
log("device=\(device.localizedName) inUseByAnotherApp=\(device.isInUseByAnotherApplication)")
let modes: [(String, AVCaptureDevice.ExposureMode)] = [
    ("locked", .locked), ("autoExpose", .autoExpose), ("continuousAuto", .continuousAutoExposure),
]
log("exposure modes: " + modes.map { "\($0.0)=\(device.isExposureModeSupported($0.1))" }.joined(separator: " ")
    + " current=\(device.exposureMode.rawValue)")

final class Sink: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    let start = CFAbsoluteTimeGetCurrent()
    var frames = 0
    var lastReport = 0.0

    func captureOutput(_ output: AVCaptureOutput, didOutput sb: CMSampleBuffer, from connection: AVCaptureConnection) {
        frames += 1
        let now = CFAbsoluteTimeGetCurrent()
        guard now - lastReport >= 0.5, let pb = CMSampleBufferGetImageBuffer(sb) else { return }
        lastReport = now

        let request = VNDetectFaceRectanglesRequest()
        try? VNImageRequestHandler(cvPixelBuffer: pb, options: [:]).perform([request])
        let face = request.results?.max { $0.boundingBox.width < $1.boundingBox.width }?.boundingBox

        CVPixelBufferLockBaseAddress(pb, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
        let w = CVPixelBufferGetWidthOfPlane(pb, 0)
        let h = CVPixelBufferGetHeightOfPlane(pb, 0)
        let rowBytes = CVPixelBufferGetBytesPerRowOfPlane(pb, 0)
        guard let raw = CVPixelBufferGetBaseAddressOfPlane(pb, 0) else { return }
        let luma = raw.assumingMemoryBound(to: UInt8.self)

        // `rect` is normalized with a bottom-left origin (Vision's convention).
        func mean(_ rect: CGRect) -> Double {
            let x0 = max(0, Int(rect.minX * CGFloat(w))), x1 = min(w, Int(rect.maxX * CGFloat(w)))
            let y0 = max(0, Int((1 - rect.maxY) * CGFloat(h))), y1 = min(h, Int((1 - rect.minY) * CGFloat(h)))
            var sum = 0, n = 0
            var y = y0
            while y < y1 {
                var x = x0
                while x < x1 { sum += Int(luma[y * rowBytes + x]); n += 1; x += 4 }
                y += 4
            }
            return n > 0 ? Double(sum) / Double(n) : .nan
        }

        let all = mean(CGRect(x: 0, y: 0, width: 1, height: 1))
        let faceText = face.map { String(format: "%6.1f", mean($0)) } ?? "  none"
        print(String(format: "[%@] t=%5.1f frames=%4d frame_luma=%6.1f face_luma=%@",
                     tag, now - start, frames, all, faceText))
    }
}

let session = AVCaptureSession()
do {
    let input = try AVCaptureDeviceInput(device: device)
    guard session.canAddInput(input) else { log("cannot add input"); exit(4) }
    session.addInput(input)
} catch {
    log("input error: \(error)")
    exit(4)
}
let output = AVCaptureVideoDataOutput()
output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarFullRange]
output.alwaysDiscardsLateVideoFrames = true
let sink = Sink()
output.setSampleBufferDelegate(sink, queue: DispatchQueue(label: "frames"))
guard session.canAddOutput(output) else { log("cannot add output"); exit(5) }
session.addOutput(output)

session.startRunning()
log("session running=\(session.isRunning)")

if lockExposure {
    RunLoop.main.run(until: Date().addingTimeInterval(2))
    if device.isExposureModeSupported(.locked), (try? device.lockForConfiguration()) != nil {
        device.exposureMode = .locked
        device.unlockForConfiguration()
        log("exposure locked")
    } else {
        log("exposure lock NOT supported; numbers include auto-exposure")
    }
}

RunLoop.main.run(until: Date().addingTimeInterval(duration))
session.stopRunning()
let elapsed = CFAbsoluteTimeGetCurrent() - sink.start
log(String(format: "done: %d frames in %.1f s (%.1f fps), inUseByAnotherApp=%@",
           sink.frames, elapsed, Double(sink.frames) / elapsed, device.isInUseByAnotherApplication ? "true" : "false"))
