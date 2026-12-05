import AudioToolbox
import AVFoundation
import CoreMedia
import CryptoKit
import Foundation
import MediaIO
import XCTest
@testable import VideoEngine

final class NovaCutAudioTests: XCTestCase {
    @MainActor
    func testMusicVoicePlacementAndDecodedMixEnvelope() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        let fixture = try XCTUnwrap(Bundle(for: Self.self).url(
            forResource: "source-a", withExtension: "mov", subdirectory: "VideoEditorFixtures"
        ))
        let musicURL = root.appendingPathComponent("配乐.wav")
        let voiceURL = root.appendingPathComponent("旁白.wav")
        try writeTone(to: musicURL, seconds: 3, frequency: 990, amplitude: 0.32)
        try writeTone(to: voiceURL, seconds: 0.5, frequency: 1370, amplitude: 0.24)

        let library = MediaLibrary(directory: root.appendingPathComponent("Media"))
        let editor = EditorState(library: library, draftDirectory: root.appendingPathComponent("Drafts"))
        let importJob = try XCTUnwrap(editor.importURLs([fixture]))
        await importJob.value
        NSLog("NovaCut mix: source imported")
        let peaks = await MedioResuelto.formaDeOnda(url: fixture, puntos: 24)
        let waveform = try XCTUnwrap(peaks)
        XCTAssertEqual(waveform.count, 24)
        XCTAssertGreaterThan(waveform.max() ?? 0, 0.02)
        let originalAudio = try XCTUnwrap(editor.originalSoundTrack)
        XCTAssertFalse(originalAudio.clips.isEmpty)
        XCTAssertEqual(editor.montaje.duracion, 60)
        editor.fijarVolumenPista(originalAudio.id, -12)

        let bundled = try XCTUnwrap(Bundle.main.url(forResource: "music-box", withExtension: "m4a", subdirectory: "Music"))
        await editor.placeAudio(at: bundled, label: "晶莹八音盒", voice: false)
        let builtIn = try XCTUnwrap(editor.musicTrack?.clips.first)
        XCTAssertEqual(builtIn.nombre, "晶莹八音盒")
        XCTAssertEqual(builtIn.fin, 60)
        await editor.placeAudio(at: musicURL, label: "配乐", voice: false)
        let musicTrack = try XCTUnwrap(editor.musicTrack)
        let music = try XCTUnwrap(musicTrack.clips.first)
        XCTAssertNotEqual(music.id, builtIn.id)
        XCTAssertEqual(music.inicio, 0)
        XCTAssertEqual(music.fin, 60)
        editor.fijarVolumenPista(musicTrack.id, -6)
        editor.fijarFundidos(music.id, entrada: 8, salida: 8)
        editor.setVoiceClarity(true)
        editor.seek(toFrame: 24)
        await editor.placeAudio(at: voiceURL, label: "合成旁白", voice: true)
        NSLog("NovaCut mix: media placed")
        let voiceTrack = try XCTUnwrap(editor.montaje.pistasDeAudio.dropFirst(2).first)
        let voice = try XCTUnwrap(voiceTrack.clips.first)
        XCTAssertEqual(voice.inicio, 24)
        XCTAssertEqual(voice.duracion, 15)
        XCTAssertEqual(editor.musicTrack?.fuenteDeDucking, voiceTrack.id)
        XCTAssertEqual(editor.musicTrack?.duckingActivo, true)
        let mixed = editor.montaje

        editor.undo()
        XCTAssertEqual(editor.montaje.pista(voiceTrack.id)?.clips.isEmpty, true)
        editor.redo()
        XCTAssertEqual(editor.montaje, mixed)
        let broken = root.appendingPathComponent("损坏.wav")
        try Data("Unreadable audio".utf8).write(to: broken)
        let media = editor.media
        await editor.placeAudio(at: broken, label: "损坏", voice: true)
        XCTAssertEqual(editor.montaje, mixed)
        XCTAssertEqual(editor.media.map(\.id), media.map(\.id))
        XCTAssertTrue(editor.status.contains("无法读取音频"))

        let project = root.appendingPathComponent("混音工程.editorcito")
        try editor.saveProject(at: project)
        let reopened = EditorState(library: library, draftDirectory: root.appendingPathComponent("Reopened"))
        await reopened.cargarProyecto(desde: project)
        NSLog("NovaCut mix: project reopened")
        XCTAssertEqual(reopened.montaje, mixed)

        let output = root.appendingPathComponent("实际混音.mp4")
        try await exportMP4(reopened, to: output)

        let windows = [0.06..<0.12, 0.4..<0.5, 0.99..<1.09, 1.45..<1.55, 1.90..<1.96]
        let levels = try await Self.measureTones(in: output, windows: windows)
        let full = levels[1].music
        XCTAssertGreaterThan(full, 0.045)
        XCTAssertLessThan(full, 0.23)
        XCTAssertLessThan(levels[0].music, full * 0.65)
        XCTAssertLessThan(levels[2].music, full * 0.55)
        XCTAssertGreaterThan(levels[2].voice, 0.06)
        XCTAssertLessThan(levels[1].voice, 0.025)
        XCTAssertGreaterThan(levels[3].music, full * 0.75)
        XCTAssertLessThan(levels[4].music, full * 0.65)

        reopened.alternarPista(musicTrack.id, .silencio)
        let muted = root.appendingPathComponent("配乐静音.mp4")
        try await exportMP4(reopened, to: muted)
        let mutedLevels = try await Self.measureTones(in: muted, windows: windows)
        XCTAssertLessThan(mutedLevels[1].music, full * 0.15)
        XCTAssertGreaterThan(mutedLevels[2].voice, 0.06)
        reopened.seleccionarClip(music.id)
        reopened.removeSelectedClip()
        XCTAssertEqual(reopened.musicTrack?.clips.isEmpty, true)
        reopened.undo()
        XCTAssertEqual(reopened.musicTrack?.clips.map(\.id), [music.id])
        XCTAssertEqual(reopened.musicTrack?.silenciada, true)

        reopened.alternarPista(musicTrack.id, .silencio)
        reopened.fijarEcualizacion([BandaDeEQ(frecuencia: 990, gananciaDB: -6, calidad: 0.8, tipo: .pico)],
                                    enPista: musicTrack.id)
        let equalized = root.appendingPathComponent("配乐均衡.mp4")
        try await exportMP4(reopened, to: equalized)
        let equalizedLevels = try await Self.measureTones(in: equalized, windows: windows)
        XCTAssertGreaterThan(equalizedLevels[1].music, full * 0.3)
        XCTAssertLessThan(equalizedLevels[1].music, full * 0.7)
        XCTAssertEqual(equalizedLevels[2].voice, levels[2].voice, accuracy: 0.018)
    }

    @MainActor
    func testVoiceCaptureHonorsPermissionAndPlacesRecordedSamples() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        let fixture = try XCTUnwrap(Bundle(for: Self.self).url(
            forResource: "source-a", withExtension: "mov", subdirectory: "VideoEditorFixtures"
        ))
        let recorded = root.appendingPathComponent("录音.m4a")
        try writeTone(to: recorded, seconds: 0.5, frequency: 1370, amplitude: 0.24)
        let library = MediaLibrary(directory: root.appendingPathComponent("Media"))
        let editor = EditorState(library: library, draftDirectory: root.appendingPathComponent("Drafts"))
        let importJob = try XCTUnwrap(editor.importURLs([fixture]))
        await importJob.value
        let initial = editor.montaje
        let denied = try XCTUnwrap(editor.startVoiceRecording(authorize: { false }, beginCapture: { _ in
            XCTFail("拒绝授权后不应启动音频采集。")
            return nil
        }))
        await denied.value
        XCTAssertFalse(editor.isRecording)
        XCTAssertFalse(editor.isRequestingMicrophone)
        XCTAssertEqual(editor.montaje, initial)
        XCTAssertTrue(editor.status.contains("麦克风未获授权"))

        let unavailable = try XCTUnwrap(editor.startVoiceRecording(authorize: { true }, beginCapture: { _ in nil }))
        await unavailable.value
        XCTAssertFalse(editor.isRecording)
        XCTAssertEqual(editor.montaje, initial)
        XCTAssertTrue(editor.status.contains("未找到麦克风"))

        editor.seek(toFrame: 20)
        var captureURL: URL?
        var stopped = false
        let recording = try XCTUnwrap(editor.startVoiceRecording(authorize: { true }, beginCapture: { output in
            captureURL = output
            try FileManager.default.copyItem(at: recorded, to: output)
            return { stopped = true }
        }))
        await recording.value
        XCTAssertTrue(editor.isRecording)
        XCTAssertFalse(editor.isRequestingMicrophone)
        XCTAssertEqual(editor.montaje, initial)

        let finished = try XCTUnwrap(editor.stopVoiceRecording())
        await finished.value
        XCTAssertTrue(stopped)
        XCTAssertFalse(editor.isRecording)
        let input = try XCTUnwrap(captureURL)
        XCTAssertFalse(FileManager.default.fileExists(atPath: input.path))
        let track = try XCTUnwrap(editor.montaje.pistasDeAudio.dropFirst(2).first)
        let voice = try XCTUnwrap(track.clips.first)
        XCTAssertEqual(voice.nombre, "旁白录音")
        XCTAssertEqual(voice.inicio, 20)
        XCTAssertEqual(voice.duracion, 15)
        let media = try XCTUnwrap(editor.media.first { $0.id == voice.mediaID })
        let waveform = await MedioResuelto.formaDeOnda(url: media.url, puntos: 12)
        let samples = try XCTUnwrap(waveform)
        XCTAssertGreaterThan(samples.max() ?? 0, 0.12)

        let project = root.appendingPathComponent("录音工程.editorcito")
        try editor.saveProject(at: project)
        let reopened = EditorState(library: library, draftDirectory: root.appendingPathComponent("Reopened"))
        await reopened.cargarProyecto(desde: project)
        XCTAssertEqual(reopened.montaje, editor.montaje)
        XCTAssertEqual(reopened.media.first { $0.id == voice.mediaID }?.url, media.url)
    }

    @MainActor
    private func exportMP4(_ editor: EditorState, to url: URL) async throws {
        NSLog("NovaCut mix: export enqueued %@", url.lastPathComponent)
        editor.exportMovie(preset: .mp4, to: url)
        let deadline = ContinuousClock.now + .seconds(30)
        while editor.isExporting, ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(25))
        }
        let status = editor.status
        if editor.isExporting { editor.cancelarExportacion() }
        _ = try XCTUnwrap(editor.exportReceipt == url ? url : nil, status)
        NSLog("NovaCut mix: export completed %@", url.lastPathComponent)
    }

    func testMicrophoneUsageAndLicensedMusicAreBundled() throws {
        let description = try XCTUnwrap(Bundle.main.object(forInfoDictionaryKey: "NSMicrophoneUsageDescription") as? String)
        XCTAssertTrue(description.contains("录制旁白"))
        XCTAssertTrue(description.contains("只保存在这台 Mac"))
        let licensedTracks = [
            "warm-piano": "04adfbb2741285e95570508fb4dca75418911ad19fcb924a6ca499c5ede1491e",
            "music-box": "60bf485ab56941198cfb6770e702c497f0c88f31fa17a153210422dfdb349202",
            "sunny-acoustic": "2b8f27b038b9cb61764926db6d4c36c93793069d54d818e63d6c679028e1d3db",
            "starry-nocturne": "9a49a6fa250b5194ebe32822fc6c8747431642156f0185e62144ed2aef023a73",
        ]
        for (track, expected) in licensedTracks {
            let resource = try XCTUnwrap(Bundle.main.url(forResource: track, withExtension: "m4a", subdirectory: "Music"))
            let hash = SHA256.hash(data: try Data(contentsOf: resource)).map { String(format: "%02x", $0) }.joined()
            XCTAssertEqual(hash, expected)
        }
        let notices = try XCTUnwrap(Bundle.main.url(forResource: "iosps-original-bgm", withExtension: "txt", subdirectory: "Notices"))
        XCTAssertTrue(try String(contentsOf: notices, encoding: .utf8).contains("CC0-1.0"))
    }

    private func writeTone(to url: URL, seconds: Double, frequency: Double, amplitude: Double) throws {
        let sampleRate = 48_000.0
        let format = try XCTUnwrap(AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1))
        let frames = AVAudioFrameCount(seconds * sampleRate)
        let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames))
        buffer.frameLength = frames
        let samples = try XCTUnwrap(buffer.floatChannelData)[0]
        for frame in 0..<Int(frames) {
            samples[frame] = Float(amplitude * sin(2 * Double.pi * frequency * Double(frame) / sampleRate))
        }
        let settings: [String: Any] = url.pathExtension == "m4a"
            ? [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: sampleRate, AVNumberOfChannelsKey: 1]
            : format.settings
        let file = try AVAudioFile(forWriting: url, settings: settings, commonFormat: .pcmFormatFloat32, interleaved: false)
        try file.write(from: buffer)
    }

    private struct Probe {
        var musicReal = 0.0
        var musicImaginary = 0.0
        var voiceReal = 0.0
        var voiceImaginary = 0.0
        var count = 0

        mutating func add(sample: Double, at time: Double) {
            let musicPhase = 2 * Double.pi * 990 * time
            let voicePhase = 2 * Double.pi * 1370 * time
            musicReal += sample * cos(musicPhase)
            musicImaginary += sample * sin(musicPhase)
            voiceReal += sample * cos(voicePhase)
            voiceImaginary += sample * sin(voicePhase)
            count += 1
        }

        var amplitudes: (music: Double, voice: Double) {
            let normalization = 2 / Double(max(1, count))
            return (hypot(musicReal, musicImaginary) * normalization,
                    hypot(voiceReal, voiceImaginary) * normalization)
        }
    }

    @concurrent
    private static func measureTones(
        in file: URL,
        windows: [Range<Double>]
    ) async throws -> [(music: Double, voice: Double)] {
        NSLog("NovaCut mix: AAC decode began %@", file.lastPathComponent)
        let asset = AVURLAsset(url: file)
        let track = try await asset.loadTracks(withMediaType: .audio).first
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: try XCTUnwrap(track), outputSettings: [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVLinearPCMIsFloatKey: true,
            AVLinearPCMBitDepthKey: 32,
            AVLinearPCMIsNonInterleaved: false,
        ])
        try reader.add(XCTUnwrap(reader.canAdd(output) ? output : nil))
        _ = try XCTUnwrap(reader.startReading() ? true : nil, String(describing: reader.error))
        var probes = Array(repeating: Probe(), count: windows.count)
        while let sample = output.copyNextSampleBuffer() {
            let description = try XCTUnwrap(CMSampleBufferGetFormatDescription(sample))
            let format = try XCTUnwrap(CMAudioFormatDescriptionGetStreamBasicDescription(description)).pointee
            let channels = Int(format.mChannelsPerFrame)
            let block = try XCTUnwrap(CMSampleBufferGetDataBuffer(sample))
            let frames = CMSampleBufferGetNumSamples(sample)
            let start = CMSampleBufferGetPresentationTimeStamp(sample).seconds
            guard channels > 0, frames > 0, start.isFinite, format.mSampleRate > 0 else { continue }
            var samples = Array(repeating: Float.zero, count: frames * channels)
            let status = try samples.withUnsafeMutableBytes { bytes in
                CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: bytes.count,
                                           destination: try XCTUnwrap(bytes.baseAddress))
            }
            XCTAssertEqual(status, kCMBlockBufferNoErr)
            for frame in 0..<frames {
                let time = start + Double(frame) / format.mSampleRate
                if let index = windows.firstIndex(where: { $0.contains(time) }) {
                    probes[index].add(sample: Double(samples[frame * channels]), at: time)
                }
            }
        }
        XCTAssertEqual(reader.status, .completed, String(describing: reader.error))
        XCTAssertTrue(probes.allSatisfy { $0.count > 1000 })
        NSLog("NovaCut mix: AAC decode completed %@", file.lastPathComponent)
        return probes.map(\.amplitudes)
    }
}
