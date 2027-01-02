Here is a line with a hole in the middle. The first part gives a snapshot of the issues. The last one writes the digest, and needs rows. Four parts could go between them, and inside they have little in common.

**Try:** Guess which ones fit. Then put each one in.

::figure Gap

The query and the index fit. The scraper wants a login nobody has given it, and the chart never gives rows.

You could tell without opening any of them. It was enough to know each part's edge: what it needs and what it gives. So one part can stand in for another when the same things feed it and it gives at least as much.

In the scripts it was different. The code that picked issues knew how the snapshot was stored, and the code that wrote the digest knew how the rows were laid out. Change one and you have to change its neighbour, then the neighbour's neighbour. That is **drag**. Software that is **composable** avoids it: parts touch only at their edges, so one can be changed or swapped without disturbing the rest.

In slick, what a part needs is what it [[requires]], and what it gives is what it [[provides]]. Each name on the two lists stands for one kind of data, and in the figures each kind has a shape. Seeing whether parts fit comes down to comparing names, and a program can do that.

The program needs those lists written down somewhere. And real tools don't arrive with matching edges.

## One edge in the middle

One tool is a command you type. Another is a web API. The next will be something else. The places that want to use them differ too: a script, a chat assistant, a nightly job.

You can join each tool to each place by hand. Or everyone can agree on one kind of edge, and meet there.

**Try:** Add tools and places. Then go down to one of each.

::figure SharedEdge

Joined by hand, a new tool needs a join to every place. Through the shared edge it needs one.

Every join made by hand is also something somebody has to remember. When they leave, the code still works and nobody can say why. That is **opacity**. Software that is **extensible** keeps its edges in plain sight, so that someone who has never read the inside can still add to it.

It helps that a part has two layers. One does the work. The other is how you reach it: a command, a web API, a tool a model can call. The query that picks issues is the same query whichever way the question came in. Joining a tool to the shared edge means mapping one layer to the other, and that is small, regular work, the kind a model finds easy.

In slick the shared edge is a file. Each component has one, and it is called a [[manifest]]. The names in it are there for a program to compare. The description is there for whoever is choosing parts, and that may well be a model. Hence the full name: Semantic LLM-Interpretable Component Kit. The component itself never has to hear of slick. It doesn't import it, and you can still run it on its own.

Adaptable, composable, extensible software: **ACES** for short. It makes a part worth keeping. It doesn't yet get you a digest.
