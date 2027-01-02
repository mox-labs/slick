There are few pieces. A [[component]] does work. A [[flow]] says which components to use, and how they go together. The plainest way to hold steps together is to write one after another. For everything else there are three [[combinators|combinator]]: [[Parallel]] and [[Loop]] spread work out, and [[Integrate]] brings the results back together. What a run makes is kept on the [[Construct]].

A component is handed what it needs, does its work, and gives back data. A command does that. So does a model, and so does a person.

**Try:** Go through the six. Let three tests fail, and have the person say no.

::figure Kinds

slick doesn't know these as six kinds. Each has a config, a list of what it needs and a list of what it gives, and that is all slick looks at. So you can start with a person giving the approval, put a [[monitor]] in that place later, and leave the rest of the flow as it is.

In code a component comes from a function. You give that function the config, and you get back the component, which takes frames and returns frames:

```
const query = ({ where }) => (frames) => [rows(where, frames)];
//             the config     what it is handed   what it gives back
```

It doesn't import slick, and it never writes on the Construct. The program that runs the flow calls it and hands slick what came back.

Under a figure that plays a run you can open the flow as slick reads it, a TypeScript program that runs it, and the Construct it leaves.

::why something
