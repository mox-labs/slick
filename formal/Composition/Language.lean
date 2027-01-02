import Composition.Settle
import Composition.Checked
/-!
# The language: what a manifest says, when it is valid, and what it means

`Steps` is the grammar. `FlowOk` says in rules when a flow is valid, with the commands and flows a catalog holds.
`read` turns a flow into the `Body` that runs, and `accepts` is the check as a program. `Valid.lean` proves that the
rules and the program agree.

How names are spelled, and the fields of a component's own config, are outside this.
-/
set_option autoImplicit false
namespace Slick
variable {V : Type}

/-! ## The grammar -/

/-- What brings results together: slick's own two, or a command. -/
inductive With where
  | last
  | all
  | command (T : Name)
deriving Repr, DecidableEq

mutual
/-- The steps of a flow, in the order written. `next` is what follows. -/
inductive Steps where
  | nil
  /-- A step that uses what the catalog has under `T`, a command or a flow. `Rs` and `Ps` are the conditions it
  waits for and achieves. -/
  | use (n T : Name) (Rs Ps : List Name) (next : Steps)
  | integrate (n : Name) (w : With) (Rs Ps : List Name) (next : Steps)
  | loop (n : Name) (K : Nat) (body : Steps) (next : Steps)
  | parallel (n : Name) (bs : Branches) (next : Steps)
inductive Branches where
  | nil
  | more (b : Steps) (bs : Branches)
end

structure Command where
  requires : List Name
  provides : List Name

structure Flow where
  requires : List Name
  provides : List Name
  /-- The index: the conditions its steps may achieve. -/
  conditions : List Name
  steps : Steps

/-- What is registered, by type. -/
structure Catalog where
  commands : List (Name × Command)
  flows : List (Name × Flow)

def Catalog.command (Γ : Catalog) (T : Name) : Option Command := Γ.commands.lookup T
def Catalog.flow (Γ : Catalog) (T : Name) : Option Flow := Γ.flows.lookup T

mutual
/-- The names of the steps of one flow. -/
def Steps.named : Steps → List Name
  | .nil => []
  | .use n _ _ _ k => n :: k.named
  | .integrate n _ _ _ k => n :: k.named
  | .loop n _ b k => n :: (b.named ++ k.named)
  | .parallel n bs k => n :: (bs.named ++ k.named)
def Branches.named : Branches → List Name
  | .nil => []
  | .more b bs => b.named ++ bs.named
end

/-! ## When a flow is valid -/

mutual
/-- With the names `A` there, in a flow with the conditions `I`, the steps are valid. They need `N` and give `G`. -/
inductive Fits (Γ : Catalog) : List Name → List Name → Steps → List Name → List Name → Prop
  | nil {I A} : Fits Γ I A .nil [] []
  | command {I A n T Rs Ps k c N G} :
      Γ.command T = some c →
      c.requires ++ Rs ⊆ A → c.provides ++ Ps ≠ [] → Ps ⊆ I →
      Fits Γ I (A ++ (c.provides ++ Ps)) k N G →
      Fits Γ I A (.use n T Rs Ps k) (c.requires ++ Rs ++ N) (c.provides ++ Ps ++ G)
  | flow {I A n T k f N G} :
      Γ.command T = none → Γ.flow T = some f → FlowOk Γ f →
      f.requires ⊆ A →
      Fits Γ I (A ++ f.provides) k N G →
      Fits Γ I A (.use n T [] [] k) (f.requires ++ N) (f.provides ++ G)
  /-- slick's own integrators bring together the frames of one name. -/
  | integrate {I A n w r Ps k N G} :
      w = .last ∨ w = .all →
      r ∈ A → Ps ≠ [] → Ps ⊆ I →
      Fits Γ I (A ++ Ps) k N G →
      Fits Γ I A (.integrate n w [r] Ps k) (r :: N) (Ps ++ G)
  | integrateBy {I A n T Rs Ps k c N G} :
      Γ.command T = some c → c.requires ++ Rs ≠ [] →
      c.requires ++ Rs ⊆ A → c.provides ++ Ps ≠ [] → Ps ⊆ I →
      Fits Γ I (A ++ (c.provides ++ Ps)) k N G →
      Fits Γ I A (.integrate n (.command T) Rs Ps k) (c.requires ++ Rs ++ N) (c.provides ++ Ps ++ G)
  /-- What a round needs is there before the first. -/
  | loop {I A n K b k N G N' G'} :
      0 < K → Fits Γ I A b N G →
      Fits Γ I (A ++ G) k N' G' →
      Fits Γ I A (.loop n K b k) (N ++ N') (G ++ G')
  | parallel {I A n bs k N G N' G'} :
      FitAll Γ I A bs N G →
      Fits Γ I (A ++ G) k N' G' →
      Fits Γ I A (.parallel n bs k) (N ++ N') (G ++ G')
/-- Each branch is valid with the names there before all of them: none sees another's. -/
inductive FitAll (Γ : Catalog) : List Name → List Name → Branches → List Name → List Name → Prop
  | nil {I A} : FitAll Γ I A .nil [] []
  | more {I A b bs N G N' G'} :
      Fits Γ I A b N G → FitAll Γ I A bs N' G' →
      FitAll Γ I A (.more b bs) (N ++ N') (G ++ G')
/-- **A valid flow.** Its steps have different names and are valid with what it requires; it provides something,
and only what its steps give; and it requires only what they need. A flow that uses itself is not valid, since
no derivation ends. -/
inductive FlowOk (Γ : Catalog) : Flow → Prop
  | intro {f N G} :
      f.steps.named.Nodup → Fits Γ f.conditions f.requires f.steps N G →
      f.provides ≠ [] → f.provides ⊆ G → f.requires ⊆ N →
      FlowOk Γ f
end

/-! ## What a flow means -/

/-- The flow as it runs; where slick's own integrators are, by the names on the way, and which each is; and what
kept it from being read. -/
structure Core where
  body : Body
  picks : List (List Name × Pick)
  problems : List Problem

/-- The branches as a chain of two-way ones. -/
def parOf (ns : List Name) : List Body → Body → Body
  | [], k => .par ns .nil .nil k
  | [b], k => .par ns b .nil k
  | [a, b], k => .par ns a b k
  | a :: b :: c :: l, k => .par ns a (parOf [] (b :: c :: l) .nil) k

def problem (code : String) (n : Name) (l : List Name := []) : List Problem := [⟨code, n, l⟩]

mutual
/-- `inner` reads the flow of a type, given the names on the way to the step that uses it. -/
def readSteps (Γ : Catalog) (inner : Name → List Name → Option (Flow × Core)) (pre : List Name) : Steps → Core
  | .nil => ⟨.nil, [], []⟩
  | .use n T Rs Ps k =>
    let t := readSteps Γ inner pre k
    match Γ.command T with
    | some c => ⟨.step n c.requires c.provides Rs Ps t.body, t.picks, t.problems⟩
    | none =>
      match Γ.flow T with
      | none => ⟨.par [n] .nil .nil t.body, t.picks, problem "unknown-component" n [T] ++ t.problems⟩
      | some _ =>
        let stated := if (Rs ++ Ps).isEmpty then [] else problem "stated-twice" n (Rs ++ Ps)
        match inner T (pre ++ [n]) with
        | none => ⟨.par [n] .nil .nil t.body, t.picks, stated ++ problem "flow-contains-itself" n [T] ++ t.problems⟩
        | some (f, i) =>
          ⟨.flow n f.requires f.provides f.conditions i.body t.body, i.picks ++ t.picks,
            stated ++ (if i.problems.isEmpty then [] else problem "nested-invalid" n) ++ t.problems⟩
  | .integrate n w Rs Ps k =>
    let t := readSteps Γ inner pre k
    match w with
    | .last => ⟨.step n [] [] Rs Ps t.body, (pre ++ [n], .last) :: t.picks, one n Rs ++ t.problems⟩
    | .all => ⟨.step n [] [] Rs Ps t.body, (pre ++ [n], .all) :: t.picks, one n Rs ++ t.problems⟩
    | .command T =>
      match Γ.command T with
      | none => ⟨.step n [] [] Rs Ps t.body, t.picks, problem "unknown-component" n [T] ++ t.problems⟩
      | some c => ⟨.step n c.requires c.provides Rs Ps t.body, t.picks,
          (if (c.requires ++ Rs).isEmpty then problem "bad-config" n else []) ++ t.problems⟩
  | .loop n K b k =>
    let i := readSteps Γ inner pre b
    let t := readSteps Γ inner pre k
    ⟨.loop n K i.body t.body, i.picks ++ t.picks, i.problems ++ t.problems⟩
  | .parallel n bs k =>
    let i := readAll Γ inner pre bs
    let t := readSteps Γ inner pre k
    ⟨parOf [n] (i.map (·.body)) t.body, i.flatMap (·.picks) ++ t.picks, i.flatMap (·.problems) ++ t.problems⟩
where
  /-- slick's own integrators require one name. -/
  one (n : Name) (Rs : List Name) : List Problem := if Rs.length == 1 then [] else problem "bad-config" n Rs
def readAll (Γ : Catalog) (inner : Name → List Name → Option (Flow × Core)) (pre : List Name) : Branches → List Core
  | .nil => []
  | .more b bs => readSteps Γ inner pre b :: readAll Γ inner pre bs
end

/-- The flow of the type `T`, read inside the flows of the types `inside`; nothing if it is one of them. -/
def readFlow (Γ : Catalog) : Nat → List Name → Name → List Name → Option (Flow × Core)
  | 0, _, _, _ => none
  | d + 1, inside, T, pre =>
    if inside.contains T then none else
      (Γ.flow T).map fun f => (f, readSteps Γ (readFlow Γ d (T :: inside)) pre f.steps)

/-- **What a flow means.** No flow is inside more flows than there are. -/
def read (Γ : Catalog) (f : Flow) : Core := readSteps Γ (readFlow Γ Γ.flows.length []) [] f.steps

/-- **The check**, as a program: what kept the flow from being read, then what is wrong with what it means. -/
def accepts (Γ : Catalog) (f : Flow) : List Problem :=
  (read Γ f).problems ++ check f.requires f.provides f.conditions (read Γ f).body

/-- Which integrator slick ends for a step, if any. -/
def Core.pick (c : Core) (s : Sid) : Option Pick := c.picks.lookup (s.map (·.1))

/-! ## Helpers -/

end Slick
