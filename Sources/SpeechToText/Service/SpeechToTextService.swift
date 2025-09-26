//
//  SpeechManager.swift
//  TestDependence
//
//  Created by Caio Mandarino on 24/09/25.
//

@preconcurrency import Speech
import AVFoundation

/// Serviço de transcrição de áudio em texto.
///
/// Cuida de pedir permissões, configurar a captura de áudio
/// e transformar a fala em texto de forma contínua.
@available(iOS 13.0.0, *)
public final actor SpeechToTextService: SpeechToTextProtocol {
    
    /// String que acumula todos os resultados parciais e finais da transcrição.
    ///
    /// Essa propriedade é atualizada progressivamente durante o processo de
    /// reconhecimento de fala.
    public private(set) var accumulatedText: String = ""
    
    /// Reconhecedor de fala usado para converter áudio em texto.
    /// Pode ser `nil` se o `Locale` informado não for suportado.
    private let recognizer: SFSpeechRecognizer?
    
    /// Responsável por capturar o áudio do microfone durante a transcrição.
    private var audioEngine: AVAudioEngine?
    
    /// Requisição que envia os buffers de áudio para o reconhecedor de fala.
    private var request: SFSpeechAudioBufferRecognitionRequest?
    
    /// Referência da task de reconhecimento em andamento, usada para cancelamento.
    private var task: SFSpeechRecognitionTask?
    
    /// Inicializa o serviço definindo o `Locale`.
    /// Por padrão, usa português do Brasil (`pt-BR`).
    public init(locale: Locale = Locale(identifier: "pt-BR") ) {
        self.recognizer = SFSpeechRecognizer(locale: locale)
    }
    
    // MARK: - API
    
    public func authorize() async throws {
        if await requestSpeechPermission() == false {
            throw SpeechToTextError.speechRecognitionPermissionDenied
        }
        
        if await requestMicrophonePermission() == false {
            throw SpeechToTextError.microphonePermissionDenied
        }
    }
    
    
    public func startTranscribe() -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            Task {
                do {
                    guard let recognizer = self.recognizer else {
                        throw SpeechToTextError.invalidRecognizer
                    }
                    
                    let request = SFSpeechAudioBufferRecognitionRequest()
                    request.shouldReportPartialResults = true
                    self.storeRequest(request)
                    
                    let engine = try self.prepareEngine(for: request)
                    self.storeEngine(engine)
                    
                    let speechTask = recognizer.recognitionTask(with: request) { result, error in
                        Task {
                            if let error {
                                continuation.finish(throwing: error)
                                await self.endService()
                                return
                            }
                            guard let result else {
                                continuation.finish(throwing: SpeechToTextError.invalidAudioData)
                                await self.endService()
                                return
                            }
                            self.process(result: result, sink: continuation)
                            
                            if result.isFinal {
                                continuation.finish()
                                await self.endService()
                            }
                        }
                    }
                    
                    self.storeSpeechTask(speechTask)
                    
                    continuation.onTermination = { @Sendable _ in
                        Task { await self.endService() }
                    }
                    
                } catch {
                    continuation.finish(throwing: error)
                    await self.endService()
                }
            }
        }
    }
    
    public func stopTranscribe() {
        audioEngine?.inputNode.removeTap(onBus: 0)
        audioEngine?.stop()
        
        request?.endAudio()
        
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}

// MARK: - Internal
@available(iOS 13.0.0, *)
extension SpeechToTextService {
    
    /// Armazena a requisição de reconhecimento de fala.
    private func storeRequest(_ request: SFSpeechAudioBufferRecognitionRequest) {
        self.request = request
    }
    
    /// Armazena a engine de captura de áudio.
    private func storeEngine(_ engine: AVAudioEngine) {
        self.audioEngine = engine
    }
    
    /// Armazena a referência da task de reconhecimento.
    private func storeSpeechTask(_ task: SFSpeechRecognitionTask) {
        self.task = task
    }
    
    /// Atualiza o `accumulatedText` com o novo resultado e envia para a stream.
    private func process(result: SFSpeechRecognitionResult, sink: AsyncThrowingStream<String, Error>.Continuation) {
           let newText = result.bestTranscription.formattedString
           if newText != self.accumulatedText {
               self.accumulatedText = newText
               sink.yield(newText)
           }
       }
    
    /// Encerra o serviço de reconhecimento.
    /// Cancela a task em andamento e libera `request`, `task` e `audioEngine`.
    private func endService() async {
        task?.cancel()
        task = nil
        request = nil

        if let engine = audioEngine {
            if engine.isRunning {
                engine.stop()
            }
        }
        
        audioEngine = nil
        accumulatedText = ""

        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
    
    // MARK: - Sessão de áudio

    /// Configura a sessão de áudio para gravação e reconhecimento de fala.
    private func activeAudioSession() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.record, mode: .measurement, options: .duckOthers)
        try session.setPreferredSampleRate(16_000)
        try session.setPreferredIOBufferDuration(0.02)
        try session.setActive(true, options: .notifyOthersOnDeactivation)
    }
    
    /// Prepara e inicia o `AVAudioEngine` para enviar áudio ao request.
    private func prepareEngine(for request: SFSpeechAudioBufferRecognitionRequest) throws -> AVAudioEngine {
        try activeAudioSession()
        
        let audioEngine = AVAudioEngine()
        let inputNode = audioEngine.inputNode
        let format = inputNode.outputFormat(forBus: 0)

        inputNode.removeTap(onBus: 0)
        
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
        }
        
        audioEngine.prepare()
        try audioEngine.start()
        
        return audioEngine
    }
    
    // MARK: - Permissões

    /// Solicita permissão de uso do `SFSpeechRecognizer`.
    private func requestSpeechPermission() async -> Bool {
        return await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
    }
    
    /// Solicita permissão para acesso ao microfone.
    private func requestMicrophonePermission() async -> Bool {
        if #available(iOS 17.0, *) {
            await AVAudioApplication.requestRecordPermission()
        } else {
            await withCheckedContinuation { continuation in
                AVAudioSession.sharedInstance().requestRecordPermission { status in
                    continuation.resume(returning: status)
                }
            }
        }
    }
}
