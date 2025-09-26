//
//  SpeechToTextProtocol.swift
//  SpeechToText
//
//  Created by Caio Mandarino on 26/09/25.
//


/// Protocolo que define a interface para serviços de conversão de fala em texto.
///
/// Esse protocolo abstrai a implementação de reconhecimento de voz usando APIs como
/// `SFSpeechRecognizer` e `AVAudioEngine`, permitindo alternar a implementação
/// (ex.: mock em testes ou outro motor de reconhecimento).
@available(iOS 13.0, *)
public protocol SpeechToTextProtocol {
    
    /// Solicita permissões necessárias para utilizar o serviço de transcrição:
    /// - Permissão de microfone (`AVAudioSession`)
    /// - Permissão de reconhecimento de fala (`SFSpeechRecognizer`)
    ///
    /// - Throws:
    ///   - `SpeechToTextError.microphonePermissionDenied` se o usuário negar acesso ao microfone.
    ///   - `SpeechToTextError.speechRecognitionPermissionDenied` se o usuário negar acesso ao reconhecimento de fala.
    func authorize() async throws
    
    /// Inicia o processo de transcrição de áudio em tempo real.
    ///
    /// - Returns: Um `AsyncThrowingStream<String, Error>` que emite resultados parciais ou finais da transcrição.
    /// - Throws (no fluxo):
    ///   - `SpeechToTextError.invalidRecognizer` se não for possível inicializar o reconhecedor.
    ///   - `SpeechToTextError.invalidAudioData` se os buffers de áudio não puderem ser processados.
    ///
    /// - Note: A stream deve ser consumida com `for try await` para receber os resultados contínuos.
    func startTranscribe() async -> AsyncThrowingStream<String, Error>
    
    /// Interrompe a captura de áudio e finaliza a transcrição atual.
    ///
    /// - Note: Esse método deve liberar recursos como `AVAudioEngine` e cancelar o `SFSpeechRecognitionTask`.
    func stopTranscribe() async
}
