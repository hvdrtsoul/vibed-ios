//
//  PlayerViewController.swift
//  Vibed
//
//  Created by Глеб Чубаров on 20.05.2025.
//

import UIKit

protocol PlayerViewControllerDelegate: AnyObject {
    func didUpdateCurrentTrack(to track: Track)
}


class PlayerViewController: UIViewController {
    
    weak var delegate: PlayerViewControllerDelegate?

    
    @IBOutlet weak var nextButton: UIButton!
    @IBOutlet weak var previousButton: UIButton!
    @IBOutlet weak var pauseButton: UIButton!
    @IBOutlet weak var progress: UIProgressView!
    @IBOutlet weak var artistName: UILabel!
    @IBOutlet weak var songName: UILabel!
    @IBOutlet weak var durationTimeLabel: UILabel!
    @IBOutlet weak var coverImage: UIImageView!
    
    @IBOutlet weak var elapsedTimeLabel: UILabel!
    var songNameText: String?
    var artistNameText: String?
    var coverImageURL: String?
    var currentlyPlayingID: Int?
    var tracks: [Track] = []
    var isPlaying: Bool?

    var progressTimer: Timer?
    
    var playerItemObserver: NSKeyValueObservation?


        override func viewDidLoad() {
            super.viewDidLoad()

            songName.text = songNameText
            artistName.text = artistNameText

            if let urlString = coverImageURL, let url = URL(string: urlString) {
                URLSession.shared.dataTask(with: url) { data, _, error in
                    guard let data = data, error == nil else { return }
                    DispatchQueue.main.async {
                        self.coverImage.image = UIImage(data: data)
                    }
                }.resume()
            }

            if let id = currentlyPlayingID, let streamURL = URL(string: "\(Config.baseURL)/api/tracks/\(id)/stream") {
                AudioPlayerManager.shared.playStream(from: streamURL, trackID: id)
                
                if let player = AudioPlayerManager.shared.player, let item = player.currentItem {
                    playerItemObserver = item.observe(\.status, options: [.new, .initial]) { [weak self] item, _ in
                        if item.status == .readyToPlay {
                            DispatchQueue.main.async {
                                self?.startProgressTimer()
                                self?.updateProgress() // сразу установить правильный прогресс
                            }
                        }
                    }
                }

            }

            isPlaying = AudioPlayerManager.shared.isPlaying
            startProgressTimer()
            
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(trackDidFinishPlaying),
                name: .AVPlayerItemDidPlayToEndTime,
                object: nil
            )

        }
    
        deinit {
            NotificationCenter.default.removeObserver(self)
        }

        func startProgressTimer() {
            progressTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
                self.updateProgress()
            }
        }

        func updateProgress() {
            guard let player = AudioPlayerManager.shared.player,
                  let duration = player.currentItem?.duration.seconds,
                  duration > 0 else {
                return
            }

            let currentTime = player.currentTime().seconds
            let progressValue = currentTime / duration
            progress.progress = Float(progressValue)

            elapsedTimeLabel.text = self.formatTime(seconds: currentTime)
            durationTimeLabel.text = self.formatTime(seconds: duration)
        }

        func formatTime(seconds: Double) -> String {
            let intSeconds = Int(seconds)
            let minutes = intSeconds / 60
            let secs = intSeconds % 60
            return String(format: "%d:%02d", minutes, secs)
        }

        @IBAction func closeDownButtonpressed(_ sender: Any) {
            progressTimer?.invalidate()
            self.dismiss(animated: true, completion: nil)
        }
    @IBAction func pauseButtonPressed(_ sender: Any) {
        guard let player = AudioPlayerManager.shared.player else { return }

            if player.timeControlStatus == .playing {
                player.pause()
                isPlaying = false
                pauseButton.setImage(UIImage(systemName: "play.fill"), for: .normal)
            } else {
                player.play()
                isPlaying = true
                pauseButton.setImage(UIImage(systemName: "pause.fill"), for: .normal)
            }
    }
    @IBAction func nextButtonPressed(_ sender: Any) {
        guard let currentID = currentlyPlayingID,
                  let currentIndex = tracks.firstIndex(where: { $0.id == currentID }) else { return }

            let nextIndex = (currentIndex + 1) % tracks.count
            playTrack(at: nextIndex)
        TracksViewController.currentlyPlayingID! += 1
    }
    @IBAction func previousButtonPressed(_ sender: Any) {
        guard let currentID = currentlyPlayingID,
                  let currentIndex = tracks.firstIndex(where: { $0.id == currentID }) else { return }

            let previousIndex = (currentIndex - 1 + tracks.count) % tracks.count
            playTrack(at: previousIndex)
    }
    
    private func playTrack(at index: Int) {
        let track = tracks[index]
            currentlyPlayingID = track.id

            songName.text = track.title
            artistName.text = track.artist

            if let url = URL(string: "\(Config.baseURL)/api/tracks/\(index + 1)/cover") {
                URLSession.shared.dataTask(with: url) { data, _, error in
                    guard let data = data, error == nil else { return }
                    DispatchQueue.main.async {
                        self.coverImage.image = UIImage(data: data)
                    }
                }.resume()
            }

            if let streamURL = URL(string: "\(Config.baseURL)/api/tracks/\(track.id)/stream") {
                AudioPlayerManager.shared.playStream(from: streamURL, trackID: track.id)
            }

            isPlaying = true
            pauseButton.setImage(UIImage(systemName: "pause.fill"), for: .normal)
            updateProgress()

            // 🔁 Сообщаем TracksViewController об обновлении
            delegate?.didUpdateCurrentTrack(to: track)
    }
    
    @objc private func trackDidFinishPlaying(_ notification: Notification) {
        nextTrack()
    }
    
    private func nextTrack() {
        guard let currentIndex = tracks.firstIndex(where: { $0.id == currentlyPlayingID }) else { return }
        let nextIndex = (currentIndex + 1) % tracks.count
        playTrack(at: nextIndex)
    }
}
