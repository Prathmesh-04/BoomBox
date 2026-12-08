from fastapi import FastAPI, HTTPException, WebSocket
import random, time
import string
import re 

app = FastAPI()
rooms = {}

def new_room_code():
    room_code = "".join(random.choices(string.ascii_uppercase, k=5))
    if room_code in rooms : 
        room_code = new_room_code()
    return room_code

def parse_video_id(url):
    video_id = re.search(r"v=([A-Za-z0-9_-]{11})",url) or re.search(r"youtu\.be/([A-Za-z0-9_-]{11})",url)

    if video_id is None : return None

    return video_id.group(1)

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




