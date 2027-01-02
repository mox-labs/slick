from pydantic import BaseModel


class RuntimeConfig(BaseModel):
    model: str
    max_turns: int = 10
