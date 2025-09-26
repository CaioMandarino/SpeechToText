//
//  SpeechManager.swift
//  TestDependence
//
//  Created by Caio Mandarino on 26/09/25.
//

import SwiftUI

/// ViewModel que controla o serviço de transcrição e expõe os dados para a UI.
@available(iOS 13.0, *)
public final class SpeechToTextViewModel: ObservableObject {
    
    ///Transcrição em tempo real para UI.
    @Published public var transcript: String = ""
    
    /// Indica se a transcrição está ativa.
    @Published public var isRunning: Bool = false
    
    /// Erro atual da transcrição, exposto para a UI.
    @Published public var errorMessage: Error?
    
    /// Serviço de transcrição usado pelo ViewModel.
    private let service: any SpeechToTextProtocol
    
    /// Referência da task de transcrição em andamento.
    private var transcriptionTask: Task<Void, Never>?
    
    /// Inicializa a ViewModel com o serviço de transcrição.
    public init(service: any SpeechToTextProtocol = SpeechToTextService() ) {
        self.service = service
    }
    
    /// Inicia a transcrição em tempo real.
    @MainActor
    public func startRecording() async {
        guard isRunning == false else { return }
        isRunning = true
        
        transcriptionTask = Task {
                do {
                    try await service.authorize()

                    let stream = await service.startTranscribe()
                    
                    for try await partialResult in stream {
                        self.transcript = partialResult
                    }
                } catch {
                    self.errorMessage = error
                }
            }
    }
    
    /// Encerra a transcrição em tempo real.
    @MainActor
    public func stopRecording() async {
        guard isRunning else { return }
        
        isRunning = false
        transcriptionTask?.cancel()
        transcriptionTask = nil
        transcript = ""
        
        Task {
            await service.stopTranscribe()
        }
    }
}
