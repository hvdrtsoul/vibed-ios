import AVFoundation

class AudioPlayerManager {
    static let shared = AudioPlayerManager()
    private(set) var player: AVPlayer?
    private(set) var currentTrackID: Int?
    private var currentSessionID: Int?

    private init() {}

    func playStream(from url: URL, trackID: Int) {
        if currentTrackID == trackID, isPlaying {
            return
        }
        
        if let previousTrackID = currentTrackID, previousTrackID != trackID {
            closeSession(for: previousTrackID)
        }

        let playerItem = AVPlayerItem(url: url)

        if let oldItem = player?.currentItem {
            NotificationCenter.default.removeObserver(self, name: .AVPlayerItemDidPlayToEndTime, object: oldItem)
        }

        player = AVPlayer(playerItem: playerItem)
        player?.play()
        currentTrackID = trackID

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(trackDidFinish),
            name: .AVPlayerItemDidPlayToEndTime,
            object: playerItem
        )

        openSession(for: trackID)
    }

    @objc private func trackDidFinish(notification: Notification) {
        guard let trackID = currentTrackID else { return }

        closeSession(for: trackID)


        currentTrackID = nil
        currentSessionID = nil
        player = nil
    }

    private func openSession(for trackID: Int) {
        let publicKey = UserDefaults.standard.string(forKey: "publicKey")

        guard let url = URL(string: "\(Config.baseURL)/api/track/\(trackID)/start/") else { return }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body = ["public_key": publicKey]
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)

        let task = URLSession.shared.dataTask(with: request) { [weak self] data, _, error in
            if let error = error {
                print("Open session request failed:", error)
                return
            }

            guard
                let data = data,
                let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                let sessionID = json["session_id"] as? Int
            else {
                print("Failed to parse session ID")
                return
            }

            print("Session opened with ID:", sessionID)
            self?.currentSessionID = sessionID
        }
        task.resume()
    }

    private func closeSession(for trackID: Int) {
        guard
            let sessionID = currentSessionID,
            let url = URL(string: "\(Config.baseURL)/api/track/\(trackID)/end/")
        else {
            print("No session or invalid URL for closing session")
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let publicKey = UserDefaults.standard.string(forKey: "publicKey")
        let body: [String: Any] = [
            "public_key": publicKey!,
            "session_id": sessionID
        ]

        request.httpBody = try? JSONSerialization.data(withJSONObject: body)

        let task = URLSession.shared.dataTask(with: request) { data, response, error in
            if let error = error {
                print("Close session request failed:", error)
                return
            }

            if let httpResponse = response as? HTTPURLResponse {
                print("Close session response status:", httpResponse.statusCode)
            }
        }
        task.resume()
    }

    private func rewardUser(for trackID: Int) {
        let publicKey = UserDefaults.standard.string(forKey: "publicKey")

        guard let url = URL(string: "\(Config.baseURL)/api/get-reward/") else { return }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body = ["public_key": publicKey]
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)

        let task = URLSession.shared.dataTask(with: request) { data, response, error in
            if let error = error {
                print("Reward request failed:", error)
                return
            }

            if let response = response as? HTTPURLResponse {
                print("Reward response status:", response.statusCode)
            }
        }

        task.resume()
    }

    func pause() {
        player?.pause()
    }

    func resume() {
        player?.play()
    }

    func stop() {
        player?.pause()
        player = nil
        currentTrackID = nil
        currentSessionID = nil
    }

    var isPlaying: Bool {
        return player?.timeControlStatus == .playing
    }
}
