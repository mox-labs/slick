//! Flows live on a channel (RFC-0004, proposed).
//!
//! A channel keeps every entry put on it, in one order, with who put it there and which earlier
//! entries it is about. A flow opened on it works once on each set of entries that belongs
//! together, and what it provides goes on the channel, about the entries its run was given. As with
//! a run, slick runs nothing: the host starts the work that is waiting, is handed the steps of its
//! run, and answers.
//!
//! The rules are those of the Lean model (`formal/Coordination`), and `tests/channel.rs` compares the two.

use std::collections::{BTreeSet, HashMap};

use crate::check::Checked;
use crate::model::{bare, ending::How, Any, Due, Ending, Entry, Frame, Problem, Refusal, SemanticExtensionConfig, Work};
use crate::run::Run;

struct Live {
    name: String,
    flow: Checked,
}

impl Live {
    fn requires(&self) -> &[String] {
        &self.flow.flow().requires
    }
    fn provides(&self) -> &[String] {
        &self.flow.flow().provides
    }
    fn feeds(&self, other: &Live) -> bool {
        self.provides().iter().any(|n| other.requires().contains(n))
    }
}

/// The run for one piece of work, and how much of it has gone on the channel.
struct Pass {
    run: Run,
    sent: usize,
    endings: usize,
}

/// A channel with flows live on it.
pub struct Channel {
    flows: Vec<Live>,
    entries: Vec<Entry>,
    endings: Vec<Ending>,
    waiting: Vec<Work>,
    /// Every piece of work that was started. Its run is let go of when it is over: the entries and the
    /// endings have what it made.
    passes: HashMap<(String, Vec<u64>), Option<Pass>>,
}

impl Channel {
    /// Opens flows on a new channel, each under the name it has here. Refused with `duplicate-name`,
    /// `requires-nothing` or `requires-twice`.
    pub fn open(flows: Vec<(String, Checked)>) -> Result<Channel, Vec<Problem>> {
        let (mut problems, mut names) = (Vec::new(), BTreeSet::new());
        for (name, flow) in &flows {
            if !names.insert(name) {
                problems.push(of_flow("duplicate-name", name, vec![]));
            }
            let (requires, mut seen) = (&flow.flow().requires, BTreeSet::new());
            if requires.is_empty() {
                problems.push(of_flow("requires-nothing", name, vec![]));
            }
            let twice: Vec<String> = requires.iter().filter(|r| !seen.insert(*r)).cloned().collect();
            if !twice.is_empty() {
                problems.push(of_flow("requires-twice", name, twice));
            }
        }
        if !problems.is_empty() {
            return Err(problems);
        }
        let flows = flows.into_iter().map(|(name, flow)| Live { name, flow }).collect();
        Ok(Channel { flows, entries: Vec::new(), endings: Vec::new(), waiting: Vec::new(), passes: HashMap::new() })
    }

    /// The flows that feed each other in a circle, and those that get something from them. With none, the channel
    /// goes quiet unless somebody posts or a step is tried again. With some, the host or a person may
    /// have to stop it.
    pub fn circular(&self) -> Vec<&str> {
        let mut left: Vec<&Live> = self.flows.iter().collect();
        while let Some(i) = left.iter().position(|f| !left.iter().any(|o| o.name != f.name && o.feeds(f))) {
            left.remove(i);
        }
        left.iter().map(|f| f.name.as_str()).collect()
    }

    /// Hints, with the code `order`: a flow requires a name before another that it comes from, going by
    /// what the flows make. It cannot see what people post.
    pub fn hints(&self) -> Vec<Problem> {
        let mut out = Vec::new();
        for f in &self.flows {
            for (i, r) in f.requires().iter().enumerate() {
                let late: Vec<String> = f.requires()[i + 1..].iter().filter(|s| self.leads(s, r) && !self.leads(r, s)).cloned().collect();
                if !late.is_empty() {
                    out.push(of_flow("order", &f.name, late));
                }
            }
        }
        out
    }

    /// Every step a host will be handed, in any of the flows.
    pub fn steps(&self) -> Vec<&SemanticExtensionConfig> {
        self.flows.iter().flat_map(|f| f.flow.steps()).collect()
    }

    /// Everything on the channel, in order.
    pub fn entries(&self) -> &[Entry] {
        &self.entries
    }

    /// How every step that ended did so, in order.
    pub fn endings(&self) -> &[Ending] {
        &self.endings
    }

    /// Puts an entry on the channel and gives its place. Anyone who is not a flow here posts, and the
    /// host vouches for who they are. `about` names entries that are there.
    pub fn post(&mut self, author: &str, name: &str, value: Option<Any>, about: Vec<u64>) -> Result<u64, Refusal> {
        if self.flows.iter().any(|f| f.name == author) {
            return Err(Refusal::new("author-is-a-flow", "", vec![author.to_owned()], "a flow here has the author's name"));
        }
        let gone: Vec<String> = about.iter().filter(|&&a| a >= self.entries.len() as u64).map(u64::to_string).collect();
        if !gone.is_empty() {
            return Err(Refusal::new("no-such-entry", "", gone, "it is about an entry that is not there"));
        }
        Ok(self.add(author, bare(name), value, about))
    }

    /// The work that is waiting to be started, oldest first.
    pub fn waiting(&self) -> &[Work] {
        &self.waiting
    }

    /// Starts the run for a piece of work, from the entries it names and nothing else.
    pub fn start(&mut self, work: &Work) -> Result<(), Refusal> {
        let Some(at) = self.waiting.iter().position(|w| w == work) else {
            return Err(if self.passes.contains_key(&key(work)) {
                Refusal::new("already-started", "", vec![work.flow.clone()], "the work has its run")
            } else {
                Refusal::new("not-its-work", "", vec![work.flow.clone()], "the entries are not work for the flow")
            });
        };
        let flow = &self.flows.iter().find(|f| f.name == work.flow).expect("waiting work has a flow").flow;
        let frame = |&g: &u64| {
            let e = &self.entries[g as usize];
            Frame { name: e.name.clone(), author: e.author.clone(), value: e.value.clone() }
        };
        let run = Run::given(flow, work.given.iter().map(frame).collect())?;
        self.waiting.remove(at);
        self.passes.insert(key(work), Some(Pass { run, sent: 0, endings: 0 }));
        self.send(work);
        Ok(())
    }

    /// Hands out a step that is due in the run, or nothing when none is.
    pub fn next(&mut self, work: &Work) -> Result<Option<Due>, Refusal> {
        match self.passes.get_mut(&key(work)) {
            Some(pass) => Ok(pass.as_mut().and_then(|p| p.run.next())),
            None => Err(Refusal::new("no-run", "", vec![work.flow.clone()], "the work has no run")),
        }
    }

    /// Ends a step, as in a run. What the flow provides of what was added goes on the channel, and so
    /// does how the step ended.
    pub fn complete(&mut self, work: &Work, id: &str, attempt: u32, frames: Vec<Frame>) -> Result<(), Refusal> {
        self.pass(work, id)?.run.complete(id, attempt, frames)?;
        self.send(work);
        Ok(())
    }

    pub fn choose(&mut self, work: &Work, id: &str, attempt: u32, places: &[usize]) -> Result<(), Refusal> {
        self.pass(work, id)?.run.choose(id, attempt, places)?;
        self.send(work);
        Ok(())
    }

    pub fn retry(&mut self, work: &Work, id: &str, attempt: u32) -> Result<(), Refusal> {
        self.pass(work, id)?.run.retry(id, attempt)
    }

    pub fn skip(&mut self, work: &Work, id: &str, attempt: u32, reason: &str, message: &str) -> Result<(), Refusal> {
        self.pass(work, id)?.run.skip(id, attempt, reason, message)?;
        self.send(work);
        Ok(())
    }

    /// The run `id` is a step of. In one that is over no step is with the host.
    fn pass(&mut self, work: &Work, id: &str) -> Result<&mut Pass, Refusal> {
        match self.passes.get_mut(&key(work)) {
            Some(pass) => pass.as_mut().ok_or_else(|| Refusal::new("not-handed-out", id, vec![], "the step is not with the host")),
            None => Err(Refusal::new("no-run", "", vec![work.flow.clone()], "the work has no run")),
        }
    }

    /// Puts on the channel what the run has for it and has not sent. A board only grows at its end, so
    /// what was sent stays where it was.
    fn send(&mut self, work: &Work) {
        let provides = self.flows.iter().find(|f| f.name == work.flow).expect("a started run has a flow").provides().to_vec();
        let kept = self.passes.get_mut(&key(work)).expect("started");
        let pass = kept.as_mut().expect("not over before this");
        let ended: Vec<(String, How)> = pass.run.endings()[pass.endings..].to_vec();
        pass.endings += ended.len();
        let out: Vec<Frame> = pass.run.added().into_iter().filter(|f| provides.contains(&f.name)).skip(pass.sent).collect();
        pass.sent += out.len();
        if pass.run.is_done() {
            *kept = None;
        }
        self.endings.extend(ended.into_iter().map(|(id, how)| Ending { work: Some(work.clone()), id, how: Some(how) }));
        for f in out {
            self.add(&work.flow, &f.name, f.value, work.given.clone());
        }
    }

    fn add(&mut self, author: &str, name: &str, value: Option<Any>, about: Vec<u64>) -> u64 {
        let sequence = self.entries.len() as u64;
        self.entries.push(Entry { sequence, author: author.to_owned(), name: name.to_owned(), value, about });
        // A set is work or not for good, whatever comes later. So the only new work is that in which
        // this entry is the newest, and none of it is its author's.
        for f in self.flows.iter().filter(|f| f.name != author) {
            let new = self.sets(f.requires(), sequence).into_iter().map(|given| Work { flow: f.name.clone(), given });
            self.waiting.extend(new);
        }
        sequence
    }

    // ---- what belongs together: section 2 ------------------------------------------------------

    /// The sets that belong together, with one entry for each name, of which `newest` is the newest.
    fn sets(&self, requires: &[String], newest: u64) -> Vec<Vec<u64>> {
        let (Some(first), true) = (requires.first(), requires.contains(&self.entries[newest as usize].name)) else { return Vec::new() };
        let mut out = Vec::new();
        for thing in self.latest(newest, first) {
            let mut sets = vec![vec![thing]];
            for name in &requires[1..] {
                let fits = |&m: &u64| self.entries[m as usize].name == *name && self.latest(m, first).contains(&thing);
                let of: Vec<u64> =
                    if self.entries[newest as usize].name == *name { vec![newest] } else { (0..newest).filter(fits).collect() };
                sets = sets.iter().flat_map(|s| of.iter().map(move |&m| [s.as_slice(), &[m]].concat())).collect();
            }
            out.extend(sets.into_iter().filter(|s| s.contains(&newest) && self.agree(s)));
        }
        out
    }

    /// Whether no two entries of the set speak of different versions. Each answers for what it goes back
    /// to by itself; what it reaches only through another of the set is for that one to answer for.
    fn agree(&self, set: &[u64]) -> bool {
        let holds = |x: u64, y: u64| {
            let name = &self.entries[y as usize].name;
            !self.past(x, set).iter().any(|&b| self.entries[b as usize].name == *name) || self.latest(x, name).contains(&y)
        };
        // An earlier one need not hold to a later one that was made from it.
        (1..set.len()).all(|j| (1..j).all(|i| holds(set[j], set[i]) && (self.past(set[j], &[]).contains(&set[i]) || holds(set[i], set[j]))))
    }

    /// All that `m` goes back to, itself included, without going on through another of `set`.
    fn past(&self, m: u64, set: &[u64]) -> BTreeSet<u64> {
        let (mut seen, mut next) = (BTreeSet::new(), vec![m]);
        while let Some(k) = next.pop() {
            if seen.insert(k) && (k == m || !set.contains(&k)) {
                next.extend(&self.entries[k as usize].about);
            }
        }
        seen
    }

    /// The entries of a name that `m` goes back to, without those another of them goes back to.
    fn latest(&self, m: u64, name: &str) -> Vec<u64> {
        let of: Vec<u64> = self.past(m, &[]).into_iter().filter(|&a| self.entries[a as usize].name == name).collect();
        of.iter().copied().filter(|&a| !of.iter().any(|&b| b != a && self.past(b, &[]).contains(&a))).collect()
    }

    /// Whether `to` can come about from `from` through the flows. What a flow makes anew of a name it
    /// requires, such as the next draft, does not count.
    fn leads(&self, from: &str, to: &str) -> bool {
        let mut reached = vec![from];
        let mut at = 0;
        while at < reached.len() {
            let here = reached[at];
            for f in self.flows.iter().filter(|f| f.requires().iter().any(|r| r == here)) {
                for p in f.provides().iter().filter(|p| !f.requires().contains(p)) {
                    if p == to {
                        return true;
                    }
                    if !reached.contains(&p.as_str()) {
                        reached.push(p);
                    }
                }
            }
            at += 1;
        }
        false
    }
}

fn of_flow(code: &str, flow: &str, names: Vec<String>) -> Problem {
    Problem { step: String::new(), flow: flow.to_owned(), ..Problem::new(code, flow, names) }
}

fn key(work: &Work) -> (String, Vec<u64>) {
    (work.flow.clone(), work.given.clone())
}
