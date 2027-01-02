A flow on a channel starts when what it needs turns up. So whoever puts that there decides when it starts. A [[monitor]] is a part that watches for something, and says so when it sees it.

**Try:** Send a few fast measurements. Then a slow one.

::figure Watch

Nothing tells `repair` to start. It waits for `TooSlow`, and only the monitor can say that. Put in a stricter rule, or a second monitor for something else, and `repair` stays as it is.

Notice what the monitor does when all is well. It finishes its work, writes down what it saw, and leaves `TooSlow` out. It does have to write something: a step that adds nothing at all counts as failed. `TooSlow` is a type, something the part gives or doesn't give. If it were a condition of the step, slick would add it every time the monitor finished, and `repair` would start every time. It is [the same point as before](#who-says-so), and here it decides whether somebody is woken at night.

A monitor still needs something to look at. Here the measurements come from you. In real use a clock or a service puts them on the channel: "it is nine o'clock" is an entry like any other, and a flow that waits for it runs every morning.

This is how work starts without being asked for. Somebody states a rule once, as the config of a monitor. From then on the rule is looked at every time there is something new to hold it against.

::why itself

All of them count on an answer. Sometimes there is none.
