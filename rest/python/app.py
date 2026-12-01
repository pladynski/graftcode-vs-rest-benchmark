# FastAPI + uvicorn: POST /add {"a":1,"b":2} -> {"result":3}
from fastapi import FastAPI
from pydantic import BaseModel

app = FastAPI()

class AddIn(BaseModel):
    a: int
    b: int

@app.post("/add")
def add(req: AddIn):
    return {"result": req.a + req.b}
