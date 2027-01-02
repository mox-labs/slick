from dataclasses import dataclass
import msgspec
from pydantic import BaseModel, ConfigDict


class ClosedConfig(BaseModel):
    model_config = ConfigDict(frozen=True, extra="forbid")


class InheritsClosedConfig(ClosedConfig):
    model_config = ConfigDict(frozen=True)


class OpenAllowConfig(BaseModel):
    model_config = ConfigDict(extra="allow")


class DefaultConfig(BaseModel):
    x: int = 0


class LegacyOptions(BaseModel):
    class Config:
        extra = "forbid"


@dataclass(frozen=True)
class DataSettings:
    x: int = 0


class StructConfig(msgspec.Struct, forbid_unknown_fields=True):
    x: int = 0


class OpenStructConfig(msgspec.Struct):
    x: int = 0


class PlainConfig:
    pass


class NotAConfigName(BaseModel):
    pass
