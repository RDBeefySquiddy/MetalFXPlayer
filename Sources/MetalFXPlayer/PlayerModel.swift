import AppKit
import AVFoundation
import Combine
import MetalFX
import PlayerCore
import OSLog

struct TrackChoice: Identifiable {
    let id: Int
    let title: String
    let option: AVMediaSelectionOption?
}

@MainActor
final class PlayerModel: ObservableObject {
    let player = AVPlayer()
    let log = Logger(subsystem: "com.ardi.MetalFXPlayer", category: "Playback")
    @Published var title = "MetalFXPlayer"
    @Published var errorMessage: String?
    @Published var playing = false
    @Published var duration: Double = 0
    @Published var position: Double = 0
    @Published var volume: Double = 1 { didSet { player.volume = Float(volume) } }
    @Published var speed: Float = 1 { didSet { if playing { player.rate = speed } } }
    @Published var metalFX = true
    @Published var aspect: AspectMode = .fit
    @Published var target: OutputTarget = .auto
    @Published var trimVertical: Double = 0
    @Published var showDiagnostics = true
    @Published var nativeReason: String?
    @Published var audioChoices: [TrackChoice] = []
    @Published var subtitleChoices: [TrackChoice] = []
    @Published var selectedAudio = 0
    @Published var selectedSubtitle = -1
    @Published var diagnostics = "Open a local video to begin."
    var output: AVPlayerItemVideoOutput?
    var sourceSize = CGSize.zero
    var sourceFPS: Float = 0
    var generation = 0
    var hdr = false
    var rendererFailure: String?
    var rendererUnavailableReason: String?
    private var audioGroup: AVMediaSelectionGroup?
    private var subtitleGroup: AVMediaSelectionGroup?
    private var timeObserver: Any?
    private var statusObserver: NSKeyValueObservation?
    private var openTask: Task<Void, Never>?
    private var colorOrTransformFallback: String?

    init() {
        player.automaticallyWaitsToMinimizeStalling = true
        timeObserver = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.25, preferredTimescale: 600), queue: .main) { [weak self] time in
            Task { @MainActor in
                guard let self else { return }
                self.position = max(0, time.seconds.isFinite ? time.seconds : 0)
                self.playing = self.player.rate != 0
            }
        }
    }

    func openPanel() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.movie, .video, .mpeg4Movie, .quickTimeMovie]
        panel.allowsOtherFileTypes = true
        panel.canChooseDirectories = false
        if panel.runModal() == .OK, let url = panel.url { open(url) }
    }

    func open(_ url: URL) {
        guard url.isFileURL else { errorMessage = "Choose a local video file."; return }
        openTask?.cancel()
        player.pause()
        player.replaceCurrentItem(with: nil)
        output = nil
        generation += 1
        let currentGeneration = generation
        title = url.lastPathComponent
        errorMessage = nil
        nativeReason = "Inspecting video…"
        diagnostics = "Loading video…"
        duration = 0; position = 0; playing = false
        audioChoices = []; subtitleChoices = []; audioGroup = nil; subtitleGroup = nil
        selectedSubtitle = -1; selectedAudio = 0
        sourceSize = .zero; sourceFPS = 0; hdr = false
        rendererFailure = nil; colorOrTransformFallback = nil
        statusObserver = nil
        openTask = Task { [weak self] in
            guard let self else { return }
            do {
                let asset = AVURLAsset(url: url)
                guard try await asset.load(.isPlayable) else {
                    throw PlayerError.unsupported
                }
                guard let track = try await asset.loadTracks(withMediaType: .video).first else {
                    throw PlayerError.noVideo
                }
                let size = try await track.load(.naturalSize)
                let transform = try await track.load(.preferredTransform)
                let descriptions = try await track.load(.formatDescriptions)
                let fps = try await track.load(.nominalFrameRate)
                let assetDuration = try await asset.load(.duration)
                let audio = try await asset.loadMediaSelectionGroup(for: .audible)
                let subtitles = try await asset.loadMediaSelectionGroup(for: .legible)
                try Task.checkCancellation()
                guard self.generation == currentGeneration else { return }
                self.sourceSize = size
                self.sourceFPS = fps
                self.hdr = descriptions.contains { description in
                    let extensions = (CMFormatDescriptionGetExtensions(description) as NSDictionary?) ?? [:]
                    let transfer = extensions[kCMFormatDescriptionExtension_TransferFunction] as? String
                    let codec = CMFormatDescriptionGetMediaSubType(description)
                    // Dolby Vision HEVC sample entries: dvc1 and dvh1.
                    return transfer == (kCVImageBufferTransferFunction_SMPTE_ST_2084_PQ as String) ||
                        transfer == (kCVImageBufferTransferFunction_ITU_R_2100_HLG as String) ||
                        codec == 0x64766331 || codec == 0x64766831
                }
                let rec709 = kCVImageBufferColorPrimaries_ITU_R_709_2 as String
                let wideColor = descriptions.contains { description in
                    let ext = (CMFormatDescriptionGetExtensions(description) as NSDictionary?) ?? [:]
                    guard let primaries = ext[kCMFormatDescriptionExtension_ColorPrimaries] as? String else { return false }
                    return primaries != rec709
                }
                // Preserve orientation, anamorphic pixels, and wide gamut through the native renderer.
                let nonSquarePixels = descriptions.contains { d in
                    let presentation = CMVideoFormatDescriptionGetPresentationDimensions(d, usePixelAspectRatio: true, useCleanAperture: true)
                    return abs(presentation.width - size.width) > 1 || abs(presentation.height - size.height) > 1
                }
                if transform != .identity { self.colorOrTransformFallback = "Video orientation transform: native playback" }
                else if nonSquarePixels { self.colorOrTransformFallback = "Pixel aspect ratio / clean aperture: native playback" }
                else if wideColor { self.colorOrTransformFallback = "Wide-gamut color: native playback" }
                self.duration = assetDuration.seconds.isFinite ? max(0, assetDuration.seconds) : 0
                self.audioGroup = audio; self.subtitleGroup = subtitles
                self.audioChoices = (audio?.options ?? []).enumerated().map { TrackChoice(id: $0.offset, title: $0.element.displayName, option: $0.element) }
                self.subtitleChoices = [TrackChoice(id: -1, title: "Off", option: nil)] +
                    (subtitles?.options ?? []).enumerated().map { TrackChoice(id: $0.offset, title: $0.element.displayName, option: $0.element) }
                let item = AVPlayerItem(asset: asset)
                let videoOutput = AVPlayerItemVideoOutput(pixelBufferAttributes: [
                    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
                    kCVPixelBufferMetalCompatibilityKey as String: true,
                    kCVPixelBufferIOSurfacePropertiesKey as String: [String: String](),
                    kCVImageBufferColorPrimariesKey as String: kCVImageBufferColorPrimaries_ITU_R_709_2 as String,
                    kCVImageBufferTransferFunctionKey as String: kCVImageBufferTransferFunction_sRGB as String,
                    kCVImageBufferYCbCrMatrixKey as String: kCVImageBufferYCbCrMatrix_ITU_R_709_2 as String
                ])
                item.add(videoOutput)
                self.output = videoOutput
                if let subtitles { item.select(nil, in: subtitles) }
                if let audio, let selected = item.currentMediaSelection.selectedMediaOption(in: audio),
                   let index = audio.options.firstIndex(of: selected) { self.selectedAudio = index }
                self.player.replaceCurrentItem(with: item)
                self.statusObserver = item.observe(\.status, options: [.new]) { [weak self] item, _ in
                    let message = item.status == .failed ? item.error?.localizedDescription ?? "Playback failed" : nil
                    Task { @MainActor in
                        guard let self, self.generation == currentGeneration else { return }
                        if let message { self.errorMessage = message; self.log.error("Playback failed: \(message, privacy: .public)") }
                    }
                }
                self.updateNativeReason()
                self.player.playImmediately(atRate: self.speed)
                self.playing = true
                self.log.info("Opened local video; \(Int(size.width)) × \(Int(size.height)), HDR: \(self.hdr)")
            } catch is CancellationError { return }
            catch {
                guard self.generation == currentGeneration else { return }
                self.nativeReason = nil
                self.errorMessage = "\(error.localizedDescription) This version uses AVFoundation. MP4 and MOV are the primary formats; MKV and some codecs need a future playback backend."
            }
        }
    }

    func updateNativeReason() {
        if hdr { nativeReason = "HDR: native AVPlayerLayer (MetalFX bypassed)" }
        else if let colorOrTransformFallback { nativeReason = colorOrTransformFallback }
        else if selectedSubtitle >= 0 { nativeReason = "Subtitles: native composition (MetalFX bypassed)" }
        else { nativeReason = rendererUnavailableReason ?? rendererFailure }
        if nativeReason != nil { output?.suppressesPlayerRendering = false }
        else { output?.suppressesPlayerRendering = true }
    }

    func selectAudio(_ id: Int) {
        selectedAudio = id
        if let audioGroup, let choice = audioChoices.first(where: { $0.id == id }) {
            player.currentItem?.select(choice.option, in: audioGroup)
        }
    }
    func selectSubtitle(_ id: Int) {
        selectedSubtitle = id
        if let subtitleGroup, let choice = subtitleChoices.first(where: { $0.id == id }) {
            player.currentItem?.select(choice.option, in: subtitleGroup)
        }
        updateNativeReason()
    }
    func togglePlayback() {
        guard player.currentItem != nil else { openPanel(); return }
        if player.rate == 0 {
            if duration > 0 && position >= duration - 0.1 { seek(0) }
            player.playImmediately(atRate: speed); playing = true
        } else { player.pause(); playing = false }
    }
    func seek(_ seconds: Double) {
        player.seek(to: CMTime(seconds: min(max(0, seconds), duration), preferredTimescale: 600),
                    toleranceBefore: .zero, toleranceAfter: .zero)
    }
    func fullscreen() { NSApp.keyWindow?.toggleFullScreen(nil) }
    var droppedFrames: String {
        guard let events = player.currentItem?.accessLog()?.events, !events.isEmpty else { return "Unavailable (local AVPlayer)" }
        return String(events.reduce(0) { $0 + $1.numberOfDroppedVideoFrames })
    }
}

enum PlayerError: LocalizedError {
    case unsupported, noVideo
    var errorDescription: String? {
        switch self {
        case .unsupported: return "AVFoundation cannot play this file."
        case .noVideo: return "No playable video track was found."
        }
    }
}
