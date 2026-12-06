import AVFoundation
import Vision
import WallpaperCore

enum TrackerStatus: Equatable {
    case off, running, noFace, permissionDenied, noCamera

    var label: String {
        switch self {
        case .off: return "Camera off (idle sway)"
        case .running: return "Tracking your head"
        case .noFace: return "No face found (idle sway)"
        case .permissionDenied: return "Camera permission denied"
        case .noCamera: return "No camera found"
        }
    }
}

/// Camera + Vision face tracking. All session lifecycle state is touched on the main thread only;
/// frame processing runs on `frameQueue`, and results are delivered on the main thread.
final class FaceTracker: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    var onPose: ((HeadPose?) -> Void)?
    var onStatus: ((TrackerStatus) -> Void)?
    var calibration = Calibration.default

    private var session: AVCaptureSession?
    private var generation = 0
    private let controlQueue = DispatchQueue(label: "parallax.camera.control")
    private let frameQueue = DispatchQueue(label: "parallax.camera.frames")

    // Touched only on frameQueue
    private var fx = OneEuroFilter(minCutoff: 1.2, beta: 0.04)
    private var fy = OneEuroFilter(minCutoff: 1.2, beta: 0.04)
    private var fw = OneEuroFilter(minCutoff: 0.8, beta: 0.02)
    private var gx = OneEuroFilter(minCutoff: 0.3, beta: 0.0)
    private var gy = OneEuroFilter(minCutoff: 0.3, beta: 0.0)
    private var lastFaceTime: Double = 0
    private var reportedNoFace = false

    func start() {
        assert(Thread.isMainThread)
        guard session == nil else { return }
        generation += 1
        let myGeneration = generation

        AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
            DispatchQueue.main.async {
                guard let self = self, self.generation == myGeneration, self.session == nil else { return }
                guard granted else { self.onStatus?(.permissionDenied); return }
                self.beginSession()
            }
        }
    }

    private func beginSession() {
        let discovery = AVCaptureDevice.DiscoverySession(deviceTypes: [.builtInWideAngleCamera],
                                                         mediaType: .video, position: .unspecified)
        guard let device = discovery.devices.first ?? AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device) else {
            onStatus?(.noCamera)
            return
        }
        let s = AVCaptureSession()
        s.sessionPreset = .vga640x480
        guard s.canAddInput(input) else { onStatus?(.noCamera); return }
        s.addInput(input)

        let output = AVCaptureVideoDataOutput()
        output.alwaysDiscardsLateVideoFrames = true
        output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        output.setSampleBufferDelegate(self, queue: frameQueue)
        guard s.canAddOutput(output) else { onStatus?(.noCamera); return }
        s.addOutput(output)

        session = s
        frameQueue.async { [weak self] in
            self?.resetFilters()
            self?.lastFaceTime = CACurrentMediaTime()
            self?.reportedNoFace = false
        }
        controlQueue.async { s.startRunning() }
        onStatus?(.running)
    }

    func stop() {
        assert(Thread.isMainThread)
        generation += 1
        guard let s = session else { onStatus?(.off); onPose?(nil); return }
        session = nil
        controlQueue.async {
            s.stopRunning()
            for i in s.inputs { s.removeInput(i) }
            for o in s.outputs { s.removeOutput(o) }
        }
        frameQueue.async { [weak self] in self?.resetFilters() }
        onStatus?(.off)
        onPose?(nil)
    }

    private func resetFilters() {
        fx.reset(); fy.reset(); fw.reset(); gx.reset(); gy.reset()
    }

    // MARK: - Frames

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        guard let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let request = VNDetectFaceLandmarksRequest()
        let handler = VNImageRequestHandler(cvPixelBuffer: buffer, orientation: .up, options: [:])
        do { try handler.perform([request]) } catch { return }

        let now = CACurrentMediaTime()
        guard let face = request.results?.max(by: { $0.boundingBox.width < $1.boundingBox.width }) else {
            if now - lastFaceTime > 0.5 && !reportedNoFace {
                reportedNoFace = true
                DispatchQueue.main.async { [weak self] in
                    guard let self = self, self.session != nil else { return }
                    self.onPose?(nil)
                    self.onStatus?(.noFace)
                }
            }
            return
        }

        lastFaceTime = now
        let recovered = reportedNoFace
        reportedNoFace = false

        let box = face.boundingBox
        // Front camera frames are not mirrored; mirror so moving right is +x.
        let cx = fx.filter(1 - Double(box.midX), at: now)
        let cy = fy.filter(Double(box.midY), at: now)
        let w = fw.filter(Double(box.width), at: now)
        var pose = headPose(faceCenterX: cx, faceCenterY: cy, faceWidth: w,
                            calibration: calibration, cameraOffsetYCM: 10)
        if let g = gaze(for: face) {
            pose.gazeX = gx.filter(g.0, at: now)
            pose.gazeY = gy.filter(g.1, at: now)
        }

        DispatchQueue.main.async { [weak self] in
            guard let self = self, self.session != nil else { return }
            if recovered { self.onStatus?(.running) }
            self.onPose?(pose)
        }
    }

    /// Rough gaze from pupil position inside each eye's outline, -1...1 (right/up positive, user's view).
    private func gaze(for face: VNFaceObservation) -> (Double, Double)? {
        guard let lm = face.landmarks,
              let le = lm.leftEye, let re = lm.rightEye,
              let lp = lm.leftPupil, let rp = lm.rightPupil else { return nil }
        func rel(_ eye: VNFaceLandmarkRegion2D, _ pupil: VNFaceLandmarkRegion2D) -> (Double, Double)? {
            let pts = eye.normalizedPoints
            guard pts.count > 2, let p = pupil.normalizedPoints.first else { return nil }
            let xs = pts.map { Double($0.x) }, ys = pts.map { Double($0.y) }
            guard let minX = xs.min(), let maxX = xs.max(), let minY = ys.min(), let maxY = ys.max(),
                  maxX > minX, maxY > minY else { return nil }
            let rx = (Double(p.x) - (minX + maxX) / 2) / ((maxX - minX) / 2)
            let ry = (Double(p.y) - (minY + maxY) / 2) / ((maxY - minY) / 2)
            return (rx, ry)
        }
        guard let a = rel(le, lp), let b = rel(re, rp) else { return nil }
        let x = -(a.0 + b.0) / 2 * 2.5 // mirror + amplify (pupil travel is small)
        let y = (a.1 + b.1) / 2 * 2.5
        return (max(-1, min(1, x)), max(-1, min(1, y)))
    }
}
