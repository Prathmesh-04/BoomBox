# BoomBox

**Listen together, in sync.** BoomBox is an iOS app where people join a room, paste YouTube links into a shared queue, and hear the same song at the same moment.

A SwiftUI client talks to a FastAPI server over WebSockets. The server owns the room state, and every phone follows it.

<p align="center">
  <img src="docs/screenshots/lobby.png" width="260" alt="Lobby screen with a name field, a Start a room card and a room code field">
  &nbsp;&nbsp;
  <img src="docs/screenshots/room.png" width="260" alt="Room screen with the current track, the queue and a field for adding links">
  &nbsp;&nbsp;
  <img src="docs/screenshots/player.png" width="260" alt="Full-screen player with artwork, progress bar, pause and skip">
</p>
<p align="center"><em>Lobby · Room and queue · Player</em></p>

## Features

- **Rooms:** create one with a tap, or join with a five-letter code.
- **Shared queue:** anyone can add, remove or skip tracks.
- **Synchronised playback:** play and pause apply to everyone, and late joiners start at the current position.
- **Automatic advance:** the server moves to the next track when one ends.
- **Audio only:** no video player; audio is streamed with `AVPlayer`.
- **Adaptive artwork:** the player background takes its colour from the cover art.
- **Error handling:** rejected links are reported in the app, and a failed audio load is retried once.

## How it works

```
 iPhone A ──┐                          ┌── yt-dlp ── YouTube
            ├── WebSocket ── FastAPI ──┤   (title, duration, audio URL)
 iPhone B ──┘   (actions ▲ / state ▼)  └── in-memory rooms

 Each iPhone streams the audio directly from the URL the server returns.
```

1. A client sends an action, such as `add` or `pause`.
2. The server updates the room and broadcasts the full room state to everyone in it.
3. Each client renders that state and adjusts its own player.

### Playback sync

The server does not stream a clock. It stores an **anchor**: the position (`time_elapsed`) at a given server time (`anchor_time`), and whether the room is playing. Every state message also carries `server_time`, so a client can work out the live position:

```
position = time_elapsed + (server_time - anchor_time) + time since the message arrived
```

The first two times come from the server's clock and the last is measured on the phone, so the device clocks never need to agree. While paused, the position is simply `time_elapsed`. A client seeks only when it drifts by more than one second. Network delay is not compensated.

## Tech stack

| Layer | Technology |
|---|---|
| iOS app | Swift, SwiftUI, Observation, AVFoundation, `URLSessionWebSocketTask` |
| Server | Python, FastAPI, Uvicorn, WebSockets |
| Audio extraction | yt-dlp |
| Storage | In memory (no database) |

## Getting started

### Requirements

- macOS with Xcode 27 and an iOS 27 simulator
- Python 3 (developed on 3.14)
- Recommended: [Deno](https://deno.com), which yt-dlp uses to read YouTube reliably

### 1. Clone

```bash
git clone https://github.com/Prathmesh-04/BoomBox.git
cd BoomBox
```

### 2. Run the server

```bash
python3 -m venv .venv
source .venv/bin/activate
pip install fastapi "uvicorn[standard]" yt-dlp
uvicorn main:app --reload
```

The server listens on `http://127.0.0.1:8000`. Check it with `curl http://127.0.0.1:8000/ping`.

### 3. Run the app

Open `BoomBoxApp/BoomBoxApp.xcodeproj`, choose an iPhone simulator and press **Cmd+R**. To try syncing, run a second simulator and join the same room code.

> The app currently connects to `127.0.0.1`, so it works in the simulator only. See [Known limitations](#known-limitations).

## API

### HTTP

| Method | Path | Description |
|---|---|---|
| `GET` | `/ping` | Health check |
| `POST` | `/rooms` | Create a room and return its code |
| `GET` | `/rooms/{code}` | Current room state |
| `GET` | `/rooms/{code}/audio` | Audio URL for the current track |

Room codes are case-insensitive.

### WebSocket: `/ws/{code}`

Messages from the client:

```json
{ "action": "add", "url": "https://youtu.be/VIDEO_ID" }
{ "action": "remove", "track_id": "ABC" }
{ "action": "play" }
{ "action": "pause" }
{ "action": "skip" }
```

After each action the server broadcasts the room state:

```json
{
  "room_code": "ABCDE",
  "queue": [],
  "current_track": {
    "unique_id": "XYZ",
    "source": "youtube",
    "source_id": "VIDEO_ID",
    "title": "Track title",
    "duration": 596
  },
  "is_playing": true,
  "time_elapsed": 0,
  "anchor_time": 1700000000.0,
  "server_time": 1700000012.5,
  "listener_count": 2
}
```

If a request fails, only the sender receives `{ "error": "..." }`.

## Project structure

```
BoomBox/
├── main.py                  # FastAPI server: rooms, queue, playback state
├── docs/screenshots/
└── BoomBoxApp/BoomBoxApp/
    ├── MyApp.swift          # App entry point
    ├── ContentView.swift    # Models, HTTP requests, screen switching
    ├── RoomConnection.swift # WebSocket connection and actions
    ├── RoomPlayer.swift     # Audio playback and sync
    ├── LobbyView.swift      # Create or join a room
    ├── RoomView.swift       # Now playing and queue
    ├── PlayerView.swift     # Full-screen player
    ├── QueueView.swift      # Queue list
    ├── AddLinkBar.swift     # Link input
    ├── Artwork.swift        # Cover art and background colour
    ├── Components.swift     # Shared buttons and thumbnails
    └── Theme.swift          # Colours
```

## Known limitations

- The server address is hard-coded, so physical iPhones cannot connect yet.
- Background playback is not configured.
- A dropped connection has to be rejoined manually.
- Rooms live in memory and are lost when the server restarts.
- YouTube Shorts links are not recognised, and live streams are not supported.
- A badly formed WebSocket message closes that client's connection.
- YouTube sometimes refuses an audio URL (HTTP 403), and extraction can break when YouTube changes. Updating yt-dlp usually fixes the latter.
- There is no authentication: anyone with a room code can join.

## Roadmap

- [ ] Configurable server address for real devices
- [ ] Background audio and lock-screen controls
- [ ] Automatic reconnection
- [ ] Shorts support and message validation
- [ ] Persistent storage and room cleanup

## Disclaimer

BoomBox is a personal learning project. Extracting audio from YouTube may be against YouTube's Terms of Service; use it only with content you have the right to play.