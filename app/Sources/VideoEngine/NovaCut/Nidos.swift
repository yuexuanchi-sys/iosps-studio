// Adapted from MIT-licensed NovaCut (722178133bc8d82592ddc093382511e3e8e591b2).
import AVFoundation
import Foundation

enum ServicioDeNidos {

    static func carpetaDeNidos() throws -> URL {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let carpeta = base.appendingPathComponent("IOSPS/NovaCut/NestedClips", isDirectory: true)
        try FileManager.default.createDirectory(at: carpeta, withIntermediateDirectories: true)
        return carpeta
    }

    static func renderizar(
        _ linea: LineaDeTiempo,
        medios: [UUID: MedioResuelto],
        id: UUID,
        isolation: isolated (any Actor)? = #isolation
    ) async throws -> URL {
        let preparados = await ConformadorVFR.preparar(medios: medios, para: linea.timebase)
        guard preparados.fallos.isEmpty else {
            throw ErrorDeConformadoVFR.incompleto(preparados.fallos)
        }
        let render = ConstructorDeMontaje.construir(linea, medios: preparados.medios)
        guard !render.estaVacio else { throw EditorError.exportFailed }
        let url = try carpetaDeNidos()
            .appendingPathComponent("nido-\(id.uuidString)")
            .appendingPathExtension("mov")

        guard let session = AVAssetExportSession(
            asset: render.composicion,
            presetName: AVAssetExportPresetAppleProRes422LPCM
        ) else { throw EditorError.exportUnavailable }

        let temporal = EscrituraAtomica.temporal(para: url)
        defer { try? FileManager.default.removeItem(at: temporal) }
        session.videoComposition = render.composicionDeVideo
        session.audioMix = render.mezclaDeAudio
        session.shouldOptimizeForNetworkUse = false
        if #available(macOS 15.0, *) {
            try await session.export(to: temporal, as: .mov)
        } else {
            session.outputURL = temporal
            session.outputFileType = .mov
            await session.export()
            guard session.status == .completed else { throw session.error ?? EditorError.exportFailed }
        }
        try Task.checkCancellation()
        try EscrituraAtomica.instalar(temporal, en: url)
        return url
    }
}
