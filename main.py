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
    options = {"format": "bestaudio", "quiet": True}
    try:
        with YoutubeDL(options) as ydl:
            data = ydl.extract_info(url, download=False)
    except Exception as e: 
        print(e)
        return None
    return {"title": data["title"], "duration": data["duration"]}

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
        "current_track": None
    }
    return {
        "code": room_code
    }

@app.get("/rooms/{code}")
def get_room(code: str):
    room_code = code.upper()
    if room_code not in rooms:
        raise HTTPException(status_code=404, detail="Room not found")
    return{
        "room_code": room_code,
        "queue": rooms[room_code]["queue"],
        "anchor_time": rooms[room_code]["anchor_time"],
        "time_elapsed": rooms[room_code]["time_elapsed"],
        "is_playing": rooms[room_code]["is_playing"],
        "current_track": rooms[room_code]["current_track"],
    }

@app.websocket("/ws/{code}")
async def connect(websocket: WebSocket, code:str):
    code = code.upper()
    if code not in rooms : 
        await websocket.close()
        return 
    
    await websocket.accept()
    rooms[code]["connections"].add(websocket)
    try:
        while True:
            data = await websocket.receive_text()
            message = json.loads(data)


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
                pass

            for conn in list(rooms[code]["connections"]):
                await conn.send_text(data)
    except WebSocketDisconnect:
        rooms[code]["connections"].discard(websocket)
        




