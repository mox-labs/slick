import Composition
/-!
# slick's coordination: flows live on a channel

A flow is what is written. A host opens it on a channel, and it is then live: a circuit. The
channel keeps every entry put on it, in one order, with who put it there and which earlier entries it
is about.

The first name a flow requires is the thing its work is about: everything else goes back to it, through
any number of steps. Where one entry of a set goes back to a name another has, it is to that very entry;
only what an entry was made from may itself come from an earlier round. A flow never starts on a set
whose newest entry it wrote. Each set gets one pass: a run as in `Composition/Run.lean`, from a board
that holds that set and nothing else. What the flow provides goes on the channel as it lands, about the
entries the pass was given. The channel also keeps how each step ended.

Any number of passes may be under way at once. How many, and in which process, is the host's to
choose; so workers that share a queue are one flow with several passes under way. Whoever is not a flow
here (a person, an agent in conversation, a screen, another system) puts entries on when they like.
-/
set_option autoImplicit false
namespace Slick

/-- A flow as it is opened: the name it writes under here, and what its manifest says. -/
structure Live where
  name : Name
  R : List Name
  P : List Name
  index : List Name
  body : Body

variable {V : Type}

structure Entry (V : Type) where
  author : Name
  name : Name
  val : Option V
  /-- The places of the entries it is about. -/
  about : List Nat

def Entry.frame (e : Entry V) : Frame V := ⟨e.name, e.author, e.val⟩

abbrev Log (V : Type) := List (Entry V)

/-! ## What belongs together -/

def named (L : Log V) (r : Name) (m : Nat) : Bool := (L[m]?).any (·.name == r)

def pastOf (L : Log V) : Nat → Nat → List Nat
  | 0, _ => []
  | k + 1, m => match L[m]? with
    | none => []
    | some e => m :: (e.about.filter (· < m)).flatMap (pastOf L k)

/-- All that the entry at `m` goes back to, itself included. -/
def past (L : Log V) (m : Nat) : List Nat := pastOf L (m + 1) m

/-- The entries named `r` that `m` goes back to, without those a later one of them goes back to. -/
def version (L : Log V) (m : Nat) (r : Name) : List Nat :=
  let l := (past L m).filter (named L r)
  l.filter fun a => l.all fun b => b == a || ! (past L b).contains a

/-- The channel as `m` sees it when the others of `g` speak for themselves: what they are about is left out. -/
def alone (L : Log V) (g : List Nat) (m : Nat) : Log V :=
  L.mapIdx fun i e => if g.contains i && i != m then { e with about := [] } else e

/-- All that `m` goes back to other than through another of `g`. -/
def own (L : Log V) (g : List Nat) (m : Nat) : List Nat := past (alone L g m) m

/-- If `m` goes back to the name `r` at all, it is to `a`. -/
def okFor (L : Log V) (m : Nat) (r : Name) (a : Nat) : Bool :=
  (version L m r).isEmpty || (version L m r).contains a

/-- The same, where what `m` goes back to only through another of `g` is for that one to answer for. -/
def holdsTo (L : Log V) (g : List Nat) (m : Nat) (r : Name) (a : Nat) : Bool :=
  ! (own L g m).any (named L r) || okFor L m r a

def agree (L : Log V) (g : List Nat) : List (Name × Nat) → Bool
  | [] => true
  | (r, a) :: ps =>
    ps.all (fun (s, m) => holdsTo L g m r a && ((past L m).contains a || holdsTo L g a s m)) && agree L g ps

def fits (L : Log V) : List (Name × Nat) → Bool
  | [] => false
  | (r, a) :: ps => ps.all (fun (_, m) => (version L m r).contains a) && agree L (((r, a) :: ps).map (·.2)) ps

/-- One entry for each name. -/
def picks (L : Log V) : List Name → List (List Nat)
  | [] => [[]]
  | r :: rs => ((List.range L.length).filter (named L r)).flatMap fun m => (picks L rs).map (m :: ·)

def fresh (u : Live) (L : Log V) (g : List Nat) : Bool := (L[g.foldl max 0]?).any (·.author != u.name)

/-- All the work the channel holds for `u`. Each of these gets one pass. -/
def work (u : Live) (L : Log V) : List (List Nat) :=
  (picks L u.R).filter fun g => fits L (u.R.zip g) && fresh u L g

/-! ## The same, as one would say it -/

/-- `m` goes back to `a`: it is `a`, or is about something earlier that goes back to `a`. -/
inductive Back (L : Log V) : Nat → Nat → Prop where
  | self {m : Nat} {e : Entry V} (h : L[m]? = some e) : Back L m m
  | step {m k a : Nat} {e : Entry V} (h : L[m]? = some e) (hk : k ∈ e.about) (hm : k < m)
      (b : Back L k a) : Back L m a

/-- `a` is a latest entry named `r` that `m` goes back to. -/
def Latest (L : Log V) (m : Nat) (r : Name) (a : Nat) : Prop :=
  Back L m a ∧ named L r a = true ∧ ∀ b, Back L m b → named L r b = true → Back L b a → b = a

/-- The board a pass starts from. -/
def board (L : Log V) (g : List Nat) : Board V := g.filterMap fun m => (L[m]?).map Entry.frame

/-! ## The world and its turns -/

/-- A pass: its run, and how many of its entries have gone out. It is kept when it is over. -/
structure Pass (V : Type) where
  run : State V
  sent : Nat

/-- How a step ended: in which flow, in the pass given which entries, and with what. -/
structure Ending (V : Type) where
  flow : Name
  given : List Nat
  step : Sid
  ans : Ans V

structure World (V : Type) where
  log : Log V
  /-- Every step that has ended, in order. Nothing starts because of it; it is there to be read. -/
  ends : List (Ending V)
  /-- The pass of a flow, by its place in the list of flows, for a set of entries. There is room for
  one. -/
  pass : Nat → List Nat → Option (Pass V)

def World.start : World V := ⟨[], [], fun _ _ => none⟩

def World.set (w : World V) (i : Nat) (g : List Nat) (p : Pass V) :
    Nat → List Nat → Option (Pass V) :=
  fun j m => if j = i ∧ m = g then some p else w.pass j m

def outcome (u : Live) (L : Log V) (g : List Nat) (r : State V) : Out V :=
  walk r.ended u.body [] [] (board L g)

/-- What a pass has for the channel so far: each frame it added of a name the flow provides. -/
def queue (u : Live) (L : Log V) (g : List Nat) (r : State V) : List (Entry V) :=
  (restrict u.P (outcome u L g r).adds).map fun f => ⟨u.name, f.name, f.val, g⟩

/-- The step an event ends, if it ends one. -/
def Event.over : Event → Option Sid
  | .complete s _ => some s
  | .skip s _ => some s
  | _ => none

def endings (u : Live) (g : List Nat) (e : Event) (r : State V) : List (Ending V) :=
  match e.over with
  | some s => (r.ended s).toList.map fun a => ⟨u.name, g, s, a⟩
  | none => []

inductive Act (V : Type) where
  | post (e : Entry V)
  | start (i : Nat) (g : List Nat)
  | inside (i : Nat) (g : List Nat) (e : Event)
  | publish (i : Nat) (g : List Nat)

/-- What brings new work in: something said from outside, or a step tried again. -/
def Act.renews : Act V → Bool
  | .post _ => true
  | .inside _ _ e => e.isRetry
  | _ => false

/-- What slick can do by itself. Whether a step that was handed out is answered, tried again or given up
on is for whoever has it. -/
def Act.auto : Act V → Bool
  | .start .. => true
  | .publish .. => true
  | .inside _ _ (.next _) => true
  | _ => false

/-- `K` is the flows live on the channel. -/
inductive Turn (K : List Live) : World V → Act V → World V → Prop where
  | post {w : World V} {e : Entry V} (ha : ∀ u ∈ K, u.name ≠ e.author)
      (hb : ∀ a ∈ e.about, a < w.log.length) :
      Turn K w (.post e) { w with log := w.log ++ [e] }
  | start {w : World V} {i : Nat} {u : Live} {g : List Nat} (hu : K[i]? = some u)
      (hg : g ∈ work u w.log) (hp : w.pass i g = none) :
      Turn K w (.start i g) { w with pass := w.set i g ⟨.start, 0⟩ }
  | inside {w : World V} {i : Nat} {u : Live} {g : List Nat} {p : Pass V} {e : Event} {r : State V}
      (hu : K[i]? = some u) (hp : w.pass i g = some p)
      (hm : Move u.body (board w.log g) p.run e r) :
      Turn K w (.inside i g e) ⟨w.log, w.ends ++ endings u g e r, w.set i g ⟨r, p.sent⟩⟩
  | publish {w : World V} {i : Nat} {u : Live} {g : List Nat} {p : Pass V} {e : Entry V}
      (hu : K[i]? = some u) (hp : w.pass i g = some p)
      (hq : (queue u w.log g p.run)[p.sent]? = some e) :
      Turn K w (.publish i g) ⟨w.log ++ [e], w.ends, w.set i g ⟨p.run, p.sent + 1⟩⟩

inductive Turns (K : List Live) : World V → List (Act V) → World V → Prop where
  | none {w : World V} : Turns K w [] w
  | more {w x y : World V} {a : Act V} {as : List (Act V)} (h : Turns K w as x) (t : Turn K x a y) :
      Turns K w (as ++ [a]) y

/-- What the flows of `K` can reach from an empty channel. -/
def Reach (K : List Live) (w : World V) : Prop := ∃ as, Turns K .start as w

/-- There is nothing slick can do by itself. Steps may still be out with somebody. -/
def Still (K : List Live) (w : World V) : Prop := ∀ a x, a.auto = true → ¬ Turn K w a x

/-! ## Flows that feed each other -/

def feeds (u v : Live) : Bool := u.P.any v.R.contains

/-- The flows' places in an order in which nobody is fed by someone later, if there is one: take a
flow that no other flow still waiting feeds, and go on. -/
def line (K : List Live) : Nat → List Nat → Option (List Nat)
  | _, [] => some []
  | 0, _ => none
  | n + 1, W =>
    match W.find? (fun i => W.all fun j => j == i || ! fed K j i) with
    | none => none
    | some i => (line K n (W.erase i)).map (i :: ·)
where
  fed (K : List Live) (j i : Nat) : Bool :=
    match K[j]?, K[i]? with
    | some u, some v => feeds u v
    | _, _ => false

/-- No two of the flows feed each other, directly or through others. -/
def onward (K : List Live) : Bool := (line K K.length (List.range K.length)).isSome

end Slick
