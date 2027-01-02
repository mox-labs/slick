import Composition.Construct
import Composition.Once
/-!
# Integrating by slick's own hand

A step that integrates may leave the choice to slick: `all` takes every item it is shown, `last` takes
what was made last, and both take an item once however often it is there (`Once.lean`). Of a loop that is what the last round made that made any of it, never filled up from a round before.
Of a parallel it is what each branch made last, since no branch is the last. slick ends such a step
itself as soon as it is due, by the same two moves any host would make.
-/
set_option autoImplicit false
namespace Slick
variable {V : Type}

inductive Pick where
  | last
  | all
deriving Repr, DecidableEq

/-- What was made last of the names `R`. `one` says whether, of a chain of parts, only the last that made any
counts. What came before something is taken only for the names that it has not. -/
def Tree.lastOf : Bool → List Name → Tree V → Board V
  | _, _, .nil => []
  | one, R, .wrote _ fs _ k => restrict (R.filter fun t => ! (names k.flat).contains t) fs ++ k.lastOf one R
  | one, R, .given t k =>
    t.lastOf true (R.filter fun t => ! (names k.flat).contains t) ++ k.lastOf one R
  | one, R, .rounds _ t k =>
    t.lastOf true (R.filter fun t => ! (names k.flat).contains t) ++ k.lastOf one R
  | one, R, .branches _ t k =>
    t.lastOf false (R.filter fun t => ! (names k.flat).contains t) ++ k.lastOf one R
  | one, R, .part _ _ t k =>
    if one then (if (restrict R k.flat).isEmpty then t.lastOf true R else k.lastOf one R)
    else t.lastOf true R ++ k.lastOf one R

def Tree.last (T : Tree V) : Board V := T.lastOf true (names T.flat)

def Pick.of [DecidableEq V] : Pick → Tree V → Board V
  | .last, T => once T.last
  | .all, T => once T.flat

/-- The parts of a chain of parts. -/
def Tree.parts : Tree V → List (Nat × List Name × Tree V)
  | .part i ps t k => (i, ps, t) :: k.parts
  | _ => []

private theorem restrict_append (R : List Name) (A B : Board V) :
    restrict R (A ++ B) = restrict R A ++ restrict R B := by
  simp [restrict]

private theorem sublist_append_r {α : Type} (l₁ l₂ : List α) : l₂.Sublist (l₁ ++ l₂) := by
  have h1 : ([] : List α).Sublist l₁ := by simp
  have h2 : l₂.Sublist l₂ := by simp
  simpa using h1.append h2

private theorem sublist_mem {α : Type} {l₁ l₂ : List α} (h : l₁.Sublist l₂) :
    ∀ {x : α}, x ∈ l₁ → x ∈ l₂ := by
  induction h with
  | slnil => intro x hx; exact hx
  | cons _ _ ih => intro x hx; exact List.mem_cons_of_mem _ (ih hx)
  | cons_cons _ _ ih =>
    intro x hx
    rcases List.mem_cons.mp hx with rfl | hx
    · exact List.mem_cons_self ..
    · exact List.mem_cons_of_mem _ (ih hx)

private theorem filter_sublist_of_imp {α : Type} {p q : α → Bool} (h : ∀ x, p x = true → q x = true) :
    ∀ l : List α, (l.filter p).Sublist (l.filter q)
  | [] => by simp
  | a :: l => by
    cases hp : p a with
    | true =>
      have hq : q a = true := h a hp
      simpa [hp, hq] using (show [a].Sublist [a] by simp).append (filter_sublist_of_imp h l)
    | false =>
      cases hq : q a with
      | true =>
        simpa [hp, hq] using (show ([] : List α).Sublist [a] by simp).append (filter_sublist_of_imp h l)
      | false =>
        simpa [hp, hq] using filter_sublist_of_imp h l

private theorem filter_subset {α : Type} (p : α → Bool) (l : List α) : l.filter p ⊆ l :=
  fun _ h => (List.mem_filter.mp h).1

private theorem restrict_sublist_of_subset {R' R : List Name} (h : R' ⊆ R) (C : Board V) :
    (restrict R' C).Sublist (restrict R C) :=
  filter_sublist_of_imp (fun f hf => by
    simp only [List.contains_iff_mem] at hf ⊢
    exact h hf) C

/-- `last` takes only what is there. -/
theorem last_sublist (one : Bool) (R : List Name) (T : Tree V) :
    (T.lastOf one R).Sublist (restrict R T.flat) := by
  induction T generalizing one R with
  | nil => simp [Tree.lastOf, Tree.flat, restrict]
  | wrote _ fs _ k ih =>
    simp only [Tree.lastOf, Tree.flat, restrict_append]
    have hsub := restrict_sublist_of_subset (filter_subset (fun x => !(names k.flat).contains x) R) fs
    exact hsub.append (ih one R)
  | given t k iht ihk | rounds _ t k iht ihk =>
    simp only [Tree.lastOf, Tree.flat, restrict_append]
    have hsub := restrict_sublist_of_subset (filter_subset (fun x => !(names k.flat).contains x) R) t.flat
    exact ((iht true (R.filter fun x => !(names k.flat).contains x)).trans hsub).append (ihk one R)
  | branches _ t k iht ihk =>
    simp only [Tree.lastOf, Tree.flat, restrict_append]
    have hsub := restrict_sublist_of_subset (filter_subset (fun x => !(names k.flat).contains x) R) t.flat
    exact ((iht false (R.filter fun x => !(names k.flat).contains x)).trans hsub).append (ihk one R)
  | part _ _ t k iht ihk =>
    simp only [Tree.lastOf, Tree.flat, restrict_append]
    cases one with
    | true =>
      simp only [ite_true]
      split
      · exact (iht true R).trans (List.sublist_append_left ..)
      · exact (ihk true R).trans (sublist_append_r ..)
    | false =>
      simp only [Bool.false_eq_true, ite_false]
      exact (iht true R).append (ihk false R)

private theorem isEmpty_append {α : Type} (a b : List α) :
    (a ++ b).isEmpty = (a.isEmpty && b.isEmpty) := by
  cases a <;> rfl

private theorem filter_eq_self {α : Type} {p : α → Bool} :
    ∀ {l : List α}, (∀ x ∈ l, p x = true) → l.filter p = l
  | [], _ => rfl
  | x :: l, h => by
    have hx : p x = true := h x (List.mem_cons_self ..)
    simp [hx, filter_eq_self (fun y hy => h y (List.mem_cons_of_mem x hy))]

private theorem restrict_empty_filter {R : List Name} {C : Board V} (h : (restrict R C).isEmpty = true) :
    (R.filter fun t => !(names C).contains t) = R := by
  apply filter_eq_self
  intro t ht
  have he : restrict R C = [] := List.isEmpty_iff.mp h
  cases hc : (names C).contains t with
  | false => rfl
  | true =>
    have hm : t ∈ names C := List.contains_iff_mem.mp hc
    obtain ⟨f, hf, rfl⟩ := List.mem_map.mp hm
    have hmem : f ∈ restrict R C := List.mem_filter.mpr ⟨hf, List.contains_iff_mem.mpr ht⟩
    rw [he] at hmem
    cases hmem

private theorem isEmpty_filter_and (R : List Name) (A B : Board V) :
    ((restrict (R.filter fun t => !(names B).contains t) A).isEmpty && (restrict R B).isEmpty) =
    ((restrict R A).isEmpty && (restrict R B).isEmpty) := by
  cases h : (restrict R B).isEmpty with
  | false => simp
  | true => rw [restrict_empty_filter h]

/-- It takes something wherever there is something. -/
theorem last_some (one : Bool) (R : List Name) (T : Tree V) :
    (T.lastOf one R).isEmpty = (restrict R T.flat).isEmpty := by
  induction T generalizing one R with
  | nil => rfl
  | wrote _ fs _ k ih =>
    simp only [Tree.lastOf, Tree.flat, restrict_append, isEmpty_append, ih]
    exact isEmpty_filter_and R fs k.flat
  | given t k iht ihk | rounds _ t k iht ihk =>
    simp only [Tree.lastOf, Tree.flat, restrict_append, isEmpty_append, iht, ihk]
    exact isEmpty_filter_and R t.flat k.flat
  | branches _ t k iht ihk =>
    simp only [Tree.lastOf, Tree.flat, restrict_append, isEmpty_append, iht, ihk]
    exact isEmpty_filter_and R t.flat k.flat
  | part _ _ t k iht ihk =>
    simp only [Tree.lastOf, Tree.flat, restrict_append, isEmpty_append]
    cases one with
    | true =>
      simp only [ite_true]
      cases hk : (restrict R k.flat).isEmpty with
      | true => simp [iht]
      | false => simp [ihk, hk]
    | false =>
      simp only [Bool.false_eq_true, ite_false, isEmpty_append, iht, ihk]

private def ofParts (l : List (Nat × List Name × Tree V)) : Tree V :=
  l.foldr (fun p k => .part p.1 p.2.1 p.2.2 k) .nil

private theorem parts_ofParts : ∀ l : List (Nat × List Name × Tree V), (ofParts l).parts = l
  | [] => rfl
  | (i, ps, u) :: l => congrArg ((i, ps, u) :: ·) (parts_ofParts l)

private theorem restrict_ofParts_nil {R : List Name} :
    ∀ {l : List (Nat × List Name × Tree V)}, restrict R (ofParts l).flat = [] →
      ∀ p ∈ l, restrict R p.2.2.flat = []
  | [], _, _, hp => by cases hp
  | (_, _, u) :: l, h, p, hp => by
    change restrict R (u.flat ++ (ofParts l).flat) = [] at h
    rw [restrict_append, List.append_eq_nil_iff] at h
    rcases List.mem_cons.mp hp with rfl | hp
    · exact h.1
    · exact restrict_ofParts_nil h.2 p hp

private theorem lastOf_rounds_nil (n : Name) (R : List Name) (t : Tree V) :
    (Tree.rounds n t .nil).lastOf true R = t.lastOf true R := by
  simp only [Tree.lastOf, Tree.flat, names, List.map_nil, List.append_nil]
  have hf : (R.filter fun x => !([] : List Name).contains x) = R :=
    filter_eq_self (fun _ _ => rfl)
  rw [hf]

private theorem lastOf_branches_nil (n : Name) (R : List Name) (t : Tree V) :
    (Tree.branches n t .nil).lastOf true R = t.lastOf false R := by
  simp only [Tree.lastOf, Tree.flat, names, List.map_nil, List.append_nil]
  have hf : (R.filter fun x => !([] : List Name).contains x) = R :=
    filter_eq_self (fun _ _ => rfl)
  rw [hf]

private theorem lastOf_part_true (R : List Name) (i : Nat) (ps : List Name) (t k : Tree V) :
    (Tree.part i ps t k).lastOf true R =
      if (restrict R k.flat).isEmpty then t.lastOf true R else k.lastOf true R := by
  simp [Tree.lastOf]

private theorem lastOf_part_false (R : List Name) (i : Nat) (ps : List Name) (t k : Tree V) :
    (Tree.part i ps t k).lastOf false R = t.lastOf true R ++ k.lastOf false R := by
  simp [Tree.lastOf]

/-- What a flow was handed is read as it was made, and not as one list. -/
theorem last_given (R : List Name) (t : Tree V) : (Tree.given t .nil).lastOf true R = t.lastOf true R := by
  have e : (R.filter fun t => ! (names (Tree.nil : Tree V).flat).contains t) = R :=
    List.filter_eq_self.mpr (fun _ _ => by simp [Tree.flat, names])
  simp only [Tree.lastOf, e, List.append_nil]

/-- **Rounds are never mixed.** All that `last` takes of a loop was made in one round, and no later round made
anything of those names. -/
theorem last_round {n : Name} {R : List Name} {t : Tree V}
    (ht : ∃ l : List (Nat × List Name × Tree V), t = l.foldr (fun p k => .part p.1 p.2.1 p.2.2 k) .nil)
    (hs : (restrict R t.flat).isEmpty = false) :
    ∃ a i ps u b, t.parts = a ++ (i, ps, u) :: b ∧ (Tree.rounds n t .nil).lastOf true R = u.lastOf true R ∧
      ∀ p ∈ b, restrict R p.2.2.flat = [] := by
  obtain ⟨l, rfl⟩ := ht
  rw [lastOf_rounds_nil]
  change ∃ a i ps u b, (ofParts l).parts = a ++ (i, ps, u) :: b ∧ (ofParts l).lastOf true R = u.lastOf true R ∧
    ∀ p ∈ b, restrict R p.2.2.flat = []
  rw [parts_ofParts]
  have go : ∀ l : List (Nat × List Name × Tree V), (restrict R (ofParts l).flat).isEmpty = false →
      ∃ a i ps u b, l = a ++ (i, ps, u) :: b ∧ (ofParts l).lastOf true R = u.lastOf true R ∧
        ∀ p ∈ b, restrict R p.2.2.flat = [] := by
    intro l
    induction l with
    | nil => intro h; simp [ofParts, Tree.flat, restrict] at h
    | cons p l ih =>
      intro _
      rcases p with ⟨j, qs, v⟩
      cases hk : (restrict R (ofParts l).flat).isEmpty with
      | true =>
        refine ⟨[], j, qs, v, l, rfl, ?_, restrict_ofParts_nil (List.isEmpty_iff.mp hk)⟩
        change (Tree.part j qs v (ofParts l)).lastOf true R = v.lastOf true R
        rw [lastOf_part_true, hk]
        simp
      | false =>
        obtain ⟨a, i, ps, u, b, h1, h2, h3⟩ := ih hk
        refine ⟨(j, qs, v) :: a, i, ps, u, b, by simp [h1], ?_, h3⟩
        change (Tree.part j qs v (ofParts l)).lastOf true R = u.lastOf true R
        rw [lastOf_part_true, hk]
        simp [h2]
  exact go l hs

/-- **No branch is left out.** -/
theorem every_branch {n : Name} {R : List Name} {t : Tree V}
    (ht : ∃ l : List (Nat × List Name × Tree V), t = l.foldr (fun p k => .part p.1 p.2.1 p.2.2 k) .nil) :
    (Tree.branches n t .nil).lastOf true R = t.parts.flatMap fun p => p.2.2.lastOf true R := by
  obtain ⟨l, rfl⟩ := ht
  rw [lastOf_branches_nil]
  change (ofParts l).lastOf false R = (ofParts l).parts.flatMap fun p => p.2.2.lastOf true R
  rw [parts_ofParts]
  induction l with
  | nil => rfl
  | cons p l ih =>
    rcases p with ⟨i, ps, u⟩
    change (Tree.part i ps u (ofParts l)).lastOf false R =
      ((i, ps, u) :: l).flatMap fun p => p.2.2.lastOf true R
    rw [lastOf_part_false, List.flatMap_cons, ih]

/-! ## slick ends such a step itself -/

variable [DecidableEq V]

/-- `pick` says of a step whether slick chooses for it, and how. -/
def settleOne (pick : Sid → Option Pick) (B : Body) (C : Board V) (σ : State V) : Option (State V) :=
  (walk σ.ended B [] [] C).due.findSome? fun d =>
    match pick d.id, (views σ.ended B [] [] (.wrote "" C [] .nil)).find? (·.1 == d.id) with
    | some p, some (_, T) =>
      if σ.held d.id || d.Ps.isEmpty || T.flat.isEmpty then none else
        some ⟨upd σ.ended d.id (some (.chose ((p.of T).map (·.val)))),
          upd σ.attempt d.id (σ.attempt d.id + 1), upd σ.held d.id false⟩
    | _, _ => none

def settleN (pick : Sid → Option Pick) (B : Body) (C : Board V) : Nat → State V → State V
  | 0, σ => σ
  | n + 1, σ => match settleOne pick B C σ with
    | some τ => settleN pick B C n τ
    | none => σ

def settle (pick : Sid → Option Pick) (B : Body) (C : Board V) (σ : State V) : State V :=
  settleN pick B C (sites B [] []).length σ

omit [DecidableEq V] in
private theorem due_unique_local {E : Ended V} {B : Body} {C : Board V}
    (hu : (ids (sites B [] [])).Nodup) {d d' : Due V}
    (h : d ∈ (walk E B [] [] C).due) (h' : d' ∈ (walk E B [] [] C).due)
    (e : d'.id = d.id) : d' = d := by
  have hn : ((walk E B [] [] C).due.map (·.id)).Nodup := (due_sublist E B [] [] C).nodup hu
  generalize (walk E B [] [] C).due = l at *
  induction l with
  | nil => simp at h
  | cons x l ih =>
    simp only [List.map_cons, List.nodup_cons, List.mem_map, not_exists, not_and] at hn
    rcases List.mem_cons.mp h with a | a <;> rcases List.mem_cons.mp h' with b | b
    · exact b.trans a.symm
    · exact absurd (e.trans (congrArg (·.id) a)) (hn.1 _ b)
    · exact absurd (e.symm.trans (congrArg (·.id) b)) (hn.1 _ a)
    · exact ih a b hn.2

private theorem findSome?_some {α β : Type} {f : α → Option β} {y : β} :
    ∀ {l : List α}, l.findSome? f = some y → ∃ x ∈ l, f x = some y
  | [], h => by simp at h
  | x :: l, h => by
    cases hx : f x with
    | some z =>
      simp [hx] at h
      exact ⟨x, List.mem_cons_self .., h ▸ hx⟩
    | none =>
      simp [hx] at h
      obtain ⟨a, ha, hf⟩ := findSome?_some h
      exact ⟨a, List.mem_cons_of_mem x ha, hf⟩

private theorem findSome?_none {α β : Type} {f : α → Option β} :
    ∀ {l : List α}, l.findSome? f = none → ∀ x ∈ l, f x = none
  | [], _, _, hx => by cases hx
  | x :: l, h, y, hy => by
    cases hx : f x with
    | some z => simp [hx] at h
    | none =>
      simp [hx] at h
      rcases List.mem_cons.mp hy with rfl | hy
      · exact hx
      · exact h y hy

omit [DecidableEq V] in
private theorem restrict_names_self (C : Board V) : restrict (names C) C = C := by
  apply filter_eq_self
  intro f hf
  exact List.contains_iff_mem.mpr (List.mem_map.mpr ⟨f, hf, rfl⟩)

private theorem pick_sublist (p : Pick) (T : Tree V) : (p.of T).Sublist T.flat := by
  cases p with
  | all => exact once_sublist _
  | last =>
    simp only [Pick.of, Tree.last]
    have h := last_sublist true (names T.flat) T
    rw [restrict_names_self] at h
    exact (once_sublist _).trans h

private theorem pick_isEmpty (p : Pick) (T : Tree V) : (p.of T).isEmpty = T.flat.isEmpty := by
  cases p with
  | all => exact once_isEmpty _
  | last =>
    simp only [Pick.of, once_isEmpty, Tree.last, last_some, restrict_names_self]

/-- **What slick chooses does not grow by being chosen again.** Where all frames shown are of one name and hold
one of the items `vs`, slick chooses at most as many as there are items, whatever the record holds. -/
theorem pick_bound (p : Pick) {T : Tree V} {t : Name} {vs : List V}
    (h : ∀ f ∈ T.flat, f.name = t ∧ ∃ v ∈ vs, f.val = some v) : (p.of T).length ≤ vs.length := by
  cases p with
  | all => exact once_bound h
  | last =>
    refine once_bound (fun f hf => h f ?_)
    have hl := last_sublist true (names T.flat) T
    rw [restrict_names_self] at hl
    exact hl.subset hf

omit [DecidableEq V] in
private theorem view_flat_eq {E : Ended V} {B : Body} {C : Board V}
    (hu : (ids (sites B [] [])).Nodup) {d : Due V} {T : Tree V}
    (hd : d ∈ (walk E B [] [] C).due)
    (hv : (d.id, T) ∈ views E B [] [] (.wrote "" C [] .nil)) :
    T.flat = d.handed := by
  have h1 : (d.id, T.flat) ∈ shown (views E B [] [] (.wrote "" C [] .nil)) :=
    List.mem_map.mpr ⟨(d.id, T), hv, rfl⟩
  rw [views_flat] at h1
  have hC : (Tree.wrote "" C [] .nil).flat = C := by simp [Tree.flat]
  rw [hC] at h1
  obtain ⟨d', hd', he⟩ := List.mem_map.mp h1
  simp only [Prod.mk.injEq] at he
  have eq := due_unique_local hu hd hd' he.1
  subst eq
  exact he.2.symm

omit [DecidableEq V] in
private theorem view_mem_of_due {E : Ended V} {B : Body} {C : Board V} {d : Due V}
    (hd : d ∈ (walk E B [] [] C).due) :
    ∃ T, (d.id, T) ∈ views E B [] [] (.wrote "" C [] .nil) := by
  have h1 : (d.id, d.handed) ∈ (walk E B [] [] C).handing :=
    List.mem_map.mpr ⟨d, hd, rfl⟩
  have hC : (Tree.wrote "" C [] .nil).flat = C := by simp [Tree.flat]
  rw [← hC, ← views_flat] at h1
  obtain ⟨⟨s, T⟩, hmem, he⟩ := List.mem_map.mp h1
  simp only [Prod.mk.injEq] at he
  exact ⟨T, he.1 ▸ hmem⟩

private theorem upd_upd {α : Type} (f : Sid → α) (s : Sid) (a b : α) :
    upd (upd f s a) s b = upd f s b := by
  funext t
  by_cases h : t = s
  · subst h; simp [upd_same]
  · simp [upd_other _ _ h]

private theorem settleOne_spec {pick : Sid → Option Pick} {B : Body} {C : Board V}
    {σ τ : State V} (h : settleOne pick B C σ = some τ) :
    ∃ d p T, d ∈ (walk σ.ended B [] [] C).due ∧ pick d.id = some p ∧
      (d.id, T) ∈ views σ.ended B [] [] (.wrote "" C [] .nil) ∧
      σ.held d.id = false ∧ d.Ps ≠ [] ∧ T.flat ≠ [] ∧
      τ = ⟨upd σ.ended d.id (some (.chose ((p.of T).map (·.val)))),
        upd σ.attempt d.id (σ.attempt d.id + 1), upd σ.held d.id false⟩ := by
  obtain ⟨d, hd, hm⟩ := findSome?_some h
  cases hp : pick d.id with
  | none => simp [hp] at hm
  | some p =>
    cases hv : (views σ.ended B [] [] (.wrote "" C [] .nil)).find? (·.1 == d.id) with
    | none => simp [hp, hv] at hm
    | some q =>
      rcases q with ⟨s', T⟩
      simp only [hp, hv] at hm
      split at hm
      · cases hm
      · rename_i hcond
        simp only [Option.some.injEq] at hm
        have hs' : s' = d.id := by simpa using List.find?_some hv
        have hmem : (d.id, T) ∈ views σ.ended B [] [] (.wrote "" C [] .nil) :=
          hs' ▸ List.mem_of_find?_eq_some hv
        have hheld : σ.held d.id = false := by
          cases hh : σ.held d.id with
          | false => rfl
          | true => simp [hh] at hcond
        have hPs : d.Ps ≠ [] := by
          intro hne; simp [hne] at hcond
        have hTf : T.flat ≠ [] := by
          intro hne; simp [hne] at hcond
        exact ⟨d, p, T, hd, hp, hmem, hheld, hPs, hTf, hm.symm⟩

private theorem settleOne_moves {pick : Sid → Option Pick} {B : Body} {C : Board V}
    (hu : (ids (sites B [] [])).Nodup) {σ τ : State V}
    (h : settleOne pick B C σ = some τ) :
    ∃ es, Moves B C σ es τ := by
  obtain ⟨d, p, T, hd, _, hv, hheld, hPs, hTf, rfl⟩ := settleOne_spec h
  let σ₁ : State V :=
    { σ with attempt := upd σ.attempt d.id (σ.attempt d.id + 1), held := upd σ.held d.id true }
  have m1 : Move B C σ (.next d.id) σ₁ := .next hd hheld
  have hflat : T.flat = d.handed := view_flat_eq hu hd hv
  have hsub : (p.of T).map (·.val) ⊆ d.handed.map (·.val) := by
    intro v hvm
    obtain ⟨f, hf, rfl⟩ := List.mem_map.mp hvm
    exact List.mem_map.mpr ⟨f, hflat ▸ sublist_mem (pick_sublist p T) hf, rfl⟩
  have hne : (p.of T).map (·.val) ≠ [] := by
    intro hemp
    have hpe : (p.of T).isEmpty = true := by
      cases hp0 : p.of T with
      | nil => rfl
      | cons _ _ => simp [hp0] at hemp
    rw [pick_isEmpty] at hpe
    exact hTf (List.isEmpty_iff.mp hpe)
  have m2 : Move B C σ₁ (.complete d.id (σ₁.attempt d.id))
      ⟨upd σ₁.ended d.id (some (.chose ((p.of T).map (·.val)))), σ₁.attempt, upd σ₁.held d.id false⟩ :=
    .choose hd (upd_same σ.held d.id true) hsub hne hPs
  have heq :
      ⟨upd σ₁.ended d.id (some (.chose ((p.of T).map (·.val)))), σ₁.attempt, upd σ₁.held d.id false⟩ =
      (⟨upd σ.ended d.id (some (.chose ((p.of T).map (·.val)))),
        upd σ.attempt d.id (σ.attempt d.id + 1), upd σ.held d.id false⟩ : State V) := by
    show State.mk (upd σ.ended d.id (some (.chose ((p.of T).map (·.val)))))
      (upd σ.attempt d.id (σ.attempt d.id + 1)) (upd (upd σ.held d.id true) d.id false) = _
    rw [upd_upd]
  rw [heq] at m2
  exact ⟨[_, _], .more m1 (.more m2 .none)⟩

omit [DecidableEq V] in
private theorem moves_append {B : Body} {C : Board V} {σ τ υ : State V} {es₁ es₂ : List Event}
    (h1 : Moves B C σ es₁ τ) (h2 : Moves B C τ es₂ υ) : Moves B C σ (es₁ ++ es₂) υ := by
  induction h1 with
  | none => exact h2
  | more m _ ih => exact .more m (ih h2)

private theorem settleN_moves {pick : Sid → Option Pick} {B : Body} {C : Board V}
    (hu : (ids (sites B [] [])).Nodup) : ∀ (n : Nat) (σ : State V),
    ∃ es, Moves B C σ es (settleN pick B C n σ)
  | 0, _ => ⟨[], .none⟩
  | n + 1, σ => by
    simp only [settleN]
    cases h : settleOne pick B C σ with
    | none => exact ⟨[], .none⟩
    | some τ =>
      obtain ⟨es₁, h1⟩ := settleOne_moves hu h
      obtain ⟨es₂, h2⟩ := settleN_moves hu n τ
      exact ⟨es₁ ++ es₂, moves_append h1 h2⟩

/-- **It is a run like any other.** What slick does here, a host could have done move by move. -/
theorem settle_moves {pick : Sid → Option Pick} {B : Body} {C : Board V}
    (hu : (ids (sites B [] [])).Nodup) (σ : State V) :
    ∃ es, Moves B C σ es (settle pick B C σ) :=
  settleN_moves hu (sites B [] []).length σ

private def unended (E : Ended V) (l : List Sid) : Nat :=
  l.countP (fun s => (E s).isNone)

private theorem countP_le_length {α : Type} (p : α → Bool) : ∀ l : List α, l.countP p ≤ l.length
  | [] => Nat.le_refl 0
  | x :: l => by
    simp only [List.countP_cons, List.length_cons]
    have ih := countP_le_length p l
    cases p x <;> simp <;> omega

private theorem countP_mono {α : Type} {p q : α → Bool} (h : ∀ x, p x = true → q x = true) :
    ∀ l : List α, l.countP p ≤ l.countP q
  | [] => Nat.le_refl 0
  | x :: l => by
    simp only [List.countP_cons]
    have ih := countP_mono h l
    cases hp : p x with
    | true => rw [h x hp]; simp; omega
    | false => cases q x <;> simp <;> omega

omit [DecidableEq V] in
private theorem unended_upd_lt {E : Ended V} {s : Sid} {a : Ans V} (hn : E s = none) :
    ∀ {l : List Sid}, s ∈ l → unended (upd E s (some a)) l < unended E l
  | [], hm => by cases hm
  | x :: l, hm => by
    simp only [unended, List.countP_cons]
    by_cases e : x = s
    · rw [e]
      have h1 : (upd E s (some a) s).isNone = false := by rw [upd_same]; rfl
      have h2 : (E s).isNone = true := by rw [hn]; rfl
      have h3 : l.countP (fun t => (upd E s (some a) t).isNone) ≤ l.countP (fun t => (E t).isNone) :=
        countP_mono (fun t ht => by
          by_cases et : t = s
          · subst et; rw [upd_same] at ht; cases ht
          · rwa [upd_other _ _ et] at ht) l
      rw [h1, h2]
      simp; omega
    · have hm' : s ∈ l := (List.mem_cons.mp hm).resolve_left (fun h => e h.symm)
      have ih := unended_upd_lt (a := a) hn hm'
      simp only [unended] at ih
      rw [upd_other _ _ e]
      cases (E x).isNone <;> simp <;> omega

private theorem settleN_done {pick : Sid → Option Pick} {B : Body} {C : Board V} :
    ∀ (n : Nat) (σ : State V), unended σ.ended (ids (sites B [] [])) ≤ n →
      settleOne pick B C (settleN pick B C n σ) = none
  | 0, σ, hle => by
    simp only [settleN]
    cases h : settleOne pick B C σ with
    | none => rfl
    | some τ =>
      obtain ⟨d, _, _, hd, _, _, _, _, _, _⟩ := settleOne_spec h
      obtain ⟨hn, hsite⟩ := due_site B [] [] C d hd
      have hlt := unended_upd_lt (a := (.skip .failed : Ans V)) hn (show d.id ∈ ids (sites B [] []) from List.mem_map.mpr ⟨_, hsite, rfl⟩)
      omega
  | n + 1, σ, hle => by
    simp only [settleN]
    cases h : settleOne pick B C σ with
    | none => exact h
    | some τ =>
      obtain ⟨d, p, T, hd, _, _, _, _, _, rfl⟩ := settleOne_spec h
      obtain ⟨hn, hsite⟩ := due_site B [] [] C d hd
      have hlt := unended_upd_lt (a := (.chose ((p.of T).map (·.val)) : Ans V)) hn
        (show d.id ∈ ids (sites B [] []) from List.mem_map.mpr ⟨_, hsite, rfl⟩)
      exact settleN_done n _ (by dsimp only; omega)

/-- **None is left.** After it, no step that slick can choose for is waiting to be handed out. -/
theorem settle_all {pick : Sid → Option Pick} {B : Body} {C : Board V} (hu : (ids (sites B [] [])).Nodup)
    {σ : State V} (i : Inv B C σ) {d : Due V}
    (h : d ∈ (walk (settle pick B C σ).ended B [] [] C).due) (hp : pick d.id ≠ none) (hs : d.Ps ≠ [])
    (hh : d.handed ≠ []) : (settle pick B C σ).held d.id = true := by
  have _ := i
  have hle : unended σ.ended (ids (sites B [] [])) ≤ (sites B [] []).length := by
    have h1 := countP_le_length (fun s => (σ.ended s).isNone) (ids (sites B [] []))
    simpa [unended, ids] using h1
  have hnone : settleOne pick B C (settle pick B C σ) = none :=
    settleN_done (sites B [] []).length σ hle
  have hbody := findSome?_none hnone d h
  cases hpk : pick d.id with
  | none => exact absurd hpk hp
  | some p =>
    cases hfv : (views (settle pick B C σ).ended B [] [] (.wrote "" C [] .nil)).find? (·.1 == d.id) with
    | none =>
      obtain ⟨T₀, hT₀⟩ := view_mem_of_due h
      have := List.find?_eq_none.mp hfv (d.id, T₀) hT₀
      simp at this
    | some q =>
      rcases q with ⟨s', T⟩
      have hs' : s' = d.id := by simpa using List.find?_some hfv
      have hTmem : (d.id, T) ∈ views (settle pick B C σ).ended B [] [] (.wrote "" C [] .nil) :=
        hs' ▸ List.mem_of_find?_eq_some hfv
      have hflat : T.flat = d.handed := view_flat_eq hu h hTmem
      have hPs : d.Ps.isEmpty = false := by
        cases hq : d.Ps with
        | nil => exact absurd hq hs
        | cons _ _ => rfl
      have hTf : T.flat.isEmpty = false := by
        rw [hflat]
        cases hq : d.handed with
        | nil => exact absurd hq hh
        | cons _ _ => rfl
      simp only [hpk, hfv, hPs, hTf] at hbody
      cases hhd : (settle pick B C σ).held d.id with
      | true => rfl
      | false => simp [hhd] at hbody

private theorem settleOne_extends {pick : Sid → Option Pick} {B : Body} {C : Board V}
    {σ τ : State V} (h : settleOne pick B C σ = some τ) : Extends σ.ended τ.ended := by
  obtain ⟨d, _, _, hd, _, _, _, _, _, rfl⟩ := settleOne_spec h
  exact extends_upd (due_site B [] [] C d hd).1

private theorem settleN_extends {pick : Sid → Option Pick} {B : Body} {C : Board V} :
    ∀ (n : Nat) (σ : State V), Extends σ.ended (settleN pick B C n σ).ended
  | 0, _ => fun _ _ h => h
  | n + 1, σ => by
    simp only [settleN]
    cases h : settleOne pick B C σ with
    | none => exact fun _ _ hs => hs
    | some τ =>
      exact fun s a hs => settleN_extends n τ s a (settleOne_extends h s a hs)

private theorem settleN_chose {pick : Sid → Option Pick} {B : Body} {C : Board V}
    (hu : (ids (sites B [] [])).Nodup) :
    ∀ (n : Nat) {σ : State V} {s : Sid} {a : Ans V},
      σ.ended s = none → (settleN pick B C n σ).ended s = some a →
      ∃ p τ T es, pick s = some p ∧ Moves B C σ es τ ∧
        (s, T) ∈ views τ.ended B [] [] (.wrote "" C [] .nil) ∧
        a = .chose ((p.of T).map (·.val))
  | 0, σ, s, a, h0, h => by
    simp only [settleN] at h
    rw [h0] at h
    cases h
  | n + 1, σ, s, a, h0, h => by
    simp only [settleN] at h
    cases hs1 : settleOne pick B C σ with
    | none =>
      simp only [hs1] at h
      rw [h0] at h
      cases h
    | some τ₁ =>
      simp only [hs1] at h
      obtain ⟨d, p, T, _, hp, hv, _, _, _, hτ₁⟩ := settleOne_spec hs1
      by_cases e : s = d.id
      · subst e
        have h1 : τ₁.ended d.id = some (.chose ((p.of T).map (·.val))) := by
          rw [hτ₁]; exact upd_same _ _ _
        have h2 : (settleN pick B C n τ₁).ended d.id = some (.chose ((p.of T).map (·.val))) :=
          settleN_extends n τ₁ d.id _ h1
        rw [h2] at h
        cases h
        exact ⟨p, σ, T, [], hp, .none, hv, rfl⟩
      · have h0' : τ₁.ended s = none := by
          rw [hτ₁]; exact (upd_other _ _ e).trans h0
        obtain ⟨p', τ, T', es₂, hp', hm₂, hv', ha⟩ := settleN_chose hu n h0' h
        obtain ⟨es₁, hm₁⟩ := settleOne_moves hu hs1
        exact ⟨p', τ, T', es₁ ++ es₂, hp', moves_append hm₁ hm₂, hv', ha⟩

/-- It ends only steps it was told to choose for, and each with the choice from what that step was shown. -/
theorem settle_chose {pick : Sid → Option Pick} {B : Body} {C : Board V} (hu : (ids (sites B [] [])).Nodup)
    {σ : State V} {s : Sid} {a : Ans V} (h0 : σ.ended s = none) (h : (settle pick B C σ).ended s = some a) :
    ∃ p τ T es, pick s = some p ∧ Moves B C σ es τ ∧ (s, T) ∈ views τ.ended B [] [] (.wrote "" C [] .nil) ∧
      a = .chose ((p.of T).map (·.val)) :=
  settleN_chose hu (sites B [] []).length h0 h
end Slick
