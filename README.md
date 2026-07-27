# Vibed

Vibed is an iOS music streaming application built on Web3 principles. It integrates with the Solana blockchain via Phantom Wallet for decentralized authentication and implements a Listen-to-Earn model where users earn tokens by listening to music.

## Features

- **Web3 Authentication** -- Login using a Phantom Wallet (Solana). No passwords or email required. Authentication is handled via end-to-end encrypted deeplink communication using Curve25519 key exchange and TweetNacl.

- **Music Streaming** -- Browse a list of available tracks, stream them directly within the app, and control playback with play, pause, skip, and previous track controls.

- **Listen-to-Earn** -- Each listening session is tracked on the backend. Users can earn token rewards based on their listening activity.

- **User Profile** -- View your connected wallet address and current token balance.

## Architecture

The app follows a standard UIKit + Storyboard architecture with the following structure:

```
Vibed/
  AppDelegate.swift          -- App entry point, AVAudioSession setup, URL handling
  SceneDelegate.swift        -- Scene lifecycle, root view controller routing
  ViewControllers/
    LoginViewController.swift   -- Phantom wallet authentication flow
    TracksViewController.swift  -- Track list and mini-player controls
    PlayerViewController.swift  -- Full-screen player with progress and controls
    UserViewController.swift    -- Wallet info and token balance display
  Utils/
    AudioPlayerManager.swift    -- AVPlayer wrapper with session tracking
    PhantomAuthManager.swift    -- Phantom wallet deeplink authentication
    KeychainHelper.swift        -- Keychain wrapper for secure key storage
    Base58.swift                -- Base58 encoding/decoding utilities
  Storyboards/
    Main.storyboard             -- Main app interface
    Base.lproj/Login.storyboard -- Login screen
    Components/
      TrackCell.swift           -- Custom table view cell for tracks
      TrackCell.xib             -- XIB for track cell layout
```

## How It Works

### Authentication Flow

1. The app generates a Curve25519 key pair (persisted in the Keychain).
2. On login, it opens a Phantom Wallet deeplink with the dapp encryption public key.
3. Phantom encrypts the user's session data using NaCl box and returns it via deeplink callback.
4. The app decrypts the response, extracts the user's Solana public key, and sends it to the backend.
5. The backend issues a message to sign. The app asks Phantom to sign it.
6. The signature is verified by the backend, which returns a JWT access token.
7. On success, the app transitions to the main interface.

### Music Playback

- Tracks are fetched from the backend API.
- Streaming is handled via `AVPlayer` with a stream URL from the API.
- A listening session is opened when playback starts and closed when the track ends or changes.
- The backend records listening sessions and can distribute token rewards.

## Requirements

- iOS 15.0+
- Xcode 14+
- Phantom Wallet app installed on the device or simulator

## Dependencies

- `TweetNacl` -- NaCl box implementation for decryption of Phantom callback data
- `CryptoKit` -- Curve25519 key agreement for secure deeplink communication

## Setup

1. Clone the repository.
2. Open `Vibed.xcodeproj` in Xcode.
3. Install Swift Package Manager dependencies (TweetNacl).
4. Build and run on a device or simulator with Phantom Wallet installed.

## API Endpoints

The app communicates with a backend API:

| Endpoint | Method | Purpose |
|---|---|---|
| `/auth/init-connect/` | POST | Initialize wallet connection |
| `/auth/verify-signature/` | POST | Verify signed message, receive JWT |
| `/auth/balance/` | POST | Fetch token balance |
| `/api/tracks/` | GET | List available tracks |
| `/api/tracks/{id}/stream` | GET | Stream audio for a track |
| `/api/tracks/{id}/cover` | GET | Track cover image |
| `/api/track/{id}/start/` | POST | Open a listening session |
| `/api/track/{id}/end/` | POST | Close a listening session |
| `/api/get-reward/` | POST | Claim token reward |

## Software Registration

Vibed is registered in the Russian Register of Programs for Electronic Computers and Databases of the Federal Service for Intellectual Property (Rospatent).

- **Certificate:** RU2025667706
- **Registration date:** July 9, 2025
- [Registration details](https://searchplatform.rospatent.gov.ru/doc-tims/RU2025667706%D0%9F%D1%80%D0%AD%D0%92%D0%9C_20250709)
