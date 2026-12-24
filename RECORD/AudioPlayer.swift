//
//  AudioPlayer.swift
//  RECORD
//
//  Created by Amir Rashidov on 05.07.2026.
//

import Foundation
import AVFoundation
import Combine

// The app's one audio player. RootView creates it and every screen shares it,
// so two previews can never play over each other.
// ObservableObject = it can broadcast changes to any view watching it.
@MainActor
class AudioPlayer: ObservableObject {
    // The actual iOS audio player (Apple's AVFoundation).
    private var player: AVPlayer?
    // keeps the "played to end" so we can remove it later.
    private var endObserver: NSObjectProtocol?
    // @Published = "when this changes, tell every view watching."
    @Published var currentlyPlayingURL: String?
    
    // Claiming the audio session silences whatever else is playing (Spotify,
    // Apple Music, a podcast). So claim it only when a preview actually starts,
    // never at launch, and hand it back in stop() so their music can resume.
    private func claimAudioSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback)
            try session.setActive(true)
        } catch {
            AppLog.quiet("audio session start", error)
        }
    }

    private func releaseAudioSession() {
        do {
            try AVAudioSession.sharedInstance()
                .setActive(false, options: .notifyOthersOnDeactivation)
        } catch {
            AppLog.quiet("audio session release", error)
        }
    }

    // Tap a song's play button → this runs.
    func toggle(urlString: String?) {
        guard let urlString, let url = URL(string: urlString) else { return }

        // Tapped the one already playing? → stop it.
        if currentlyPlayingURL == urlString {
            stop()
            return
        }

        // Otherwise: stop whatever was playing, start this one.
        // (teardown, not stop: switching previews keeps the audio session, so
        // the person's own music doesn't blip back in between.)
        teardown()
        claimAudioSession()
        player = AVPlayer(url: url)
        // when the preview reaches its end, reset the button
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: player?.currentItem,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.stop() }
        }
        
        player?.play()
        currentlyPlayingURL = urlString
    }

    /// Stops playback and gives the audio back to other apps.
    /// Safe to call when nothing is playing.
    func stop() {
        guard player != nil else { return }
        teardown()
        releaseAudioSession()
    }

    private func teardown() {
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
            self.endObserver = nil
        }
        player?.pause()
        player = nil
        currentlyPlayingURL = nil
    }
}
