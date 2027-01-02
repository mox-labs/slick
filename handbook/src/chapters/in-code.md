slick comes for Rust, Python and TypeScript. There is one kernel, written in Rust, and each language has a thin layer over it, so the three can't disagree about what is due.

To run a flow you need three things: the manifests of the parts, the flow, and a function for each config type. This is a whole program.

::figure HostCode

`drive` is the loop from [the last chapter on coordination](#who-does-what): it asks what is due, calls the functions, and hands back what they return. You can write that loop yourself when you want something it doesn't do, such as a clock.

For flows on a channel there is `Channel` and `drive_channel`, or `driveChannel` in TypeScript. It works until nothing is waiting, or until the number of runs you allowed is used up.

## With agents

An agent is a part like any other: a function that is handed frames and returns frames. Inside, it starts the agent with the config as its instructions and the frames as its reading, and waits for the answer. Python is the nearest way in today if your agents are in Python.

Functions written in different languages can't be in one run yet, since a run lives inside one program. A part can still call a program written in another.

## From the command line

`slick check FLOW --catalog DIR` reads a flow and a folder of manifests, in JSON or YAML, and answers in JSON with the same refusals as in this book. It ends with 0 when the flow passes, 1 when it doesn't, and 2 when it couldn't read something.

`slick --skill` prints how to write a manifest and a flow. It is meant for a model that is about to write one.

*Nothing is released yet.* The code is in `mox-labs/slick` on GitHub, and this page runs a build of it.
