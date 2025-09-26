//
//  SpeechToTextError.swift
//  TestDependence
//
//  Created by Caio Mandarino on 25/09/25.
//

import Foundation

/// Representa os erros que podem ocorrer durante o uso do `SpeechToTextService`.
public enum SpeechToTextError: Error {
    
    /// O usuário não concedeu permissão para acesso ao microfone via `AVAudioSession`.
    case microphonePermissionDenied
    
    /// O usuário não concedeu permissão para o uso do `SFSpeechRecognizer`.
    case speechRecognitionPermissionDenied
    
    /// O `SFSpeechRecognizer` retornou `nil`, normalmente devido a um `Locale` inválido ou não suportado.
    case invalidRecognizer
    
    /// O buffer de áudio recebido está inválido ou não pôde ser processado.
    case invalidAudioData
}

