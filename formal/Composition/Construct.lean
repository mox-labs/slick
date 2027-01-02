import Composition.Run
/-!
# The construct: a board made of constructs

A board read flat is a list of frames, and every rule reads it so. Kept whole, it is a composite: what
each step wrote, and for each round of a loop and each branch of a parallel a construct of its own.
`flat_grown` says the two are one thing, so what is proved of boards holds of constructs.

A step that integrates is an ordinary step. What is its own is that it is shown the construct: the
frames it was handed, kept apart as they were made (`views_flat`). It answers as any step does, or
chooses among them. slick's own two choices are in `Settle.lean`.
-/
set_option autoImplicit false
namespace Slick
variable {V : Type}

/-- How a step came to add nothing: it was given up, or a name it requires had no frame. -/
inductive Lost where
  | skipped (why : Why)
  | passedOver
deriving Repr, DecidableEq

/-- A construct, as a chain: the last field of each form is what follows. -/
inductive Tree (V : Type) where
  | nil
  /-- What one step added, or one flow used as a step handed back, or a run was given; and `ms`, which steps
  added nothing: that step, or those inside that flow. -/
  | wrote (n : Name) (fs : Board V) (ms : List (Sid × Lost)) (next : Tree V)
  /-- What a flow used as a step was handed, kept as it was made outside. -/
  | given (inner : Tree V) (next : Tree V)
  /-- What the loop `n` made: a chain of parts, a round each. -/
  | rounds (n : Name) (inner : Tree V) (next : Tree V)
  /-- What the parallel `n` made: a chain of parts, a branch each. -/
  | branches (n : Name) (inner : Tree V) (next : Tree V)
  /-- The construct of round or branch `i`, whose steps can add `ps`. Only found inside the two above. -/
  | part (i : Nat) (ps : List Name) (inner : Tree V) (next : Tree V)
deriving Repr

def Tree.flat : Tree V → Board V
  | .nil => []
  | .wrote _ fs _ k => fs ++ k.flat
  | .given t k => t.flat ++ k.flat
  | .rounds _ t k => t.flat ++ k.flat
  | .branches _ t k => t.flat ++ k.flat
  | .part _ _ t k => t.flat ++ k.flat

def Tree.append : Tree V → Tree V → Tree V
  | .nil, u => u
  | .wrote n fs ms k, u => .wrote n fs ms (k.append u)
  | .given t k, u => .given t (k.append u)
  | .rounds n t k, u => .rounds n t (k.append u)
  | .branches n t k, u => .branches n t (k.append u)
  | .part i ps t k, u => .part i ps t (k.append u)

/-- Only the frames of the names `R`, kept apart as they were. The steps that added nothing stay, and so does each
round and branch whose steps can add one of the names, or that holds a frame of one; any other is left without
content. -/
def Tree.prune (R : List Name) : Tree V → Tree V
  | .nil => .nil
  | .wrote n fs ms k => .wrote n (restrict R fs) ms (k.prune R)
  | .given t k => .given (t.prune R) (k.prune R)
  | .rounds n t k => .rounds n (t.prune R) (k.prune R)
  | .branches n t k => .branches n (t.prune R) (k.prune R)
  | .part i ps t k =>
    let u := t.prune R
    .part i ps (if ps.any R.contains || ! u.flat.isEmpty then u else .nil) (k.prune R)

theorem flat_append (t u : Tree V) : (t.append u).flat = t.flat ++ u.flat := by
  induction t <;> simp_all [Tree.append, Tree.flat]

theorem flat_prune (R : List Name) (t : Tree V) : (t.prune R).flat = restrict R t.flat := by
  induction t with
  | part i ps t k iht ihk =>
    have e : (if ps.any R.contains || ! (t.prune R).flat.isEmpty then t.prune R else .nil).flat =
        (t.prune R).flat := by
      split
      · rfl
      · rename_i h
        simp only [Bool.or_eq_true, not_or, Bool.not_eq_true', Bool.not_eq_false] at h
        rw [List.isEmpty_iff.mp h.2]; rfl
    simp only [Tree.prune, Tree.flat]
    rw [e, iht, ihk]
    simp [restrict]
  | _ => simp_all [Tree.prune, Tree.flat, restrict]

/-! ## The construct a run leaves -/

def roundTrees (ps : List Name) (f : Nat → Board V → Out V) (g : Nat → Board V → Tree V) :
    Nat → Nat → Board V → Tree V
  | 0, _, _ => .nil
  | k + 1, j, C =>
    .part j ps (g j C) (if (f j C).done then roundTrees ps f g k (j + 1) (C ++ (f j C).adds) else .nil)

/-- The steps among `ss` that added nothing: those given up, as they are written, and then those passed over. -/
def lostOf (E : Ended V) (ss : List Site) (missed : List Sid) : List (Sid × Lost) :=
  ss.filterMap (fun s => match E s.id with
    | some (.skip w) => some (s.id, .skipped w)
    | _ => none) ++ missed.map (·, .passedOver)

/-- What a body has added to the board `C`, kept as it was made. -/
def grown (E : Ended V) : Body → Sid → List Nat → Board V → Tree V
  | .nil, _, _, _ => .nil
  | .step n Rc Pc Rs Ps k, pre, rs, C =>
    let o := stepOut E (pre ++ [(n, rs)]) n Rc Pc Rs Ps C
    .wrote n o.adds (lostOf E [⟨pre ++ [(n, rs)], Pc, Ps⟩] o.missed)
      (if o.done then grown E k pre rs (C ++ o.adds) else .nil)
  | .flow n R P _ B k, pre, rs, C =>
    let o := flowOut (pre ++ [(n, rs)]) n R P (walk E B (pre ++ [(n, rs)]) []) C
    .wrote n o.adds (lostOf E (sites B (pre ++ [(n, rs)]) []) o.missed)
      (if o.done then grown E k pre rs (C ++ o.adds) else .nil)
  | .loop n K B k, pre, rs, C =>
    let o := rounds (fun j => walk E B pre (rs ++ [j])) K 1 C
    .rounds n (roundTrees (out B) (fun j => walk E B pre (rs ++ [j])) (fun j => grown E B pre (rs ++ [j])) K 1 C)
      (if o.done then grown E k pre rs (C ++ o.adds) else .nil)
  | .par ns l r k, pre, rs, C =>
    let o := parOut (walk E l pre rs C) (walk E r pre rs C)
    if o.done then
      .branches (ns.headD "") (.part 1 (out l) (grown E l pre rs C) (.part 2 (out r) (grown E r pre rs C) .nil))
        (grown E k pre rs (C ++ o.adds))
    else .nil

theorem andThen_adds (a : Out V) (f : Board V → Out V) :
    (a.andThen f).adds = a.adds ++ if a.done then (f a.adds).adds else [] := by
  unfold Out.andThen; cases a.done <;> simp

theorem flat_ite (b : Bool) (t : Tree V) :
    (if b then t else .nil : Tree V).flat = if b then t.flat else [] := by cases b <;> rfl

theorem roundTrees_flat {ps : List Name} {f : Nat → Board V → Out V} {g : Nat → Board V → Tree V}
    (h : ∀ j C, (g j C).flat = (f j C).adds) :
    ∀ (k j : Nat) (C : Board V), (roundTrees ps f g k j C).flat = (rounds f k j C).adds
  | 0, _, _ => rfl
  | k + 1, j, C => by
    simp only [roundTrees, rounds, Tree.flat, andThen_adds, flat_ite, h, roundTrees_flat h k]

/-- **One board, two readings.** The construct read flat is the board of the run. -/
theorem flat_grown (E : Ended V) (B : Body) : ∀ (pre : Sid) (rs : List Nat) (C : Board V),
    (grown E B pre rs C).flat = (walk E B pre rs C).adds := by
  induction B with
  | nil => intros; rfl
  | step n Rc Pc Rs Ps k ih => intros; simp only [grown, walk, Tree.flat, andThen_adds, flat_ite, ih]
  | flow n R P I B k _ ih => intros; simp only [grown, walk, Tree.flat, andThen_adds, flat_ite, ih]
  | loop n K B k ihB ih =>
    intros
    simp only [grown, walk, Tree.flat, andThen_adds, flat_ite, ih, roundTrees_flat (fun _ _ => ihB ..)]
  | par ns l r k ihl ihr ih =>
    intro pre rs C
    simp only [grown, walk, andThen_adds, flat_ite, Tree.flat, ihl, ihr, ih]
    unfold parOut; split <;> simp

/-! ## What a due step is shown -/

def roundViews (n : Name) (ps : List Name) (f : Nat → Board V → Out V) (g : Nat → Board V → Tree V)
    (v : Nat → Tree V → List (Sid × Tree V)) (T : Tree V) : Nat → Nat → Tree V → List (Sid × Tree V)
  | 0, _, _ => []
  | k + 1, j, made =>
    let now := T.append (.rounds n made .nil)
    if (f j now.flat).done then roundViews n ps f g v T k (j + 1) (made.append (.part j ps (g j now.flat) .nil))
    else v j now

/-- Each due step with the construct it is shown. `T` is the construct so far. -/
def views (E : Ended V) : Body → Sid → List Nat → Tree V → List (Sid × Tree V)
  | .nil, _, _, _ => []
  | .step n Rc Pc Rs Ps k, pre, rs, T =>
    let o := stepOut E (pre ++ [(n, rs)]) n Rc Pc Rs Ps T.flat
    if o.done then
      views E k pre rs (T.append (.wrote n o.adds (lostOf E [⟨pre ++ [(n, rs)], Pc, Ps⟩] o.missed) .nil))
    else [(pre ++ [(n, rs)], T.prune (Rc ++ Rs))]
  | .flow n R P _ B k, pre, rs, T =>
    let id := pre ++ [(n, rs)]
    let o := flowOut id n R P (walk E B id []) T.flat
    if o.done then
      views E k pre rs (T.append (.wrote n o.adds (lostOf E (sites B id []) o.missed) .nil))
    else views E B id [] (.given (T.prune R) .nil)
  | .loop n K B k, pre, rs, T =>
    let f := fun j => walk E B pre (rs ++ [j])
    let g := fun j => grown E B pre (rs ++ [j])
    if (rounds f K 1 T.flat).done then
      views E k pre rs (T.append (.rounds n (roundTrees (out B) f g K 1 T.flat) .nil))
    else roundViews n (out B) f g (fun j => views E B pre (rs ++ [j])) T K 1 .nil
  | .par ns l r k, pre, rs, T =>
    if (parOut (walk E l pre rs T.flat) (walk E r pre rs T.flat)).done then
      views E k pre rs (T.append (.branches (ns.headD "")
        (.part 1 (out l) (grown E l pre rs T.flat) (.part 2 (out r) (grown E r pre rs T.flat) .nil)) .nil))
    else views E l pre rs T ++ views E r pre rs T

def shown (l : List (Sid × Tree V)) : List (Sid × Board V) := l.map (fun p => (p.1, p.2.flat))
def Out.handing (o : Out V) : List (Sid × Board V) := o.due.map (fun d => (d.id, d.handed))

theorem andThen_handing {a : Out V} (ha : a.Good) (f : Board V → Out V) :
    (a.andThen f).handing = if a.done then (f a.adds).handing else a.handing := by
  unfold Out.Good at ha
  unfold Out.andThen Out.handing
  cases hd : a.done
  · simp
  · have : a.due = [] := by rw [hd] at ha; exact List.isEmpty_iff.mp ha.symm
    simp [this]

theorem done_handing {a : Out V} (ha : a.Good) (hd : a.done = true) : a.handing = [] := by
  unfold Out.Good at ha; rw [hd] at ha
  simp [Out.handing, List.isEmpty_iff.mp ha.symm]

/-- **What is shown is what is handed.** Every due step is shown the very frames the rules hand it, in
the same order, kept apart as they were made. -/
theorem views_flat (E : Ended V) (B : Body) : ∀ (pre : Sid) (rs : List Nat) (T : Tree V),
    shown (views E B pre rs T) = (walk E B pre rs T.flat).handing := by
  induction B with
  | nil => intros; rfl
  | step n Rc Pc Rs Ps k ih =>
    intro pre rs T
    simp only [views, walk, andThen_handing (stepOut_good ..)]
    split
    · rw [ih]; simp [flat_append, Tree.flat]
    · rename_i hd
      unfold stepOut at hd ⊢
      split at hd
      · rename_i hr
        cases he : E (pre ++ [(n, rs)]) with
        | some a => simp [he] at hd
        | none => simp [hr, shown, Out.handing, flat_prune]
      · simp at hd
  | flow n R P I B k ihB ih =>
    intro pre rs T
    simp only [views, walk, andThen_handing (flowOut_good _ _ _ _ _ (fun _ => walk_good ..))]
    split
    · rw [ih]; simp [flat_append, Tree.flat]
    · rename_i hd
      rw [ihB, show (Tree.given (T.prune R) .nil).flat = restrict R T.flat by simp [Tree.flat, flat_prune]]
      unfold flowOut at hd ⊢
      split at hd
      · rename_i hr
        dsimp only at hd
        split at hd
        · simp at hd
        · rename_i hi; simp [hr, hi, Out.handing]
      · simp at hd
  | loop n K B k ihB ih =>
    intro pre rs T
    simp only [views, walk, andThen_handing (rounds_good (fun _ _ => walk_good ..) _ _ _)]
    split
    · rw [ih, flat_append]; simp [Tree.flat, roundTrees_flat (fun _ _ => flat_grown ..)]
    · rename_i hd
      clear hd ih
      have go : ∀ (m j : Nat) (made : Tree V),
          shown (roundViews n (out B) (fun j => walk E B pre (rs ++ [j])) (fun j => grown E B pre (rs ++ [j]))
            (fun j => views E B pre (rs ++ [j])) T m j made) =
          (rounds (fun j => walk E B pre (rs ++ [j])) m j (T.flat ++ made.flat)).handing := by
        intro m
        induction m with
        | zero => intros; rfl
        | succ m im =>
          intro j made
          have e : (T.append (.rounds n made .nil)).flat = T.flat ++ made.flat := by
            simp [flat_append, Tree.flat]
          simp only [roundViews, rounds, andThen_handing (walk_good ..), e]
          split
          · rw [im]; simp [flat_append, Tree.flat, flat_grown]
          · rw [ihB, e]
      simpa [Tree.flat] using go K 1 .nil
  | par ns l r k ihl ihr ih =>
    intro pre rs T
    simp only [views, walk, andThen_handing (parOut_good (walk_good ..) (walk_good ..))]
    split
    · rename_i hd
      rw [ih]
      unfold parOut at hd ⊢
      split at hd
      · rename_i hx; simp [hx, flat_append, Tree.flat, flat_grown]
      · simp at hd
    · rename_i hd
      have e : ∀ a b : List (Sid × Tree V), shown (a ++ b) = shown a ++ shown b := by
        intros; simp [shown]
      rw [e, ihl, ihr]
      unfold parOut at hd ⊢
      split at hd
      · simp at hd
      · rename_i hx; simp [hx, Out.handing]

end Slick
