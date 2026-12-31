import FluidAudio
import Foundation

// Downloads, loads and runs the Parakeet v2 (English) speech model.
actor Transcriber {
    enum TranscriberError: Error { case notReady }

    private var manager: AsrManager?

    static func isModelDownloaded() -> Bool {
        AsrModels.modelsExist(at: AsrModels.defaultCacheDirectory(for: .v2), version: .v2)
    }

    // Downloads the model only if it is missing, then loads it.
    func prepare(progress: @escaping ProgressHandler) async throws {
        let models = try await AsrModels.downloadAndLoad(version: .v2, progressHandler: progress)
        let newManager = AsrManager(config: .default)
        try await newManager.loadModels(models)
        manager = newManager
    }

    func transcribe(_ url: URL) async throws -> String {
        guard let manager else { throw TranscriberError.notReady }
        let layers = await manager.decoderLayerCount
        var state = try TdtDecoderState(decoderLayers: layers)
        let result = try await manager.transcribe(url, decoderState: &state)
        return result.text
    }
}
