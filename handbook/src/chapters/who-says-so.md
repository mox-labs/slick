This is the place where people get caught, so it is worth going slowly.

A step says: when I am done, `tests-pass` holds. The test runs. It finds three failures, writes them in a neat report, and ends. Is it done?

Yes. And `tests-pass` goes on the record.

**Try:** Three tests have failed. In which of the three designs does it ship anyway?

::figure WhoSays

When a step finishes, slick adds the conditions it achieves, whatever the data says. slick doesn't read the report. It can't: to slick the data is a sealed envelope with a type on it.

So somebody has to make a *no* count. There are two good ways.

- **The component fails.** Then the step gives nothing, and whatever waits for it is passed over. This suits a test whose only use is to stop things.
- **The component gives something only when it holds.** The [[monitor]] here always writes what it saw, and writes `TestsPass` only when the rule is met. The next step waits for that. This suits a judgement that somebody will want to read later. Here the flow waits for a [[type]], `TestsPass`, and not for a condition. A condition is added whenever the step finishes. A type is there only if the part gave it, so the part can say no.

Notice who decides in each case. The part that looked at the evidence decides, and the flow only says who must wait for it. An agent that says "done" has finished its step. Whether the work is right is a claim for something else to make: a test, a monitor, another reader.

## Two hands on one name

slick adds the condition, and the component can't. That sounds fussy, and it is what makes the record worth reading. If `approved` is on it, then the step that this flow trusts with approving has ended. Ended, and not agreed: a *no* still has to fail or leave something out. But no other part could have written it there, by mistake or to please you, unless its manifest says it gives `approved`. A manifest shouldn't: what a thing means here is the flow's to say.

::why adds-it
