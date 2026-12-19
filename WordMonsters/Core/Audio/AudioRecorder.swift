import AVFoundation
import Observation

/// “Say it!” 按钮的录音与权利申请；只做录音反馈，不上传、不做语音识别。
@Observable
final class AudioRecorder {
    private(set) var isRecording = false
    private(set) var didAskPermission = false
    private var recorder: AVAudioRecorder?

    func toggle() async {
        if isRecording { stop(); return }
        let granted = await requestPermission()
        guard granted else { return }
        start()
    }

    private func requestPermission() async -> Bool {
        if #available(iOS 17.0, *) {
            return await AVAudioApplication.requestRecordPermission()
        }
        return await withCheckedContinuation { continuation in
            AVAudioSession.sharedInstance().requestRecordPermission { ok in
                continuation.resume(returning: ok)
            }
        }
    }

    private func start() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetoothA2DP])
            try session.setActive(true)
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("wm-say-\(UUID().uuidString).m4a")
            let settings: [String: Any] = [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                AVSampleRateKey: 44100,
                AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue
            ]
            let rec = try AVAudioRecorder(url: url, settings: settings)
            rec.record()
            recorder = rec
            isRecording = true
            Haptic.success()
        } catch {
            isRecording = false
        }
    }

    func stop() {
        recorder?.stop()
        recorder = nil
        isRecording = false
    }
}
