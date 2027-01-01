from fastapi import FastAPI, HTTPException, WebSocket, WebSocketDisconnect
from yt_dlp import YoutubeDL
import random, time, json, string, re, asyncio

app = FastAPI()
rooms = {}

def new_room_code():
    room_code = "".join(random.choices(string.ascii_uppercase, k=5))
    if room_code in rooms : 
        room_code = new_room_code()
    return room_code

def song_id(room_code):
    song_code = "".join(random.choices(string.ascii_uppercase, k=3))
    used_ids = [track["unique_id"] for track in rooms[room_code]["queue"]]
    if rooms[room_code]["current_track"] is not None:
        used_ids.append(rooms[room_code]["current_track"]["unique_id"])
    if song_code in used_ids:
        song_code = song_id(room_code)
    return song_code

def parse_video_id(url):
    video_id = re.search(r"v=([A-Za-z0-9_-]{11})",url) or re.search(r"youtu\.be/([A-Za-z0-9_-]{11})",url)

    if video_id is None : return None

    return video_id.group(1)

def fetch_track_info(video_id):
    url = "https://www.youtube.com/watch?v="+video_id
    options = {"format": "bestaudio[ext=m4a]", "quiet": True}
    try:
        with YoutubeDL(options) as ydl:
            data = ydl.extract_info(url, download=False)
    except Exception as e:
        print(e)
        return None
    return {"title": data["title"], "duration": data["duration"], "url": data.get("url")}

def load_next_track(room_code):
    room = rooms[room_code]
    room["time_elapsed"] = 0
    room["anchor_time"] = time.time()
    if room["queue"]:
        room["current_track"] = room["queue"].pop(0)
        room["is_playing"] = True
    else:
        room["current_track"] = None
        room["is_playing"] = False

async def broadcast(room_code):
    room_info = json.dumps(room_state(room_code))
    for conn in list(rooms[room_code]["connections"]):
        try:
            await conn.send_text(room_info)
        except Exception:
            rooms[room_code]["connections"].discard(conn)
            
def room_state(room_code):
    return {
        "room_code": room_code,
        "queue": rooms[room_code]["queue"],
        "server_time": time.time(),
        "anchor_time": rooms[room_code]["anchor_time"],
        "time_elapsed": rooms[room_code]["time_elapsed"],
        "is_playing": rooms[room_code]["is_playing"],
        "current_track": rooms[room_code]["current_track"],
        "listener_count": len(rooms[room_code]["connections"])
    }

def cancel_timer(room_code):
    if rooms[room_code]["end_task"] is None: 
        return
    else: 
        rooms[room_code]["end_task"].cancel()
        rooms[room_code]["end_task"] = None


async def schedule_track_end(room_code):
    cancel_timer(room_code)
    room = rooms[room_code]
    if room["is_playing"] == False or room["current_track"] is None:
        return
    now = time.time()
    position = room["time_elapsed"] + (now - room["anchor_time"])
    seconds_left = room["current_track"]["duration"] - position
    room["end_task"] = asyncio.create_task(track_ended(room_code, seconds_left))

async def track_ended(room_code, seconds_left):
    await asyncio.sleep(seconds_left)
    rooms[room_code]["end_task"] = None
    load_next_track(room_code)
    await broadcast(room_code)
    await schedule_track_end(room_code)


@app.get("/")
def home():
    return {"message": "BoomBox is alive"}

@app.get("/ping")
def reply():
    return {"message": "pong"}

@app.post("/rooms")
def new_room():
    room_code = new_room_code()
    rooms[room_code] = {
        "connections": set(),
        "queue": [],
        "anchor_time": time.time(),
        "time_elapsed": 0,
        "is_playing": False,
        "current_track": None,
        "end_task": None
    }
    return {
        "code": room_code
    }

@app.get("/rooms/{code}")
def get_room(code: str):
    room_code = code.upper()
    if room_code not in rooms:
        raise HTTPException(status_code=404, detail="Room not found")

    data = room_state(room_code)
    return data

@app.get("/rooms/{code}/audio")
async def get_audio(code: str):
    room_code = code.upper()
    if room_code not in rooms:
        raise HTTPException(status_code=404, detail="Room not found")

    track = rooms[room_code]["current_track"]
    if track is None:
        raise HTTPException(status_code=404, detail="Nothing is playing")

    info = await asyncio.to_thread(fetch_track_info, track["source_id"])
    if info is None or info["url"] is None:
        raise HTTPException(status_code=404, detail="Audio not available")

    return {"url": info["url"]}

@app.websocket("/ws/{code}")
async def connect(websocket: WebSocket, code:str):
    code = code.upper()
    if code not in rooms : 
        await websocket.close()
        return
    
    await websocket.accept()
    rooms[code]["connections"].add(websocket)
    try:
        await broadcast(code)
        while True:
            data = await websocket.receive_text()
            try:
                message = json.loads(data)
            except (json.JSONDecodeError, TypeError):
                await websocket.send_text(json.dumps({
                    "error": "Invalid message"
                }))
                continue

            if message["action"] == "add":
                video_id = parse_video_id(message["url"])
                if video_id is None:
                    await websocket.send_text(json.dumps({
                        "error": "Invalid Link"
                    }))
                    continue
                info = await asyncio.to_thread(fetch_track_info, video_id)
                if info is None:  
                    await websocket.send_text(json.dumps({
                        "error": "Fetching from url failed"
                    }))
                    continue
                track = {
                    "unique_id": song_id(code),
                    "source": "youtube",
                    "source_id": video_id,
                    "title": info["title"],
                    "duration": info["duration"]
                }

                rooms[code]["queue"].append(track)
            elif message["action"] == "remove":
                track_id = message["track_id"]

                new_list = []
                for track in rooms[code]["queue"]:
                    if track["unique_id"] != track_id:
                        new_list.append(track)
                rooms[code]["queue"] = new_list

            elif message["action"] == "skip":
                load_next_track(code)
                await schedule_track_end(code)
            elif message["action"] == "pause":
                time_elapsed = rooms[code]["time_elapsed"]
                anchor_time = rooms[code]["anchor_time"]
                now = time.time()
                if rooms[code]["is_playing"]:
                    rooms[code]["time_elapsed"] = time_elapsed + (now-anchor_time)
                    rooms[code]["is_playing"] = False
                    cancel_timer(code)
                    rooms[code]["anchor_time"] = now

            elif message["action"] == "play":
                now = time.time()
                if rooms[code]["current_track"] is None:
                    load_next_track(code)
                    await schedule_track_end(code)
                elif rooms[code]["is_playing"] is False:
                    rooms[code]["is_playing"] = True
                    rooms[code]["anchor_time"] = now
                    await schedule_track_end(code)

            await broadcast(code)
    except WebSocketDisconnect:
        rooms[code]["connections"].discard(websocket)
        await broadcast(code)
        




