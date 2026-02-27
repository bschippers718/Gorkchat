import Foundation
import Speech
import AVFoundation
import SwiftUI

@MainActor
class VoiceManager: ObservableObject {
    static let shared = VoiceManager()

    // MARK: - Published state
    @Published var isListening = false
    @Published var isSpeaking = false
    @Published var transcribedText = ""
    @Published var audioLevel: Float = 0       // 0–1 for waveform animation
    @Published var permissionGranted = false
    @Published var speakingMessageID: UUID?

    // MARK: - Settings
    @AppStorage("autoReadResponses") var autoReadResponses = false
    @AppStorage("voiceRate") var voiceRate: Double = 0.52
    @AppStorage("voicePitch") var voicePitch: Double = 1.0

    // MARK: - Private
    private var recognizer: SFSpeechRecognizer?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private let audioEngine = AVAudioEngine()
    private let synthesizer = AVSpeechSynthesizer()
    private var synthDelegate: SynthDelegate?
    private var levelTimer: Timer?

    init() {
        recognizer = SFSpeechRecognizer(locale: Locale.current)
        synthDelegate = SynthDelegate(manager: self)
        synthesizer.delegate = synthDelegate
        checkPermissions()
    }

    // MARK: - Permissions

    func checkPermissions() {
        SFSpeechRecognizer.requestAuthorization { [weak self] status in
            DispatchQueue.main.async {
                self?.permissionGranted = status == .authorized
            }
        }
    }

    // MARK: - Speech recognition (mic → text)

    func startListening() {
        guard !isListening else { stopListening(); return }
        guard permissionGranted else { checkPermissions(); return }

        transcribedText = ""

        do {
            try beginRecording()
            isListening = true
        } catch {
            print("Voice error: \(error)")
        }
    }

    func stopListening() {
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        recognitionRequest = nil
        recognitionTask = nil
        levelTimer?.invalidate()
        levelTimer = nil
        isListening = false
        audioLevel = 0
    }

    private func beginRecording() throws {
        recognitionTask?.cancel()
        recognitionTask = nil

        recognitionRequest = SFSpeechAudioBufferRecognitionRequest()
        guard let request = recognitionRequest else { return }
        request.shouldReportPartialResults = true

        let inputNode = audioEngine.inputNode
        let format = inputNode.outputFormat(forBus: 0)

        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            self?.recognitionRequest?.append(buffer)
            guard let channelData = buffer.floatChannelData?[0] else { return }
            let frames = buffer.frameLength
            var sum: Float = 0
            for i in 0..<Int(frames) { sum += abs(channelData[i]) }
            let clamped = min(max((sum / Float(frames)) * 12, 0), 1)
            DispatchQueue.main.async { self?.audioLevel = clamped }
        }

        audioEngine.prepare()
        try audioEngine.start()

        recognitionTask = recognizer?.recognitionTask(with: request) { [weak self] result, error in
            if let text = result?.bestTranscription.formattedString {
                DispatchQueue.main.async { self?.transcribedText = text }
            }
            if error != nil || result?.isFinal == true {
                DispatchQueue.main.async { self?.stopListening() }
            }
        }
    }

    // MARK: - Text to speech (text → voice)

    func speak(_ text: String, messageID: UUID? = nil) {
        stopSpeaking()

        // Strip markdown for cleaner speech
        let cleaned = stripMarkdown(text)
        guard !cleaned.isEmpty else { return }

        let utterance = AVSpeechUtterance(string: cleaned)
        utterance.rate = Float(voiceRate)
        utterance.pitchMultiplier = Float(voicePitch)
        utterance.voice = AVSpeechSynthesisVoice(language: Locale.current.language.languageCode?.identifier ?? "en")

        speakingMessageID = messageID
        isSpeaking = true
        synthesizer.speak(utterance)
    }

    func stopSpeaking() {
        synthesizer.stopSpeaking(at: .immediate)
        isSpeaking = false
        speakingMessageID = nil
    }

    func toggleSpeaking(_ text: String, messageID: UUID) {
        if isSpeaking && speakingMessageID == messageID {
            stopSpeaking()
        } else {
            speak(text, messageID: messageID)
        }
    }

    // MARK: - Helpers

    private func stripMarkdown(_ text: String) -> String {
        var result = text
        // Remove code blocks entirely (don't read code aloud)
        result = result.replacingOccurrences(of: #"```[\s\S]*?```"#, with: "code block omitted.", options: .regularExpression)
        // Bold/italic markers
        result = result.replacingOccurrences(of: #"\*\*(.+?)\*\*"#, with: "$1", options: .regularExpression)
        result = result.replacingOccurrences(of: #"\*(.+?)\*"#, with: "$1", options: .regularExpression)
        result = result.replacingOccurrences(of: #"__(.+?)__"#, with: "$1", options: .regularExpression)
        result = result.replacingOccurrences(of: #"_(.+?)_"#, with: "$1", options: .regularExpression)
        // Inline code
        result = result.replacingOccurrences(of: #"`(.+?)`"#, with: "$1", options: .regularExpression)
        // Headers
        result = result.replacingOccurrences(of: #"(?m)^#{1,6}\s"#, with: "", options: .regularExpression)
        // Bullets
        result = result.replacingOccurrences(of: #"(?m)^[-*•]\s"#, with: "", options: .regularExpression)
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Synth delegate bridge

    private class SynthDelegate: NSObject, AVSpeechSynthesizerDelegate {
        weak var manager: VoiceManager?
        init(manager: VoiceManager) { self.manager = manager }

        func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
            DispatchQueue.main.async {
                self.manager?.isSpeaking = false
                self.manager?.speakingMessageID = nil
            }
        }
        func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
            DispatchQueue.main.async {
                self.manager?.isSpeaking = false
                self.manager?.speakingMessageID = nil
            }
        }
    }
}
