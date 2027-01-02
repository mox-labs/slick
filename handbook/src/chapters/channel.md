Inside a run, steps meet on the Construct. Flows need a place to meet too. That place is the [[channel]], a shared list. Everyone can add to it, and nobody can change or remove what is there.

A flow is opened on a channel under a name, and then it stays and waits. Each time everything it requires is there, and belongs together, it makes one run. What it provides goes back on the channel, where the next flow finds it. A flow kept open like this is called a [[circuit]].

**Try:** Ask for a second digest before doing anything. Then press "Do the next run" until nothing waits. Does each review go to the right draft?

::figure MeetOnChannel

None of the three flows knows the others. You could take `review` out and put a person in its place, and the other two wouldn't notice.

Every run is an ordinary run. It has its own Construct, starts with the entries it was given and nothing else, and makes the same promise as before: the result, or a step that accounts for its absence. What is settled when a run starts stays settled. Whatever arrives later is for another run.

Each set of entries is worked on once. Ten requests are ten pieces of work that don't wait for each other, and how many go at the same time is up to the program that runs them.

A flow is never started by an entry of its own. Somebody else has to add something first. Otherwise a writer that waits for drafts, and writes drafts, would keep itself busy for ever.

::why each-set no-erase

One thing was easy here. There was only one request, so there was no doubt what an approval was for.
