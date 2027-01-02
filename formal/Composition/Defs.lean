/-!
# slick's composition: what a flow is, what the check reads, and what a run does

A run is modelled the way the kernel keeps it: a table of the steps that have ended and how each
ended. `walk` reads a flow against that table and says what is on the board, which steps are due
and which were passed over. Nothing is assumed of a component: a step can be answered with any
of the data its command declares, or be skipped, and a retry can answer differently.

A list of steps is written as a chain (`Body`), so every definition and proof is one recursion.
A `Parallel` of several branches is a chain of two-way ones: each starts from the same board, and
their frames join in the order written once all have ended.
-/
set_option autoImplicit false
namespace Slick

abbrev Name := String

/-- One thing on the board: data under its type's name, or a condition under its own. -/
structure Frame (V : Type) where
  name : Name
  /-- The step that added it; empty for a frame the flow was given. -/
  writer : Name
  val : Option V
deriving Repr, DecidableEq

abbrev Board (V : Type) := List (Frame V)

/-- The steps of a flow, in the order written. The last field of each form is what follows. -/
inductive Body where
  | nil
  /-- A step: what its command requires and provides, and the conditions it waits for and
  achieves. -/
  | step (n : Name) (Rc Pc Rs Ps : List Name) (next : Body)
  /-- A flow used as a step: what it requires and provides, its index, its steps. -/
  | flow (n : Name) (R P I : List Name) (B : Body) (next : Body)
  /-- `K` rounds of `B`. -/
  | loop (n : Name) (K : Nat) (B : Body) (next : Body)
  /-- Two branches. `ns` is the step's name on the first of a chain, and empty on the others. -/
  | par (ns : List Name) (l r : Body) (next : Body)
deriving Repr

/-! ## Boards -/

variable {V : Type}

def names (C : Board V) : List Name := C.map (·.name)
def has (C : Board V) (t : Name) : Bool := (names C).contains t
def ready (R : List Name) (C : Board V) : Bool := R.all (has C)
def restrict (R : List Name) (C : Board V) : Board V := C.filter (fun f => R.contains f.name)
def rename (n : Name) (C : Board V) : Board V := C.map (fun f => { f with writer := n })

/-! ## Answers -/

/-- A step's name and the round of each loop around it, for the step and each flow around it. -/
abbrev Sid := List (Name × List Nat)

/-- Why a host gave a step up: its component said no, nobody answered, or the host no longer wanted it. -/
inductive Why where
  | failed
  | unanswered
  | stopped
deriving Repr, DecidableEq

/-- How a step ended: with the data its command wrote, by choosing among the values it was handed, or
skipped, and why. Choosing copies nothing: the conditions the step achieves carry the values chosen. -/
inductive Ans (V : Type) where
  | wrote (ws : List (Name × Option V))
  | chose (vs : List (Option V))
  | skip (why : Why)
deriving Repr, DecidableEq

/-- Whether it was skipped, for whatever reason. -/
def Ans.skipped : Ans V → Prop
  | .skip _ => True
  | _ => False

@[simp] theorem wrote_kept (ws : List (Name × Option V)) : (Ans.wrote ws).skipped = False := rfl
@[simp] theorem chose_kept (vs : List (Option V)) : (Ans.chose vs).skipped = False := rfl

/-- The steps that have ended. -/
abbrev Ended (V : Type) := Sid → Option (Ans V)

/-- The frames of the conditions `Ps`, one for each of `vs` and carrying it, or a
single empty frame when there is none. -/
def achieved (n : Name) (Ps : List Name) (vs : List (Option V)) : Board V :=
  Ps.flatMap (fun c => if vs.isEmpty then [⟨c, n, none⟩] else vs.map (fun v => ⟨c, n, v⟩))

/-- What a step adds when it completes: the data, then for each condition one frame per datum,
carrying it, or a single empty frame when there was no data. slick adds the conditions; the
component has no say in them. -/
def added (n : Name) (Ps : List Name) : Ans V → Board V
  | .skip _ => []
  | .chose vs => achieved n Ps vs
  | .wrote ws =>
    ws.map (fun w => ⟨w.1, n, w.2⟩) ++
      Ps.flatMap (fun c => if ws.isEmpty then [⟨c, n, none⟩] else ws.map (fun w => ⟨c, n, w.2⟩))

/-! ## The walk -/

/-- A step a host is handed. -/
structure Due (V : Type) where
  id : Sid
  Pc : List Name
  Ps : List Name
  handed : Board V
deriving Repr

structure Out (V : Type) where
  /-- The frames added so far. -/
  adds : Board V
  /-- Whether every step has ended or been passed over. -/
  done : Bool
  due : List (Due V)
  /-- Steps, and flows used as steps, passed over because a name they require had no frame. -/
  missed : List Sid

def Out.empty : Out V := ⟨[], true, [], []⟩

/-- First `a`; then, once it is done, `f` on what `a` added. -/
def Out.andThen (a : Out V) (f : Board V → Out V) : Out V :=
  if a.done then
    let b := f a.adds
    ⟨a.adds ++ b.adds, b.done, a.due ++ b.due, a.missed ++ b.missed⟩
  else a

def stepOut (E : Ended V) (id : Sid) (n : Name) (Rc Pc Rs Ps : List Name) (C : Board V) : Out V :=
  if ready (Rc ++ Rs) C then
    match E id with
    | some a => ⟨added n Ps a, true, [], []⟩
    | none => ⟨[], false, [⟨id, Pc, Ps, restrict (Rc ++ Rs) C⟩], []⟩
  else ⟨[], true, [], [id]⟩

/-- A flow used as a step hands back, when it is done, what its steps added of what it provides,
under its own step's name. Until then nothing of it is on the outer board. -/
def flowOut (id : Sid) (n : Name) (R P : List Name) (inner : Board V → Out V) (C : Board V) : Out V :=
  if ready R C then
    let i := inner (restrict R C)
    if i.done then ⟨rename n (restrict P i.adds), true, [], i.missed⟩
    else ⟨[], false, i.due, i.missed⟩
  else ⟨[], true, [], [id]⟩

/-- `k` rounds from round `j`, each on what the rounds before left. -/
def rounds (f : Nat → Board V → Out V) : Nat → Nat → Board V → Out V
  | 0, _, _ => .empty
  | k + 1, j, C => (f j C).andThen (fun D => rounds f k (j + 1) (C ++ D))

def parOut (a b : Out V) : Out V :=
  if a.done && b.done then ⟨a.adds ++ b.adds, true, [], a.missed ++ b.missed⟩
  else ⟨[], false, a.due ++ b.due, a.missed ++ b.missed⟩

/-- `pre` is the id of the flows around, `rs` the rounds of the loops around in this flow. -/
def walk (E : Ended V) : Body → Sid → List Nat → Board V → Out V
  | .nil, _, _, _ => .empty
  | .step n Rc Pc Rs Ps k, pre, rs, C =>
    (stepOut E (pre ++ [(n, rs)]) n Rc Pc Rs Ps C).andThen (fun D => walk E k pre rs (C ++ D))
  | .flow n R P _ B k, pre, rs, C =>
    (flowOut (pre ++ [(n, rs)]) n R P (walk E B (pre ++ [(n, rs)]) []) C).andThen
      (fun D => walk E k pre rs (C ++ D))
  | .loop _ K B k, pre, rs, C =>
    (rounds (fun j => walk E B pre (rs ++ [j])) K 1 C).andThen (fun D => walk E k pre rs (C ++ D))
  | .par _ l r k, pre, rs, C =>
    (parOut (walk E l pre rs C) (walk E r pre rs C)).andThen (fun D => walk E k pre rs (C ++ D))

/-! ## What a flow's text says -/

/-- The names a body can add. -/
def out : Body → List Name
  | .nil => []
  | .step _ _ Pc _ Ps k => Pc ++ Ps ++ out k
  | .flow _ _ P _ _ k => P ++ out k
  | .loop _ _ B k => out B ++ out k
  | .par _ l r k => out l ++ out r ++ out k

/-- The names its steps require, inside loops and branches but not inside flows. -/
def req : Body → List Name
  | .nil => []
  | .step _ Rc _ Rs _ k => Rc ++ Rs ++ req k
  | .flow _ R _ _ _ k => R ++ req k
  | .loop _ _ B k => req B ++ req k
  | .par _ l r k => req l ++ req r ++ req k

/-- The names of the steps of one flow. -/
def stepNames : Body → List Name
  | .nil => []
  | .step n _ _ _ _ k => n :: stepNames k
  | .flow n _ _ _ _ k => n :: stepNames k
  | .loop n _ B k => n :: (stepNames B ++ stepNames k)
  | .par ns l r k => ns ++ stepNames l ++ stepNames r ++ stepNames k

/-- A place where a run can hand out a step. -/
structure Site where
  id : Sid
  Pc : List Name
  Ps : List Name

/-- Every such place, at any depth and in every round. -/
def sites : Body → Sid → List Nat → List Site
  | .nil, _, _ => []
  | .step n _ Pc _ Ps k, pre, rs => ⟨pre ++ [(n, rs)], Pc, Ps⟩ :: sites k pre rs
  | .flow n _ _ _ B k, pre, rs => sites B (pre ++ [(n, rs)]) [] ++ sites k pre rs
  | .loop _ K B k, pre, rs =>
    (List.range' 1 K).flatMap (fun j => sites B pre (rs ++ [j])) ++ sites k pre rs
  | .par _ l r k, pre, rs => sites l pre rs ++ sites r pre rs ++ sites k pre rs

/-! ## The check -/

def missing (X A : List Name) : List Name := X.filter (fun t => !A.contains t)

structure Problem where
  code : String
  step : Name
  names : List Name
deriving Repr, DecidableEq

def report (code : String) (n : Name) (l : List Name) : List Problem :=
  if l.isEmpty then [] else [⟨code, n, l⟩]

def reportIf (b : Bool) (code : String) (n : Name) : List Problem :=
  if b then [⟨code, n, []⟩] else []

/-- The second and later uses of a name. -/
def repeated : List Name → List Name → List Name
  | _, [] => []
  | seen, n :: ns => (if seen.contains n then [n] else []) ++ repeated (n :: seen) ns

/-- The problems of a body read with the names `A` available, in a flow with index `I`. A flow
used as a step that has problems of its own is one problem, at that step. -/
def bodyProbs : Body → List Name → List Name → List Problem
  | .nil, _, _ => []
  | .step n Rc Pc Rs Ps k, I, A =>
    report "not-fed" n (missing (Rc ++ Rs) A) ++ reportIf (Pc.isEmpty && Ps.isEmpty) "no-provides" n ++
      report "not-a-condition" n (missing Ps I) ++ bodyProbs k I (A ++ (Pc ++ Ps))
  | .flow n R P I' B k, I, A =>
    report "not-fed" n (missing R A) ++
      reportIf (!((repeated [] (stepNames B)).isEmpty && (bodyProbs B I' R).isEmpty && !P.isEmpty &&
        (missing P (out B)).isEmpty && (missing R (req B)).isEmpty)) "nested-invalid" n ++
      bodyProbs k I (A ++ P)
  | .loop n K B k, I, A =>
    reportIf (K == 0) "bad-config" n ++ bodyProbs B I A ++ bodyProbs k I (A ++ out B)
  | .par _ l r k, I, A =>
    bodyProbs l I A ++ bodyProbs r I A ++ bodyProbs k I (A ++ (out l ++ out r))

/-- The check of a flow. -/
def check (R P I : List Name) (B : Body) : List Problem :=
  (repeated [] (stepNames B)).map (⟨"duplicate-name", ·, []⟩) ++ bodyProbs B I R ++
    reportIf P.isEmpty "no-provides" "" ++ report "exports-not-provided" "" (missing P (out B)) ++
    report "unused-requires" "" (missing R (req B))

end Slick
