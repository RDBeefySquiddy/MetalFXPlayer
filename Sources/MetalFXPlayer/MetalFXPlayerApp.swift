import AppKit
import SwiftUI
import PlayerCore
import UniformTypeIdentifiers

struct MetalFXPlayerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @StateObject private var model = PlayerModel()
    var body: some Scene {
        Window("MetalFXPlayer", id: "player") {
            ContentView(model: model)
                .frame(minWidth: 760, minHeight: 440)
                .onOpenURL { model.open($0) }
                .onAppear { delegate.model = model }
        }
        .defaultSize(width: 1100, height: 700)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Open Video…", action: model.openPanel).keyboardShortcut("o")
            }
            CommandMenu("Playback") {
                Button("Play / Pause", action: model.togglePlayback).keyboardShortcut(.space, modifiers: [])
                Button("Back 10 Seconds") { model.seek(model.position - 10) }.keyboardShortcut(.leftArrow, modifiers: [])
                Button("Forward 10 Seconds") { model.seek(model.position + 10) }.keyboardShortcut(.rightArrow, modifiers: [])
                Button("Fullscreen", action: model.fullscreen).keyboardShortcut("f", modifiers: [.command, .control])
                Toggle("MetalFX Spatial", isOn: $model.metalFX).keyboardShortcut("m")
                Toggle("Diagnostics", isOn: $model.showDiagnostics).keyboardShortcut("d")
            }
        }
    }
}

@main
enum PlayerEntry {
    @MainActor static func main() {
        if ProcessInfo.processInfo.arguments.contains("--gpu-self-test") {
            do { try GPUSelfTest.run(); exit(0) }
            catch { fputs("GPU SELF TEST FAILED: \(error)\n", stderr); exit(1) }
        }
        MetalFXPlayerApp.main()
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    weak var model: PlayerModel?
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

struct ContentView: View {
    @ObservedObject var model: PlayerModel
    @State private var editingSeek = false
    @State private var seekPosition: Double = 0
    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .topLeading) {
                Color.black
                PlayerSurface(model: model)
                if model.player.currentItem == nil {
                    VStack(spacing: 12) {
                        Image(systemName: "play.rectangle").font(.system(size: 48)).foregroundStyle(.secondary)
                        Text("Open or drop a local video").font(.title2)
                        Text("Native MetalFX Spatial · Fit or crop to your screen").foregroundStyle(.secondary)
                        Button("Open Video…", action: model.openPanel).buttonStyle(.borderedProminent)
                    }.frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                if model.showDiagnostics {
                    Text(model.nativeReason.map { "MetalFX BYPASSED\n\($0)\nAVPlayerLayer · \(model.hdr ? "HDR" : "SDR")\nDecoder: managed by AVFoundation; not exposed\nManual bar trim is unavailable in native fallback." } ?? model.diagnostics)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.white)
                        .padding(10).background(.black.opacity(0.75), in: RoundedRectangle(cornerRadius: 6))
                        .padding(12).allowsHitTesting(false)
                }
            }
            HStack {
                Button(action: model.openPanel) { Image(systemName: "folder") }.help("Open local video (⌘O)")
                Button(action: model.togglePlayback) { Image(systemName: model.playing ? "pause.fill" : "play.fill") }
                Text(formatTime(editingSeek ? seekPosition : model.position)).monospacedDigit().frame(width: 58)
                Slider(value: Binding(get: { editingSeek ? seekPosition : model.position }, set: { seekPosition = $0 }),
                       in: 0...max(1, model.duration), onEditingChanged: { editing in
                           if editing { seekPosition = model.position }
                           editingSeek = editing
                           if !editing { model.seek(seekPosition) }
                       }).disabled(model.duration <= 0)
                Text(formatTime(model.duration)).monospacedDigit().frame(width: 58)
                Image(systemName: "speaker.wave.2")
                Slider(value: $model.volume, in: 0...1).frame(width: 85)
                Button(action: model.fullscreen) { Image(systemName: "arrow.up.left.and.arrow.down.right") }
            }.padding(10)
            HStack(spacing: 14) {
                Toggle("MetalFX", isOn: $model.metalFX).toggleStyle(.switch).controlSize(.small)
                Picker("Aspect", selection: $model.aspect) {
                    ForEach(AspectMode.allCases) { Text($0.rawValue).tag($0) }
                }.frame(width: 190)
                Picker("Output", selection: $model.target) {
                    ForEach(OutputTarget.allCases) { Text($0.rawValue).tag($0) }
                }.frame(width: 220)
                Menu("Tracks / Speed") {
                    Picker("Audio", selection: Binding(get: { model.selectedAudio }, set: model.selectAudio)) {
                        ForEach(model.audioChoices) { Text($0.title).tag($0.id) }
                    }
                    Picker("Subtitles", selection: Binding(get: { model.selectedSubtitle }, set: model.selectSubtitle)) {
                        ForEach(model.subtitleChoices) { Text($0.title).tag($0.id) }
                    }
                    Picker("Speed", selection: $model.speed) {
                        ForEach([Float(0.5), 0.75, 1, 1.25, 1.5, 2], id: \.self) { Text(String(format: "%.2g×", $0)).tag($0) }
                    }
                    Divider()
                    Button("No encoded bar trim") { model.trimVertical = 0 }
                    Button("Trim 12.5% top / bottom") { model.trimVertical = 0.125 }
                }
                Spacer(minLength: 0)
                Toggle("Stats", isOn: $model.showDiagnostics).toggleStyle(.checkbox)
            }.padding(.horizontal, 12).padding(.bottom, 10)
        }
        .background(.black).preferredColorScheme(.dark)
        .navigationTitle(model.title)
        .onDrop(of: [UTType.fileURL.identifier], isTargeted: nil) { providers in
            guard let provider = providers.first else { return false }
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                if let url { Task { @MainActor in model.open(url) } }
            }
            return true
        }
        .alert("Cannot play video", isPresented: Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } })) {
            Button("OK") { model.errorMessage = nil }
        } message: { Text(model.errorMessage ?? "") }
    }
    private func formatTime(_ value: Double) -> String {
        let seconds = Int(max(0, value.isFinite ? value : 0))
        return seconds >= 3600 ? String(format: "%d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60) : String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}
