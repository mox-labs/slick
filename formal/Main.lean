import Composition
import Coordination
import Lean.Data.Json
/-!
The semantics as a program: a JSON object per input line, one per output line. Values are strings, and each one
put in is an item of its own, so two that read alike are two.
A refused call is answered with its code and changes nothing.

  {"do":"check","flow":F}
  {"do":"run","flow":F,"given":[[name,value]],"calls":[C]}

F = {R,P,I,B}. B is a list of
  {"k":"step","n","R","P","Rs","Ps","pick"?} | {"k":"flow","n","R","P","I","B"} |
  {"k":"loop","n","K","B"} | {"k":"par","n","Bs"}
C = ["next"] | ["next",id] | ["complete",id,attempt,[[name,value]]] | ["retry",id,attempt]
  | ["skip",id,attempt,"failed"|"unanswered"|"stopped"]
  | ["choose",id,attempt,[place]]
A step with "pick" ("last" or "all") is slick's own integrator: it is chosen for as soon as it is due.

With a "catalog", "check" and "run" take a flow as it is written (`Language.lean`), and it is read first:

  {"commands":{T:{R,P}},"flows":{T:F}}
  {"k":"use","n","T","Rs","Ps"} | {"k":"integrate","n","with","Rs","Ps"} | {"k":"loop","n","K","B"} |
  {"k":"parallel","n","Bs"}            "with" is "last", "all" or {"command":T}

  {"do":"live","flows":[{"name",...F}],"turns":[T]}
T = ["post",author,name,value,[place]] | ["start",flow,place] | ["inside",flow,place,C] | ["publish",flow,place]
  | ["rest",{step:"fail"?}] | ["own"]
"own" is what slick does without being asked: it ends its own integrators and puts out what there is. "rest" is a host: it takes the flows' own turns until none is left, and answers each step with its data's names
as values. A step named in its object is skipped. A flow is given by its place in the list. With a "catalog",
"live" takes flows as they are written too.
-/
open Lean (Json)
open Slick

/-- A value: where it came from, which makes it the one it is, and what it says. -/
structure Item where
  origin : String
  text : String
deriving DecidableEq

def names? (j : Json) (k : String) : List String := (j.getObjValAs? (List String) k).toOption.getD []

def tail (l : List Body) (k : Body) (ns : List Name) : Body :=
  match l with
  | [] => .par ns .nil .nil k
  | [b] => .par ns b .nil k
  | [a, b] => .par ns a b k
  | a :: rest => .par ns a (tail rest .nil []) k

partial def body (l : List Json) : Except String Body := do
  match l with
  | [] => return .nil
  | j :: l =>
    let k ← body l
    let n ← j.getObjValAs? String "n"
    -- An id is written with these, so a name with one would make two steps look alike.
    if n.any (fun c => c == '/' || c == '#') then throw s!"bad name {n}"
    let arr (j : Json) : Except String (List Json) := do return (← j.getArr?).toList
    match ← j.getObjValAs? String "k" with
    | "step" => return .step n (names? j "R") (names? j "P") (names? j "Rs") (names? j "Ps") k
    | "flow" =>
      return .flow n (names? j "R") (names? j "P") (names? j "I") (← body (← arr (← j.getObjVal? "B"))) k
    | "loop" => return .loop n (← j.getObjValAs? Nat "K") (← body (← arr (← j.getObjVal? "B"))) k
    | "par" =>
      let bs ← (← arr (← j.getObjVal? "Bs")).mapM (fun b => do body (← arr b))
      return tail bs k [n]
    | o => throw s!"unknown kind {o}"

def bodyOf (j : Json) : Except String Body := do body (← (← j.getObjVal? "B").getArr?).toList

def sidS (s : Sid) : String :=
  "/".intercalate (s.map fun (n, rs) => n ++ String.join (rs.map fun j => s!"#r{j}"))
def strs (l : List String) : Json := .arr (l.map .str).toArray
def opt : Option Item → Json | some v => .str v.text | none => .null
def frameJ (f : Frame Item) : Json := .arr #[.str f.name, .str f.writer, opt f.val]
def boardJ (C : Board Item) : Json := .arr (C.map frameJ).toArray
def probJ (p : Problem) : Json := .arr #[.str p.code, .str p.step, strs p.names]
/-- `origin` names the call or turn, so that what is put in by it is new. -/
def written (origin : String) (j : Json) : Except String (List (Name × Option Item)) := do
  (← j.getArr?).toList.zipIdx.mapM fun (w, i) => do
    return (← (← w.getArrVal? 0).getStr?, (← w.getArrVal? 1).getStr?.toOption.map (⟨s!"{origin}.{i}", ·⟩))

def whyOf : String → Except String Why
  | "failed" => .ok .failed
  | "unanswered" => .ok .unanswered
  | "stopped" => .ok .stopped
  | o => .error s!"unknown reason {o}"
def whyS : Why → String | .failed => "failed" | .unanswered => "unanswered" | .stopped => "stopped"

def callOf (origin : String) (B : Body) (C : Board Item) (σ : State Item) (j : Json) : Except String (Call Item) := do
  let kind ← (← j.getArrVal? 0).getStr?
  if kind == "next" then
    match j.getArrVal? 1 with
    | .error _ => match first B C σ with
      | some d => return .next d.id
      | none => throw "nothing-due"
    | .ok i =>
      let i ← i.getStr?
      match (dueNow B C σ).find? (fun d => sidS d.id == i) with
      | some d => return .next d.id
      | none => throw "not-due"
  let i ← (← j.getArrVal? 1).getStr?
  let n ← (← j.getArrVal? 2).getNat?
  -- An id the host has names a due step; any other is refused as not handed out.
  let s := ((dueNow B C σ).find? (fun d => sidS d.id == i)).map (·.id) |>.getD []
  match kind with
  | "complete" => return .complete s n (← written origin (← j.getArrVal? 3))
  | "retry" => return .retry s n
  | "skip" => return .skip s n (← match j.getArrVal? 3 with | .ok w => w.getStr? >>= whyOf | _ => .ok .failed)
  | "choose" => return .choose s n (← (← (← j.getArrVal? 3).getArr?).toList.mapM (·.getNat?))
  | o => throw s!"unknown call {o}"

/-- slick's own integrators in a flow: where each is, by the names on the way to it, and which it is. -/
partial def picks (pre : List Name) (j : Json) : List (List Name × Pick) :=
  match j with
  | .arr l => l.toList.flatMap (picks pre)
  | .obj _ =>
    let n := (j.getObjValAs? String "n").toOption.getD ""
    let here := match (j.getObjValAs? String "pick").toOption with
      | some "last" => [(pre ++ [n], Pick.last)]
      | some "all" => [(pre ++ [n], Pick.all)]
      | _ => []
    let pre := if (j.getObjValAs? String "k").toOption == some "flow" then pre ++ [n] else pre
    here ++ ["B", "Bs"].flatMap (fun k => ((j.getObjVal? k).toOption.map (picks pre)).getD [])
  | _ => []

def pickOf (ps : List (List Name × Pick)) (s : Sid) : Option Pick :=
  (ps.find? (·.1 == s.map (·.1))).map (·.2)

def lostJ (m : Sid × Lost) : Json :=
  .arr #[.str (sidS m.1), .str (match m.2 with | .skipped w => whyS w | .passedOver => "passed-over")]

/-- A construct as a row for each step that added something, `[step, 0, frames]`; for each round or branch,
`[step, index, rows]`, empty or not; and for what a flow was handed, `["", null, rows]`. A step or flow with steps
that added nothing has them as a fourth part, `[id, why]`. The branches of a parallel, a chain of pairs in the
model, are numbered in one row. A round or branch without steps, or whose steps cannot add what is wanted, is left
out, and the others keep their numbers. -/
partial def treeJ : Tree Item → List Json
  | .nil => []
  | .wrote n fs ms k => (if fs.isEmpty && ms.isEmpty then [] else
      [.arr (#[.str n, .num 0, boardJ fs] ++ if ms.isEmpty then #[] else #[.arr (ms.map lostJ).toArray])]) ++ treeJ k
  | .given t k => (if (treeJ t).isEmpty then [] else [.arr #[.str "", .null, .arr (treeJ t).toArray]]) ++ treeJ k
  | .rounds n t k => t.parts.flatMap (fun (i, _, u) => row n i u) ++ treeJ k
  | .branches n t k => branches n 1 t ++ treeJ k
  | .part i _ t k => row "" i t ++ treeJ k
where
  row (n : Name) (i : Nat) : Tree Item → List Json
    | .nil => []
    | t => [.arr #[.str n, .num (i : Nat), .arr (treeJ t).toArray]]
  branches (n : Name) (i : Nat) : Tree Item → List Json
    | .part _ _ a (.part _ _ (.branches "" t .nil) .nil) => row n i a ++ branches n (i + 1) t
    | .part _ _ a (.part _ _ b .nil) => row n i a ++ row n (i + 1) b
    | _ => []

def stateJ (B : Body) (C : Board Item) (σ : State Item) : List (String × Json) :=
  let o := walk σ.ended B [] [] C
  let vs := views σ.ended B [] [] (.wrote "" C [] .nil)
  [("adds", boardJ o.adds), ("construct", .arr (treeJ (.wrote "" C [] (grown σ.ended B [] [] C))).toArray),
   ("done", .bool o.done), ("missed", strs (o.missed.map sidS)),
   ("due", .arr ((o.due.zip vs).map fun (d, v) => Json.mkObj [("id", .str (sidS d.id)), ("handed", boardJ (once d.handed)),
      ("shown", .arr (treeJ v.2).toArray),
      ("held", .bool (σ.held d.id)), ("attempt", .num (σ.attempt d.id))]).toArray)]

/-- A place among the frames handed for each frame chosen, no place twice. -/
def placesOf (H : Board Item) (Q : Board Item) : List Nat :=
  Q.foldl (fun used g => used ++ ((H.zipIdx.find? fun (f, i) =>
    f.name == g.name && f.val == g.val && ! used.contains i).map (·.2)).toList) []

/-- A host that plays everything out: it ends slick's own integrators by `own`, and any other step with a made-up
answer. Unless `all`, it does only what slick does without being asked. -/
partial def rest (origin : String) (all : Bool) (own : List (Sid → Option Pick)) (K : List Live) (fails : List String) (w : World Item) (fuel : Nat) : World Item × Nat :=
  if fuel == 0 then (w, 0) else
  let passes := (List.range K.length).flatMap fun i => match K[i]? with
    | some u => (work u w.log).filterMap fun g => (w.pass i g).map fun p => (i, u, g, p)
    | none => []
  let acts : List (Do Item) := (if all then (waiting K w).map (fun (i, g) => .start i g) else []) ++ passes.flatMap fun (i, u, g, p) =>
    .publish i g :: ((outcome u w.log g p.run).due.filter fun d => all || ((own[i]?).bind (· d.id)).isSome).map fun d => .inside i g <|
      if ! p.run.held d.id then .next d.id else
      if let (some q, some (_, T)) := ((own[i]?).bind (· d.id),
          (views p.run.ended u.body [] [] (.wrote "" (board w.log g) [] .nil)).find? (·.1 == d.id)) then
        .choose d.id (p.run.attempt d.id) (placesOf (once d.handed) (q.of T)) else
      if fails.contains (sidS d.id) then .skip d.id (p.run.attempt d.id) .failed else
      .complete d.id (p.run.attempt d.id)
        (d.Pc.map fun t => (t, some ⟨s!"{origin}.{fuel}.{t}",
          t ++ "<" ++ ",".intercalate ((once d.handed).filterMap (·.val.map (·.text))) ++ ">"⟩))
  match acts.findSome? (fun a => (turn K w a).toOption) with
  | some (x, _) => rest origin all own K fails x (fuel - 1)
  | none => (w, fuel)

def nums (l : List Nat) : Json := .arr (l.map fun a => .num (a : Nat)).toArray

def liveJ (K : List Live) (w : World Item) : Json := Json.mkObj
  [("channel", .arr (w.log.map fun e => .arr #[.str e.author, .str e.name, opt e.val,
      .arr (e.about.map fun a => .num (a : Nat)).toArray]).toArray),
   ("waiting", .arr ((waiting K w).map fun (i, g) => .arr #[.num (i : Nat), nums g]).toArray),
   ("ends", .arr (w.ends.map fun e => .arr #[.str e.flow, nums e.given, .str (sidS e.step), .str (match e.ans with
      | .wrote _ => "wrote" | .chose _ => "chose" | .skip w => s!"skipped: {whyS w}")]).toArray)]

def liveTurn (origin : String) (own : List (Sid → Option Pick)) (K : List Live) (w : World Item) (j : Json) : Except String (World Item) := do
  let kind ← (← j.getArrVal? 0).getStr?
  if kind == "own" then return (rest origin false own K [] w 100000).1
  if kind == "rest" then
    let fails := match j.getArrVal? 1 with
      | .ok o => (o.getObj?.toOption.map fun m => m.toList.map (·.1)).getD []
      | _ => []
    return (rest origin true own K fails w 100000).1
  if kind == "post" then
    let about ← (← (← j.getArrVal? 4).getArr?).toList.mapM (·.getNat?)
    return (← turn K w (.post ⟨← (← j.getArrVal? 1).getStr?, ← (← j.getArrVal? 2).getStr?,
      (← j.getArrVal? 3).getStr?.toOption.map (⟨origin, ·⟩), about⟩)).1
  let i ← (← j.getArrVal? 1).getNat?
  let g ← (← (← j.getArrVal? 2).getArr?).toList.mapM (·.getNat?)
  match kind with
  | "start" => return (← turn K w (.start i g)).1
  | "publish" => return (← turn K w (.publish i g)).1
  | "inside" =>
    match K[i]?, w.pass i g with
    | some u, some p =>
      let C := board w.log g
      return (← turn K w (.inside i g (← callOf origin u.body C p.run (← j.getArrVal? 3)))).1
    | _, _ => throw "no-pass"
  | o => throw s!"unknown turn {o}"

mutual
partial def stepsOf (l : List Json) : Except String Steps := do
  match l with
  | [] => return .nil
  | j :: l =>
    let k ← stepsOf l
    let n ← j.getObjValAs? String "n"
    if n.any (fun c => c == '/' || c == '#') then throw s!"bad name {n}"
    match ← j.getObjValAs? String "k" with
    | "use" => return .use n (← j.getObjValAs? String "T") (names? j "Rs") (names? j "Ps") k
    | "integrate" =>
      let w ← match ← j.getObjVal? "with" with
        | .str "last" => pure With.last
        | .str "all" => pure With.all
        | w => With.command <$> w.getObjValAs? String "command"
      return .integrate n w (names? j "Rs") (names? j "Ps") k
    | "loop" => return .loop n (← j.getObjValAs? Nat "K") (← stepsOf (← (← j.getObjVal? "B").getArr?).toList) k
    | "parallel" => return .parallel n (← branchesOf (← (← j.getObjVal? "Bs").getArr?).toList) k
    | o => throw s!"unknown kind {o}"
partial def branchesOf (l : List Json) : Except String Branches := do
  match l with
  | [] => return .nil
  | b :: l => return .more (← stepsOf (← b.getArr?).toList) (← branchesOf l)
end

def flowOf (j : Json) : Except String Flow := do
  return ⟨names? j "R", names? j "P", names? j "I", ← stepsOf (← (← j.getObjVal? "B").getArr?).toList⟩

def catalogOf (j : Json) : Except String Catalog := do
  let part (k : String) := ((j.getObjVal? k).toOption.bind (·.getObj?.toOption)).elim [] (·.toList)
  return ⟨(part "commands").map fun (T, c) => (T, ⟨names? c "R", names? c "P"⟩),
    ← (part "flows").mapM fun (T, f) => return (T, ← flowOf f)⟩

/-- The body a question is about, which integrators in it are slick's, and what the check says. -/
def given (j : Json) : Except String (Body × (Sid → Option Pick) × List Problem) := do
  let f ← j.getObjVal? "flow"
  match j.getObjVal? "catalog" with
  | .ok c =>
    let (Γ, f) := (← catalogOf c, ← flowOf f)
    return ((read Γ f).body, (read Γ f).pick, accepts Γ f)
  | .error _ =>
    let B ← bodyOf f
    return (B, pickOf (picks [] (← f.getObjVal? "B")), Slick.check (names? f "R") (names? f "P") (names? f "I") B)

partial def answer (j : Json) : Except String Json := do
  match ← j.getObjValAs? String "do" with
  | "check" =>
    let (_, _, ps) ← given j
    return Json.mkObj [("problems", .arr (ps.map probJ).toArray)]
  | "run" =>
    let f ← j.getObjVal? "flow"
    let (B, pick, _) ← given j
    let C : Board Item := (← written "given" (← j.getObjVal? "given")).map fun w => ⟨w.1, "", w.2⟩
    let R := names? f "R"
    if ! R.all (names C).contains then throw "missing-input"
    if ! (names C).all R.contains then throw "unexpected-input"
    let own := settle pick B C
    let mut σ : State Item := own .start
    let mut out : Array Json := #[Json.mkObj (stateJ B C σ)]
    for (c, n) in (← (← j.getObjVal? "calls").getArr?).zipIdx do
      match callOf s!"{n}" B C σ c >>= fun a => move B C σ a with
      | .ok τ => σ := own τ; out := out.push (Json.mkObj (("ok", .bool true) :: stateJ B C σ))
      | .error e => out := out.push (Json.mkObj (("refused", .str e) :: stateJ B C σ))
    return Json.mkObj [("given", boardJ C), ("states", .arr out)]
  | "live" =>
    let fs ← (← (← j.getObjVal? "flows").getArr?).toList.mapM fun f => do
      let (B, pick, _) ← given (j.setObjVal! "flow" f)
      return ((⟨← f.getObjValAs? String "name", names? f "R", names? f "P", names? f "I", B⟩ : Live), pick)
    let (K, own) := (fs.map (·.1), fs.map (·.2))
    let mut w : World Item := .start
    let mut out : Array Json := #[]
    for (t, n) in (← (← j.getObjVal? "turns").getArr?).zipIdx do
      match liveTurn s!"{n}" own K w t with
      | .ok x => w := x; out := out.push (liveJ K w)
      | .error e => out := out.push (Json.mkObj [("refused", .str e)])
    return Json.mkObj [("problems", .arr ((openProbs K).map probJ).toArray),
      ("onward", .bool (onward K)), ("hints", .arr ((orderHints K).map probJ).toArray), ("states", .arr out)]
  | o => throw s!"unknown {o}"

def main : IO Unit := do
  let stdin ← IO.getStdin
  let stdout ← IO.getStdout
  repeat
    let line ← stdin.getLine
    if line.isEmpty then break
    if line.all Char.isWhitespace then continue
    match Json.parse line >>= answer with
    | .ok r => stdout.putStrLn r.compress
    | .error e => stdout.putStrLn (Json.mkObj [("error", .str e)]).compress
    stdout.flush
