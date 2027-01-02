from pydantic import BaseModel, ConfigDict


class RuntimeConfig(BaseModel):
    model_config = ConfigDict(extra="forbid")
    model: str
    max_turns: int = 10


class LooseOptions(BaseModel):
    model_config = {"extra": "forbid"}
    name: str


class Message(BaseModel):
    text: str
