import asyncio
from pathlib import Path

from slickit import Catalog, Frame, TypedExtensionRegistry, check, config_of, drive, flat, typed_struct

TEXT = "mock.v1.Text"

def text(says):
    return Frame(name=TEXT, value=typed_struct(TEXT, {"says": says}))

def says(frame):
    return config_of(frame.value)[1]["says"]

# One function for each config type. It takes the config and gives back the component.
def writer(config):
    async def write(frames, construct):
        return [text(f"Tea, described {config['style']}.")]
    return write

def shortest(config):
    return lambda drafts, construct: [text(min(map(says, drafts), key=len))]

typed = TypedExtensionRegistry()
typed.register("mock.v1.WriterConfig", writer)
typed.register("mock.v1.ShortestConfig", shortest)

read = lambda file: Path(file).read_text()
flow = check(Catalog(read("writer.json"), read("judge.json")), read("flow.json"))
result = asyncio.run(drive(flow, typed))

for frame in flat(result.construct):
    if "." not in frame.name:
        print(frame.name, frame.author, says(frame))
print("achieved", ",".join(result.established))
