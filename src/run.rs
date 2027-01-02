//! The component protocol and the run (RFC-0003 sections 3 and 4): `start`, `next`, `complete`,
//! `choose`, `retry`, `skip`, `result`. slick runs nothing: a host asks which step is due, runs it
//! and answers.
//!
//! A run keeps only the answers it was given. Every call walks the flow from the top and reads
//! those answers, so a step's frames stand where the step is written, whenever it finished.

use std::collections::{HashMap, HashSet};
use std::fmt;

use crate::check::{provides_of, Checked, Flow, Integrator, Member, StepMember};
use crate::model::{bare, construct::Part, ending::How, Any, Construct, Due, Frame, Refusal, Results, RunResult, Skipped};

/// Why a call was refused. `run.proto` lists the codes. A refused call changes nothing. A host matches on `code` and never on `message`.
impl Refusal {
    pub(crate) fn new(code: &str, id: &str, names: Vec<String>, message: &str) -> Refusal {
        let about = if names.is_empty() { id.to_owned() } else { names.join(", ") };
        Refusal { code: code.to_owned(), id: id.to_owned(), message: format!("{message}: {about}"), names }
    }
}

impl fmt::Display for Refusal {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{}: {}", self.code, self.message)
    }
}

impl std::error::Error for Refusal {}

/// A frame on the board, its value kept once in the run and named here by its place.
#[derive(Clone)]
struct Slot {
    name: String,
    author: String,
    value: Option<usize>,
}

/// The steps that added nothing: those the host gave up, and the ids of those passed over.
#[derive(Clone, Default)]
struct Lost {
    skipped: Vec<Skipped>,
    passed_over: Vec<String>,
}

impl Lost {
    /// Those after the first `n` skipped and the first `m` passed over.
    fn after(&self, (n, m): (usize, usize)) -> Lost {
        Lost { skipped: self.skipped[n..].to_vec(), passed_over: self.passed_over[m..].to_vec() }
    }
}

/// The board while it is walked.
#[derive(Clone)]
enum Node {
    /// What one step added. Of a flow used as a step, `lost` has the steps inside it, and `inside` is the
    /// board of its own that it worked on.
    Wrote { step: String, slots: Vec<Slot>, lost: Lost, inside: Vec<Node> },
    /// What a flow used as a step was handed, kept apart as it was made outside.
    Given(Vec<Node>),
    /// One round or branch, and the names its steps can add. `round` tells a round of a loop from a branch
    /// of a parallel.
    Part { step: String, index: u32, round: bool, can: Vec<String>, nodes: Vec<Node> },
}

/// The board read flat.
fn flat(board: &[Node]) -> Vec<&Slot> {
    board
        .iter()
        .flat_map(|n| match n {
            Node::Wrote { slots, .. } => slots.iter().collect(),
            Node::Given(nodes) | Node::Part { nodes, .. } => flat(nodes),
        })
        .collect()
}

/// What is handed over of these: an item that is there more than once under a name only where it came
/// last. A frame without a value is no item, and each stays.
fn once(slots: Vec<&Slot>) -> Vec<&Slot> {
    let mut seen = HashSet::new();
    let mut kept: Vec<&Slot> = slots.into_iter().rev().filter(|s| s.value.is_none() || seen.insert((&s.name, s.value))).collect();
    kept.reverse();
    kept
}

/// A step the host has been handed: its latest attempt, and whether the host still has it.
struct Held {
    attempt: u32,
    out: bool,
}

/// What the walk meets besides the board: the steps that are due, and those that added nothing.
#[derive(Default)]
struct Met<'a> {
    due: Vec<Open<'a>>,
    lost: Lost,
}

/// A step that is due, and the part of the board it is handed.
struct Open<'a> {
    id: String,
    step: &'a StepMember,
    handed: Vec<Node>,
}

/// One run of a flow.
pub struct Run {
    flow: Flow,
    given: Vec<Slot>,
    values: Vec<Any>,
    /// What each step that ended added, or why it was given up.
    ended: HashMap<String, Result<Vec<Slot>, Skipped>>,
    /// How each of them ended, in order.
    endings: Vec<(String, How)>,
    held: HashMap<String, Held>,
}

fn has(board: &[Node], name: &str) -> bool {
    flat(board).iter().any(|f| f.name == name)
}

fn ready(requires: &[String], board: &[Node]) -> bool {
    requires.iter().all(|n| has(board, n))
}

/// The frames of these names, kept apart as the board keeps them, and every step that added nothing. A
/// round or branch that can add none of the names is left out, and the others keep their numbers.
fn only(names: &[String], board: &[Node]) -> Vec<Node> {
    board
        .iter()
        .filter_map(|n| match n {
            Node::Wrote { step, slots, lost, .. } => {
                wrote(step, slots.iter().filter(|f| names.contains(&f.name)).cloned().collect(), lost.clone())
            }
            Node::Given(nodes) => given(only(names, nodes)),
            Node::Part { step, index, round, can, nodes } => can.iter().any(|n| names.contains(n)).then(|| Node::Part {
                step: step.clone(),
                index: *index,
                round: *round,
                can: can.clone(),
                nodes: only(names, nodes),
            }),
        })
        .collect()
}

/// What was made last of `name`: of a loop, by the last round that made any; of a parallel, by each
/// branch, since no branch is the last.
fn last(name: &str, board: &[Node]) -> Vec<Slot> {
    let Some(at) = board.iter().rposition(|n| has(std::slice::from_ref(n), name)) else { return Vec::new() };
    match &board[at] {
        Node::Wrote { slots, .. } => slots.iter().filter(|f| f.name == name).cloned().collect(),
        Node::Given(nodes) | Node::Part { round: true, nodes, .. } => last(name, nodes),
        Node::Part { step: parallel, .. } => board
            .iter()
            .filter_map(|n| match n {
                Node::Part { step, nodes, .. } if step == parallel => Some(last(name, nodes)),
                _ => None,
            })
            .flatten()
            .collect(),
    }
}

/// What a step adds when it ends with `data`: those frames if `written`, and each condition it
/// achieves, once for each of them, or once with no value when there are none.
fn added(step: &StepMember, data: Vec<Slot>, written: bool) -> Vec<Slot> {
    let mut out = if written { data.clone() } else { Vec::new() };
    for condition in &step.provides {
        if data.is_empty() {
            out.push(Slot { name: condition.clone(), author: step.name.clone(), value: None });
        }
        out.extend(data.iter().map(|d| Slot { name: condition.clone(), author: step.name.clone(), value: d.value }));
    }
    out
}

impl Run {
    /// Begins a run of a flow that passed the check, from the frames it is given. Refused when a
    /// name the flow requires has no frame, or a frame has a name the flow does not require.
    pub fn start(flow: &Checked, given: Vec<Frame>) -> Result<Run, Refusal> {
        Run::given(flow, given.into_iter().map(|f| Frame { author: String::new(), ..f }).collect())
    }

    /// The same, keeping who wrote each frame: what a channel gives a run.
    pub(crate) fn given(flow: &Checked, given: Vec<Frame>) -> Result<Run, Refusal> {
        let mut run = Run {
            flow: flow.0.clone(),
            given: Vec::new(),
            values: Vec::new(),
            ended: HashMap::new(),
            endings: Vec::new(),
            held: HashMap::new(),
        };
        run.given = given.into_iter().map(|f| run.slot(bare(&f.name), &f.author, f.value)).collect();
        let missing: Vec<String> = run.flow.requires.iter().filter(|n| !run.given.iter().any(|f| f.name == **n)).cloned().collect();
        if !missing.is_empty() {
            return Err(Refusal::new("missing-input", "", missing, "the flow requires a name it was given no frame of"));
        }
        let extra: Vec<String> = run.given.iter().map(|f| f.name.clone()).filter(|n| !run.flow.requires.contains(n)).collect();
        if !extra.is_empty() {
            return Err(Refusal::new("unexpected-input", "", extra, "the flow was given a frame of a name it does not require"));
        }
        run.settle();
        Ok(run)
    }

    /// Hands out the step written first of those that are due and not handed out, or nothing when there
    /// is none.
    #[allow(clippy::should_implement_trait)] // a call of the protocol, with the same name in every language
    pub fn next(&mut self) -> Option<Due> {
        let due = self.met().due;
        let d = due.iter().find(|d| self.held.get(&d.id).is_none_or(|h| !h.out))?;
        let attempt = self.held.get(&d.id).map_or(0, |h| h.attempt) + 1;
        let due = Due {
            id: d.id.clone(),
            attempt,
            step: Some(d.step.step.clone()),
            frames: once(flat(&d.handed)).into_iter().map(|s| self.frame(s)).collect(),
            construct: d.step.integrator.map(|_| self.construct(&d.handed)),
        };
        self.held.insert(due.id.clone(), Held { attempt, out: true });
        Some(due)
    }

    /// Ends the step with the data frames its command wrote. slick adds the frames of the
    /// conditions the step achieves, and writes the step's name on every frame.
    pub fn complete(&mut self, id: &str, attempt: u32, frames: Vec<Frame>) -> Result<(), Refusal> {
        let step = self.with_host(id, attempt)?;
        let outside: Vec<String> = frames.iter().map(|f| bare(&f.name).to_owned()).filter(|n| !step.command_provides.contains(n)).collect();
        if !outside.is_empty() {
            return Err(Refusal::new("not-provided", id, outside, "the step's command does not provide a name it answered with"));
        }
        if frames.is_empty() && step.provides.is_empty() {
            return Err(Refusal::new("nothing-added", id, vec![], "no frame was given and the step achieves no condition"));
        }
        // The data frames, then each condition's frames in the order of the data frames.
        let data: Vec<Slot> = frames.into_iter().map(|f| self.slot(bare(&f.name), &step.name, f.value)).collect();
        let wrote = How::Wrote(self.results(&data));
        self.end(id, wrote, Ok(added(&step, data, true)));
        self.settle();
        Ok(())
    }

    /// Ends the step by choosing among the frames it was handed, by their places in `frames`, from
    /// 0. The conditions the step achieves carry the values chosen, and nothing is copied.
    pub fn choose(&mut self, id: &str, attempt: u32, places: &[usize]) -> Result<(), Refusal> {
        let step = self.with_host(id, attempt)?;
        let handed = self.met().due.into_iter().find(|d| d.id == id).expect("a held step is due").handed;
        let handed = once(flat(&handed));
        if places.iter().any(|&p| p >= handed.len()) {
            return Err(Refusal::new("not-handed", id, vec![], "a place names no frame the step was handed"));
        }
        if places.is_empty() || step.provides.is_empty() {
            return Err(Refusal::new("nothing-added", id, vec![], "nothing was chosen or the step achieves no condition"));
        }
        self.take(id, &step, places.iter().map(|&p| handed[p].clone()).collect());
        self.settle();
        Ok(())
    }

    /// Puts the step back as due. The attempt before it can no longer answer.
    pub fn retry(&mut self, id: &str, attempt: u32) -> Result<(), Refusal> {
        self.with_host(id, attempt)?;
        self.held.get_mut(id).expect("held").out = false;
        Ok(())
    }

    /// Gives the step up: it ends with nothing added. `reason` is `failed`, `unanswered` or `stopped`, and
    /// `message` what the host says about it. Both are kept in the result, and slick reads neither.
    pub fn skip(&mut self, id: &str, attempt: u32, reason: &str, message: &str) -> Result<(), Refusal> {
        self.with_host(id, attempt)?;
        if !["failed", "unanswered", "stopped"].contains(&reason) {
            return Err(Refusal::new(
                "unknown-reason",
                id,
                vec![reason.to_owned()],
                "a step is skipped because it `failed`, was `unanswered` or was `stopped`",
            ));
        }
        let skipped = Skipped { id: id.to_owned(), attempt, reason: reason.to_owned(), message: message.to_owned() };
        self.end(id, How::Skipped(skipped.clone()), Err(skipped));
        self.settle();
        Ok(())
    }

    /// The run's result so far.
    pub fn result(&self) -> RunResult {
        let (board, met, _) = self.walked();
        let added = &flat(&board)[self.given.len()..];
        let (established, not_established) = self.flow.provides.iter().cloned().partition(|n| added.iter().any(|f| f.name == *n));
        let skipped = self
            .endings
            .iter()
            .filter_map(|(_, how)| match how {
                How::Skipped(s) => Some(s.clone()),
                _ => None,
            })
            .collect();
        RunResult {
            flow: self.flow.name.clone(),
            construct: Some(self.construct(&board)),
            established,
            not_established,
            skipped,
            passed_over: met.lost.passed_over,
        }
    }

    /// What the steps have added to the board so far.
    pub(crate) fn added(&self) -> Vec<Frame> {
        let (board, ..) = self.walked();
        flat(&board)[self.given.len()..].iter().map(|s| self.frame(s)).collect()
    }

    /// Whether the run is over: every step has ended or been passed over.
    pub fn is_done(&self) -> bool {
        self.walked().2
    }

    /// How each step that ended did so, in order, slick's own integrators included.
    pub(crate) fn endings(&self) -> &[(String, How)] {
        &self.endings
    }

    /// The board so far, what the walk met, and whether the run is over.
    fn walked(&self) -> (Vec<Node>, Met<'_>, bool) {
        let (mut board, mut met) = (wrote("", self.given.clone(), Lost::default()).into_iter().collect(), Met::default());
        let done = self.list(&self.flow.body, &mut board, "", "", &mut met);
        (board, met, done)
    }

    fn met(&self) -> Met<'_> {
        self.walked().1
    }

    fn end(&mut self, id: &str, how: How, added: Result<Vec<Slot>, Skipped>) {
        self.held.remove(id);
        self.ended.insert(id.to_owned(), added);
        self.endings.push((id.to_owned(), how));
    }

    /// Ends a step with what was chosen of the frames it was handed.
    fn take(&mut self, id: &str, step: &StepMember, chosen: Vec<Slot>) {
        let how = How::Chose(self.results(&chosen));
        self.end(id, how, Ok(added(step, chosen, false)));
    }

    /// Ends slick's own integrators that are due, and those that are due after them, until none is.
    fn settle(&mut self) {
        let own = |d: Open<'_>| {
            let chosen = match d.step.integrator? {
                Integrator::Last => last(d.step.requires.first()?, &d.handed),
                Integrator::All => flat(&d.handed).into_iter().cloned().collect(),
                Integrator::Command => return None,
            };
            Some((d.id, d.step.clone(), once(chosen.iter().collect()).into_iter().cloned().collect()))
        };
        while let Some((id, step, chosen)) = self.met().due.into_iter().find_map(own) {
            self.take(&id, &step, chosen);
        }
    }

    fn results(&self, slots: &[Slot]) -> Results {
        Results { frames: slots.iter().map(|s| self.frame(s)).collect() }
    }

    fn construct(&self, board: &[Node]) -> Construct {
        let part = |n: &Node| match n {
            Node::Wrote { step, slots, lost, inside } => Part {
                step: step.clone(),
                frames: slots.iter().map(|s| self.frame(s)).collect(),
                inside: (!inside.is_empty()).then(|| self.construct(inside)),
                skipped: lost.skipped.clone(),
                passed_over: lost.passed_over.clone(),
                ..Part::default()
            },
            Node::Given(nodes) => Part { construct: Some(self.construct(nodes)), ..Part::default() },
            Node::Part { step, index, nodes, .. } => {
                Part { step: step.clone(), index: *index, construct: Some(self.construct(nodes)), ..Part::default() }
            }
        };
        Construct { parts: board.iter().map(part).collect() }
    }

    fn slot(&mut self, name: &str, author: &str, value: Option<Any>) -> Slot {
        let value = value.map(|v| {
            self.values.push(v);
            self.values.len() - 1
        });
        Slot { name: name.to_owned(), author: author.to_owned(), value }
    }

    fn frame(&self, s: &Slot) -> Frame {
        Frame { name: s.name.clone(), author: s.author.clone(), value: s.value.map(|i| self.values[i].clone()) }
    }

    /// The step `id` names, if the host has it and `attempt` is the one handed out.
    fn with_host(&self, id: &str, attempt: u32) -> Result<StepMember, Refusal> {
        let Some(h) = self.held.get(id).filter(|h| h.out) else {
            return Err(Refusal::new("not-handed-out", id, vec![], "the step is not with the host"));
        };
        if attempt != h.attempt {
            return Err(Refusal::new("wrong-attempt", id, vec![], "the attempt is not the one handed out"));
        }
        Ok(self.met().due.into_iter().find(|d| d.id == id).expect("a held step is due").step.clone())
    }

    // ---- the walk, reading the answers given so far --------------------------------------------

    /// Steps a list on `board`, leaving what it adds on the board. False when a step in it is
    /// still due. `pre` is the id of the flows around, `rounds` the rounds of the loops around.
    fn list<'a>(&'a self, body: &'a [Member], board: &mut Vec<Node>, pre: &str, rounds: &str, met: &mut Met<'a>) -> bool {
        body.iter().all(|m| self.member(m, board, pre, rounds, met))
    }

    fn member<'a>(&'a self, m: &'a Member, board: &mut Vec<Node>, pre: &str, rounds: &str, met: &mut Met<'a>) -> bool {
        let id = |name: &str| format!("{pre}{name}{rounds}");
        let before = (met.lost.skipped.len(), met.lost.passed_over.len());
        match m {
            Member::Step(s) => {
                let id = id(&s.name);
                let requires = s.all_requires();
                let slots = match self.ended.get(&id) {
                    Some(Ok(slots)) => slots.clone(),
                    Some(Err(skipped)) => {
                        met.lost.skipped.push(skipped.clone());
                        Vec::new()
                    }
                    None if ready(&requires, board) => {
                        met.due.push(Open { id, step: s, handed: only(&requires, board) });
                        return false;
                    }
                    None => {
                        met.lost.passed_over.push(id);
                        Vec::new()
                    }
                };
                board.extend(wrote(&s.name, slots, met.lost.after(before)));
                true
            }
            Member::Flow { name, flow } => {
                if !ready(&flow.requires, board) {
                    met.lost.passed_over.push(id(name));
                    board.extend(wrote(name, Vec::new(), met.lost.after(before)));
                    return true;
                }
                // A fresh board holding only what the flow requires, as what it was given; it hands back
                // what its own steps added of what it provides, with the flow's step as their author.
                let mut inside: Vec<Node> = given(only(&flow.requires, board)).into_iter().collect();
                let given = flat(&inside).len();
                let done = self.list(&flow.body, &mut inside, &format!("{}/", id(name)), "", met);
                let back = |s: &&&Slot| done && flow.provides.contains(&s.name);
                let slots = flat(&inside)[given..].iter().filter(back).map(|s| Slot { author: name.clone(), ..(*s).clone() }).collect();
                board.push(Node::Wrote { step: name.clone(), slots, lost: met.lost.after(before), inside });
                done
            }
            Member::Parallel { name, branches } => {
                // Each branch starts from the board as the Parallel found it. Their frames are
                // added when every branch has ended, in the order the branches are written.
                let start = board.len();
                let mut parts = Vec::new();
                let mut done = true;
                for (i, b) in (1..).zip(branches) {
                    done &= self.list(b, board, pre, rounds, met);
                    parts.push(Node::Part {
                        step: name.clone(),
                        index: i,
                        round: false,
                        can: b.iter().flat_map(provides_of).collect(),
                        nodes: board.split_off(start),
                    });
                }
                if done {
                    board.extend(parts);
                }
                done
            }
            Member::Loop { name, rounds: k, body } => (1..=*k).all(|i| {
                let start = board.len();
                let done = self.list(body, board, pre, &format!("{rounds}#r{i}"), met);
                let nodes = board.split_off(start);
                board.push(Node::Part {
                    step: name.clone(),
                    index: i,
                    round: true,
                    can: body.iter().flat_map(provides_of).collect(),
                    nodes,
                });
                done
            }),
        }
    }
}

/// What a step added, or why it added nothing, and nothing if there is neither.
fn wrote(step: &str, slots: Vec<Slot>, lost: Lost) -> Option<Node> {
    let none = slots.is_empty() && lost.skipped.is_empty() && lost.passed_over.is_empty();
    (!none).then(|| Node::Wrote { step: step.to_owned(), slots, lost, inside: Vec::new() })
}

fn given(nodes: Vec<Node>) -> Option<Node> {
    (!nodes.is_empty()).then_some(Node::Given(nodes))
}
