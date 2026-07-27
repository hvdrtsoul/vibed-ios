//
//  ViewController.swift
//  Vibed
//
//  Created by Глеб Чубаров on 16.05.2025.
//

import UIKit

struct Track: Codable {
    let id: Int
    let title: String
    let artist: String
}

class TracksViewController: UIViewController, UITableViewDelegate, UITableViewDataSource, PlayerViewControllerDelegate{
    func didUpdateCurrentTrack(to track: Track) {
        DispatchQueue.main.async {
                self.currentlyPlayingName.text = track.title
                self.currentlyPlayingArtist.text = track.artist

                let coverURL = "\(Config.baseURL)/api/tracks/\(track.id)/cover"
                if let url = URL(string: coverURL) {
                    URLSession.shared.dataTask(with: url) { data, _, error in
                        guard let data = data, error == nil else { return }
                        DispatchQueue.main.async {
                            self.currentlyPlayingImage.image = UIImage(data: data)
                        }
                    }.resume()
                }

                self.playButton.setImage(UIImage(systemName: "pause.fill"), for: .normal)
            }
    }
    
    @IBOutlet weak var tableView: UITableView!

    @IBOutlet weak var nextButton: UIButton!
    @IBOutlet weak var playButton: UIButton!
    @IBOutlet weak var currentlyPlayingName: UILabel!
    @IBOutlet weak var currentlyPlayingImage: UIImageView!
    
    @IBOutlet weak var currentlyPlayingArtist: UILabel!
    static var currentlyPlayingID: Int?
    var tracks: [Track] = []
    var isPlaying: Bool?

    override func viewDidLoad() {
        super.viewDidLoad()
        self.tableView.register(UINib(nibName: "TrackCell", bundle: nil), forCellReuseIdentifier: "TrackCell")
        self.tableView.delegate = self
        self.tableView.dataSource = self
        self.tableView.rowHeight = 120
        fetchTracks()
    }

    func fetchTracks() {
        guard let url = URL(string: "\(Config.baseURL)/api/tracks/") else { return }
        URLSession.shared.dataTask(with: url) { data, _, error in
            if let data = data {
                if let decoded = try? JSONDecoder().decode([Track].self, from: data) {
                    DispatchQueue.main.async {
                        self.tracks = decoded
                        self.tableView.reloadData()
                    }
                }
            }
        }.resume()
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return tracks.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let track = tracks[indexPath.row]
        let cell = tableView.dequeueReusableCell(withIdentifier: "TrackCell", for: indexPath) as! TrackCell
        cell.trackName.text = track.title
        cell.trackArtist.text = track.artist
        let coverURL = "\(Config.baseURL)/api/tracks/\(track.id)/cover"
        cell.configureCover(from: coverURL)
        return cell
    }
    
    var selectedIndex: Int?

        func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
            selectedIndex = indexPath.row
            TracksViewController.currentlyPlayingID = indexPath.row + 1
            let coverImageURL = "\(Config.baseURL)/api/tracks/\(indexPath.row + 1)/cover"
            if let url = URL(string: coverImageURL) {
                URLSession.shared.dataTask(with: url) { data, response, error in
                    guard let data = data, error == nil else { return }
                    DispatchQueue.main.async {
                        self.currentlyPlayingImage.image = UIImage(data: data)
                    }
                }.resume()
            }
            if let index = selectedIndex {
                currentlyPlayingName.text = tracks[index].title
                currentlyPlayingArtist.text = tracks[index].artist
            }
            playButton.setImage(UIImage.init(systemName: "pause.fill"), for: .normal)
            performSegue(withIdentifier: "openPlayer", sender: nil)
            isPlaying = true
        }

    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
            if segue.identifier == "openPlayer" {
                
                if let playerVC = segue.destination as? PlayerViewController,
                   let index = selectedIndex {
                    playerVC.tracks = self.tracks
                    playerVC.currentlyPlayingID = index+1
                    playerVC.songNameText = tracks[index].title
                    playerVC.artistNameText = tracks[index].artist
                    playerVC.coverImageURL = "\(Config.baseURL)/api/tracks/\(index+1)/cover"
                    playerVC.delegate = self
                    playerVC.isPlaying = self.isPlaying
                }
            }
        }
    
    @IBAction func currentlyPlayedPressed(_ sender: Any) {
        if let currentID = AudioPlayerManager.shared.currentTrackID,
           let index = tracks.firstIndex(where: { $0.id == currentID }) {
            selectedIndex = index
            performSegue(withIdentifier: "openPlayer", sender: nil)
        }

    }
    @IBAction func pausePressed(_ sender: Any) {
        guard let player = AudioPlayerManager.shared.player else { return }

            if player.timeControlStatus == .playing {
                player.pause()
                isPlaying = false
                playButton.setImage(UIImage(systemName: "play.fill"), for: .normal)
            } else {
                player.play()
                isPlaying = true
                playButton.setImage(UIImage(systemName: "pause.fill"), for: .normal)
            }
    }
    @IBAction func nextPressed(_ sender: Any) {
        guard let currentID = TracksViewController.currentlyPlayingID,
                  let currentIndex = tracks.firstIndex(where: { $0.id == currentID }) else { return }

            let nextIndex = (currentIndex + 1) % tracks.count
            playTrack(at: nextIndex)
        selectedIndex = AudioPlayerManager.shared.currentTrackID
    }
    
    private func playTrack(at index: Int) {
        let track = tracks[index]
        TracksViewController.currentlyPlayingID = track.id

        currentlyPlayingName.text = track.title
        currentlyPlayingArtist.text = track.artist

            if let url = URL(string: "\(Config.baseURL)/api/tracks/\(index + 1)/cover") {
                URLSession.shared.dataTask(with: url) { data, _, error in
                    guard let data = data, error == nil else { return }
                    DispatchQueue.main.async {
                        self.currentlyPlayingImage.image = UIImage(data: data)
                    }
                }.resume()
            }

            if let streamURL = URL(string: "\(Config.baseURL)/api/tracks/\(track.id)/stream") {
                AudioPlayerManager.shared.playStream(from: streamURL, trackID: track.id)
            }

            isPlaying = true
        playButton.setImage(UIImage(systemName: "pause.fill"), for: .normal)
        
    }
}
