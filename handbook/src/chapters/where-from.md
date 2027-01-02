None of this was invented for slick.

It began with gateways, the programs that stand in front of a web service. Each request goes through a row of small plugins. One works out which country it came from, one decides how many requests that country may send. Somebody moves a plugin, and now the country is asked for before anyone has worked it out. Nothing complains until traffic arrives.

**Try:** Move `rate-limit` up. Send a request. Then ask for the check first.

::figure Gateway

If each plugin had said what it needs and what it gives, a program could have read the row and said so at the desk. That is where `requires` and `provides` come from.

The second root is a planner, built to move old systems to new ones. Everything in it was a condition. Some were context: how the world is now. Others were outcomes: how it should be afterwards. Given both, the plan could be worked out. That is why slick says condition, and uses one word for what a step waits for and what it achieves.

Older people had the idea first, more than once:

| Where | What they wrote down |
|---|---|
| Tony Hoare, 1969 | What holds before a piece of program, and what holds after it |
| STRIPS, a robot planner, 1971 | For each action, when it is possible and what it changes |
| Hearsay-II, speech recognition, 1970s | Many experts around one blackboard, each waiting for something it can use |
| Linda, 1985 | Programs that never call each other, and meet in a shared space |
| Bertrand Meyer, 1980s | A contract on every routine, with duties on both sides |

What slick adds is modest. The names are written outside the code, in files that a person and a model can both read. They are checked before anything runs. And the same names then decide, during the run, what may start.
