After three branches there are three drafts, all called `draft`. Somebody has to make one thing of them, or decide to keep all three. That is a step too, and it is called [[Integrate]]. What it makes gets a name of its own, here `best`.

**Try:** Bring three branches together with Last, All, a judge and a merger. Then do the same after rounds. When does Last give you more than one draft?

::figure BringTogether

Two words here are close. **Integrate** is the combinator: bring together everything made under one name, here `draft`. The [[integrator]] is what you put in it to do that.

An integrator is handed the frames, as any component is. It is handed one thing more, the part of the Construct they came from, with branches and rounds kept apart. The box on the right shows it. That lets a judge say "the second writer's drafts got better", where a flat list would only show it some drafts.

slick does two of them itself. **Last** takes the newest. After a Parallel it takes the newest of each branch, because no branch is the last one. **All** takes everything. For anything that needs judgement, you name a component: a judge chooses, a merger writes something new.

So a component doesn't need a special method to be an integrator. Any component will do. It may look at the Construct it is given, or ignore it.

Two results can also contradict each other. An integrator can say so by giving back a different kind of data, a dispute instead of a verdict, and the next step can wait for a verdict. slick has no word of its own for it.

## When one of them is missing

**Try:** Let the second writer fail, and look at what the judge is shown.

The frames alone would show two drafts, and nothing would say that there should have been three. The Construct shows the empty branch, the step that failed, and the reason. A judge can then say "the better of two, and the third never came".

::why apart

That makes a whole piece of work, from a plan to one answer. Somebody else may want to use it.
