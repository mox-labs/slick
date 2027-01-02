slick is an alpha, and nothing here is released yet.

| | How it stands |
|---|---|
| Steps in order, Parallel, Loop, Integrate, flows as steps | Work in Rust, Python and TypeScript |
| The check, and the promise of a pass | Work, and the rules are proved about a model of slick |
| Conditions and types, as in this book | Settled |
| Reasons for giving a step up, and telling an integrator what is missing | Work in all three languages |
| Channels, and what belongs together | A first version, in one program. The rules are written down and proved about the model, and are still proposals |
| What a component looks like in each language | Proposed |
| Finding parts by meaning | Not built. Today the search matches words |
| Channels between machines, functions in different languages in one run | Not built |

## Decided against, for now

- Working the order out from the conditions. The written order stays.
- Letting a Loop stop early, or hand a step only the newest. When a round must not lean on an older one, make it a flow.

## Not settled

- Whether approving twice should send twice. For now it does, and the part that sends has to refuse the second.
- How a flow on a channel asks for all the entries of a name.
- Who may put what on a channel.

## How sure is this?

The rules were written down in Lean, a language in which a computer checks every step of a proof. The code is tested against that model on thousands of random flows and channels, and gives the same answers. Such a search is good evidence, and it is not a proof about the code. Nobody outside the project has reviewed either yet.

Most figures here run slick, with stand-ins for the parts. The drawings, the sums and the sorting don't, and neither does the "no" side of [Yes, but to which one?](#which-one), which shows what slick avoids. One flow of real components has gone through this version: recon took a snapshot and answered questions about it, and matrix ran the writing step. The issues were made up, and the model was a stand-in.
