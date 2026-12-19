import AVFoundation
import Observation

/// 发音播放：
/// - 单词发音优先播放服务器上的儿童英语录音（MP3，自动缓存到 Caches）
/// - 字母直接读字母名（A、B、C），也播放服务器录音
/// - 提示语、没有录音时，回退到系统语音里质量最好的中/英文声音
@Observable
final class SpeechPlayer {
    static let shared = SpeechPlayer()

    private let synthesizer = AVSpeechSynthesizer()
    private var audioPlayer: AVAudioPlayer?
    private var dataTask: URLSessionDataTask?
    private var currentRequest = UUID()
    private var pendingSpeak: DispatchWorkItem?
    private(set) var isSpeaking = false

    /// 音频缓存版本号：更换录音后递增，避免客户端继续播放旧缓存。
    private static let audioCacheVersion = "v4-wordrecord-letter-name"

    private let cacheDir: URL = {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let dir = base.appendingPathComponent("wm-audio", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    private init() {
        try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    private func enabled() -> Bool {
        UserDefaults.standard.object(forKey: "wm.sound") as? Bool ?? true
    }

    private func onMain(_ block: @escaping () -> Void) {
        if Thread.isMainThread { block() } else { DispatchQueue.main.async(execute: block) }
    }

    // MARK: - 提示语 / 中文指令

    /// 朗读一句提示或鼓励。自动按文字内容选择中文或英文声音。
    func speak(_ text: String, rate: Float = 0.44) {
        guard enabled(), !text.isEmpty else { return }
        onMain { [weak self] in
            guard let self else { return }
            self.stop()
            let hasChinese = text.unicodeScalars.contains { (0x4E00...0x9FFF).contains($0.value) }
            let utterance = AVSpeechUtterance(string: text)
            utterance.voice = Self.bestVoice(language: hasChinese ? "zh-CN" : "en-US")
            utterance.rate = hasChinese ? max(0.42, rate) : rate
            utterance.pitchMultiplier = hasChinese ? 1.0 : 1.06
            self.isSpeaking = true
            self.synthesizer.speak(utterance)
        }
    }

    /// 播放服务器上的固定中文/英文提示语音（卡通化神经语音），失败时回退系统语音。
    /// key 对应服务器 uploads/audio/ui/<key>.mp3。
    /// delay：延后播放，避免和完成音效重叠导致听不清。
    func speakUI(_ key: String, fallback: String, delay: TimeInterval = 0) {
        guard enabled() else { return }
        if delay > 0 {
            // 延迟播报时不要立刻打断当前正在播放的字母/单词录音，
            // 否则拼对最后一个字母时，字母名会被这里提前 stop() 掉。
            pendingSpeak?.cancel()
            let item = DispatchWorkItem { [weak self] in
                self?.pendingSpeak = nil
                self?.speakUINow(key, fallback: fallback)
            }
            pendingSpeak = item
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: item)
            return
        }
        speakUINow(key, fallback: fallback)
    }

    private func speakUINow(_ key: String, fallback: String) {
        if let url = APIClient.shared.resolveMediaURL("/v1/word-audio/ui/\(key).mp3") {
            playAudio(url) { [weak self] in
                self?.speak(fallback)
            }
        } else {
            speak(fallback)
        }
    }

    // MARK: - 单词发音（儿童录音）

    /// 播放一个单词在服务器上的儿童英语录音；没有录音或网络失败时回退系统声音。
    func speakWord(_ word: Word, slow: Bool = false) {
        guard enabled() else { return }
        if let url = word.audioURL {
            playAudio(url, slow: slow) { [weak self] in
                self?.speakWordFallback(word.spelling, slow: slow)
            }
        } else {
            speakWord(word.spelling, slow: slow)
        }
    }

    /// 只有拼写文本、没有 Word 对象时（兜底用）。
    func speakWord(_ word: String, slow: Bool = false) {
        guard enabled(), !word.isEmpty else { return }
        speakWordFallback(word, slow: slow)
    }

    private func speakWordFallback(_ word: String, slow: Bool) {
        onMain { [weak self] in
            guard let self else { return }
            self.stop()
            let utterance = AVSpeechUtterance(string: word)
            utterance.voice = Self.bestVoice(language: "en-US")
            utterance.rate = slow ? 0.28 : 0.42
            utterance.pitchMultiplier = 1.06
            self.isSpeaking = true
            self.synthesizer.speak(utterance)
        }
    }

    // MARK: - 字母名（A、B、C…）

    func speakLetter(_ letter: Character) {
        guard enabled() else { return }
        let lower = Character(String(letter).lowercased())
        if let url = APIClient.shared.resolveMediaURL("/v1/word-audio/phonics/\(lower).mp3") {
            playAudio(url) { [weak self] in self?.speakLetterFallback(lower) }
        } else {
            speakLetterFallback(lower)
        }
    }

    private func speakLetterFallback(_ letter: Character) {
        let name = String(letter).uppercased()
        onMain { [weak self] in
            guard let self else { return }
            self.stop()
            let utterance = AVSpeechUtterance(string: name)
            utterance.voice = Self.bestVoice(language: "en-US")
            utterance.rate = 0.34
            utterance.pitchMultiplier = 1.06
            self.isSpeaking = true
            self.synthesizer.speak(utterance)
        }
    }

    func speakPhonics(_ text: String) {
        speak(text, rate: 0.4)
    }

    // MARK: - 音频文件播放与缓存

    private func playAudio(_ url: URL, slow: Bool = false, fallback: @escaping () -> Void) {
        guard enabled() else { return }
        onMain { [weak self] in
            guard let self else { return }
            self.stop()
            let token = UUID()
            self.currentRequest = token
            let file = self.cacheFile(for: url)
            if FileManager.default.fileExists(atPath: file.path), self.playFile(file, slow: slow) {
                return
            }
            var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 8)
            let task = URLSession.shared.dataTask(with: request) { [weak self] data, response, _ in
                guard let self else { return }
                let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                let success = (200..<300).contains(status) && (data?.isEmpty == false)
                if success, let data {
                    try? data.write(to: file, options: .atomic)
                }
                DispatchQueue.main.async {
                    guard self.currentRequest == token else { return }
                    if success, self.playFile(file, slow: slow) { return }
                    fallback()
                }
            }
            self.dataTask = task
            task.resume()
        }
    }

    private func playFile(_ file: URL, slow: Bool) -> Bool {
        do {
            let player = try AVAudioPlayer(contentsOf: file)
            player.prepareToPlay()
            if slow {
                player.enableRate = true
                player.rate = 0.68
            }
            currentRequest = UUID()
            audioPlayer = player
            isSpeaking = true
            return player.play()
        } catch {
            return false
        }
    }

    private func cacheFile(for url: URL) -> URL {
        var hash: UInt64 = 1469598103934665603
        for scalar in (url.absoluteString + "|" + Self.audioCacheVersion).unicodeScalars {
            hash ^= UInt64(scalar.value)
            hash = hash &* 1099511628211
        }
        let ext = url.pathExtension.isEmpty ? "mp3" : url.pathExtension
        return cacheDir.appendingPathComponent(String(hash, radix: 16) + "." + ext)
    }

    func stop() {
        pendingSpeak?.cancel()
        pendingSpeak = nil
        currentRequest = UUID()
        dataTask?.cancel()
        dataTask = nil
        if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
        audioPlayer?.stop()
        audioPlayer = nil
        isSpeaking = false
    }

    // MARK: - 选择系统里最自然的声音

    private static func bestVoice(language: String) -> AVSpeechSynthesisVoice? {
        let voices = AVSpeechSynthesisVoice.speechVoices().filter {
            $0.language == language || $0.language.hasPrefix(language + "-")
        }
        let preferredEN = ["Ava", "Allison", "Samantha", "Nicky", "Zoe", "Karen", "Serena", "Jenny"]
        let preferredZH = ["Tingting", "Ting-Ting", "Meijia", "Mei-Jia", "Sinji", "Lili"]
        let names = language.hasPrefix("zh") ? preferredZH : preferredEN

        for name in names {
            if let v = voices.first(where: { $0.name.contains(name) && $0.quality == .premium }) { return v }
        }
        for name in names {
            if let v = voices.first(where: { $0.name.contains(name) && $0.quality == .enhanced }) { return v }
        }
        if let best = voices.first(where: { $0.quality == .premium }) ?? voices.first(where: { $0.quality == .enhanced }) {
            return best
        }
        return voices.first ?? AVSpeechSynthesisVoice(language: language)
    }
}
