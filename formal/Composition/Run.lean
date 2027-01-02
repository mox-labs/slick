import Composition.Checked
/-!
# A run, move by move, as the kernel makes it

The four moves are `next`, `complete`, `retry` and `skip`. The host chooses which, in any order,
and what each step answers.
-/
set_option autoImplicit false
namespace Slick
variable {V : Type}

structure State (V : Type) where
  ended : Ended V
  /-- The attempt last handed out. -/
  attempt : Sid → Nat
  /-- Whether the host has the step now. -/
  held : Sid → Bool

def State.start : State V := ⟨fun _ => none, fun _ => 0, fun _ => false⟩

def upd {α : Type} (f : Sid → α) (s : Sid) (a : α) : Sid → α := fun t => if t = s then a else f t

theorem upd_same {α : Type} (f : Sid → α) (s : Sid) (a : α) : upd f s a s = a := by simp [upd]
theorem upd_other {α : Type} (f : Sid → α) {s t : Sid} (a : α) (h : t ≠ s) : upd f s a t = f t := by
  simp [upd, h]

inductive Event where
  | next (s : Sid)
  | complete (s : Sid) (attempt : Nat)
  | retry (s : Sid) (attempt : Nat)
  | skip (s : Sid) (attempt : Nat)

def Event.isRetry : Event → Bool
  | .retry .. => true
  | _ => false

/-- One move in a run of `B` from the board `C`. An answer must name the attempt that is out, so
an attempt the host gave up on cannot answer later. -/
inductive Move (B : Body) (C : Board V) : State V → Event → State V → Prop where
  | next {σ : State V} {d : Due V} (h : d ∈ (walk σ.ended B [] [] C).due)
      (hf : σ.held d.id = false) :
      Move B C σ (.next d.id)
        { σ with attempt := upd σ.attempt d.id (σ.attempt d.id + 1), held := upd σ.held d.id true }
  | complete {σ : State V} {d : Due V} {ws : List (Name × Option V)}
      (h : d ∈ (walk σ.ended B [] [] C).due) (ho : σ.held d.id = true)
      (hp : ws.map (·.1) ⊆ d.Pc) (hs : ws ≠ [] ∨ d.Ps ≠ []) :
      Move B C σ (.complete d.id (σ.attempt d.id))
        { σ with ended := upd σ.ended d.id (some (.wrote ws)), held := upd σ.held d.id false }
  /-- An answer that chooses: values of frames the step was handed, for the conditions it achieves. -/
  | choose {σ : State V} {d : Due V} {vs : List (Option V)}
      (h : d ∈ (walk σ.ended B [] [] C).due) (ho : σ.held d.id = true)
      (hv : vs ⊆ d.handed.map (·.val)) (hn : vs ≠ []) (hs : d.Ps ≠ []) :
      Move B C σ (.complete d.id (σ.attempt d.id))
        { σ with ended := upd σ.ended d.id (some (.chose vs)), held := upd σ.held d.id false }
  | retry {σ : State V} {s : Sid} (ho : σ.held s = true) :
      Move B C σ (.retry s (σ.attempt s)) { σ with held := upd σ.held s false }
  | skip {σ : State V} {s : Sid} {w : Why} (ho : σ.held s = true) :
      Move B C σ (.skip s (σ.attempt s))
        { σ with ended := upd σ.ended s (some (.skip w)), held := upd σ.held s false }

inductive Moves (B : Body) (C : Board V) : State V → List Event → State V → Prop where
  | none {σ : State V} : Moves B C σ [] σ
  | more {σ τ υ : State V} {e : Event} {es : List Event} (h : Move B C σ e τ)
      (t : Moves B C τ es υ) : Moves B C σ (e :: es) υ

/-! ## What holds at every point of a run -/

structure Inv (B : Body) (C : Board V) (σ : State V) : Prop where
  honest : Honest σ.ended (sites B [] [])
  /-- Whatever the host has is due: the kernel's lookup of a held step cannot fail. -/
  held : ∀ s, σ.held s = true → ∃ d ∈ (walk σ.ended B [] [] C).due, d.id = s

theorem Inv.start (B : Body) (C : Board V) : Inv B C .start :=
  ⟨fun _ _ _ h => by simp [State.start] at h, fun _ h => by simp [State.start] at h⟩

theorem extends_upd {E : Ended V} {s : Sid} {a : Ans V} (h : E s = none) :
    Extends E (upd E s (some a)) := by
  intro t b hb
  have : t ≠ s := by intro e; subst e; simp [h] at hb
  rw [upd_other _ _ this, hb]

theorem Inv.ending {B : Body} {C : Board V} {σ : State V} (hu : (ids (sites B [] [])).Nodup)
    (i : Inv B C σ) {d : Due V} (h : d ∈ (walk σ.ended B [] [] C).due) {a : Ans V}
    (ha : a.data ⊆ d.Pc) :
    Inv B C { σ with ended := upd σ.ended d.id (some a), held := upd σ.held d.id false } := by
  obtain ⟨hn, hs⟩ := due_site B _ _ _ d h
  constructor
  · intro τ hτ b hb
    by_cases e : τ.id = d.id
    · have : τ = ⟨d.id, d.Pc, d.Ps⟩ := site_unique hu hτ hs e
      subst this
      simp only [upd_same, Option.some.injEq] at hb
      subst hb; exact ha
    · simp only [upd_other _ _ e] at hb; exact i.honest τ hτ b hb
  · intro s ho
    by_cases e : s = d.id
    · subst e; simp [upd_same] at ho
    · simp only [upd_other _ _ e] at ho
      obtain ⟨x, hx, rfl⟩ := i.held s ho
      exact ⟨x, due_stable (extends_upd hn) hx
        (by rw [upd_other _ _ e]; exact (due_site B _ _ _ x hx).1), rfl⟩

theorem Inv.move {B : Body} {C : Board V} (hu : (ids (sites B [] [])).Nodup) {σ τ : State V}
    {e : Event} (i : Inv B C σ) (m : Move B C σ e τ) : Inv B C τ := by
  cases m with
  | next h hf =>
    rename_i d
    refine ⟨i.honest, fun s ho => ?_⟩
    by_cases e : s = d.id
    · exact ⟨d, h, e.symm⟩
    · simp only [upd_other _ _ e] at ho; exact i.held s ho
  | complete h ho hp hs => exact i.ending hu h hp
  | choose h ho hv hn hs => exact i.ending hu h (by simp [Ans.data])
  | retry ho =>
    rename_i s
    refine ⟨i.honest, fun t ht => ?_⟩
    by_cases e : t = s
    · subst e; simp [upd_same] at ht
    · simp only [upd_other _ _ e] at ht; exact i.held t ht
  | @skip _ w ho =>
    obtain ⟨d, hd, rfl⟩ := i.held _ ho
    exact i.ending hu hd (by simp [Ans.data])

theorem Inv.moves {B : Body} {C : Board V} (hu : (ids (sites B [] [])).Nodup) {σ τ : State V}
    {es : List Event} (m : Moves B C σ es τ) : Inv B C σ → Inv B C τ := by
  induction m with
  | none => exact id
  | more h _ ih => exact fun i => ih (i.move hu h)

theorem Move.extends {B : Body} {C : Board V} {σ τ : State V} {e : Event} (i : Inv B C σ)
    (m : Move B C σ e τ) : Extends σ.ended τ.ended := by
  cases m with
  | next => exact fun _ _ h => h
  | complete h ho hp hs => exact extends_upd (due_site B _ _ _ _ h).1
  | choose h ho hv hn hs => exact extends_upd (due_site B _ _ _ _ h).1
  | retry => exact fun _ _ h => h
  | @skip _ w ho =>
    obtain ⟨d, hd, rfl⟩ := i.held _ ho
    exact extends_upd (due_site B _ _ _ d hd).1

/-- **When a run is over.** `next` has nothing to hand out and the host has nothing. Short of
that, there is always a move. -/
theorem over_iff {B : Body} {C : Board V} {σ : State V} (i : Inv B C σ) :
    (walk σ.ended B [] [] C).done = true ↔
      (∀ s, σ.held s = false) ∧ ¬ ∃ d ∈ (walk σ.ended B [] [] C).due, σ.held d.id = false := by
  rw [done_iff]
  constructor
  · intro h
    refine ⟨fun s => ?_, by simp [h]⟩
    cases hs : σ.held s with
    | false => rfl
    | true => obtain ⟨d, hd, _⟩ := i.held s hs; simp [h] at hd
  · rintro ⟨h1, h2⟩
    cases hx : (walk σ.ended B [] [] C).due with
    | nil => rfl
    | cons d ds => exact absurd ⟨d, by simp [hx], h1 d.id⟩ h2

/-! ## Every run ends -/

/-- What is left to do at a place: two moves, one, or none. -/
def left (σ : State V) (s : Sid) : Nat :=
  match σ.ended s with
  | some _ => 0
  | none => if σ.held s then 1 else 2

def total (σ : State V) (l : List Sid) : Nat := (l.map (left σ)).sum

theorem total_change {σ τ : State V} {s : Sid} (h : ∀ t, t ≠ s → left τ t = left σ t) :
    ∀ {l : List Sid}, l.Nodup → s ∈ l → total τ l + left σ s = total σ l + left τ s := by
  have same : ∀ l : List Sid, s ∉ l → total τ l = total σ l := by
    intro l hl
    unfold total
    congr 1
    exact List.map_congr_left (fun t ht => h t (fun e => hl (e ▸ ht)))
  intro l
  induction l with
  | nil => intro _ hm; simp at hm
  | cons x l ih =>
    intro hn hm
    simp only [List.nodup_cons] at hn
    have cons : ∀ ρ : State V, total ρ (x :: l) = left ρ x + total ρ l := by
      intro ρ; simp [total]
    rw [cons, cons]
    by_cases e : x = s
    · subst e; rw [same l hn.1]; omega
    · have hm' : s ∈ l := (List.mem_cons.mp hm).resolve_left (fun h => e h.symm)
      have := ih hn.2 hm'
      rw [h x e]; omega

theorem move_total {B : Body} {C : Board V} (hu : (ids (sites B [] [])).Nodup) {σ τ : State V}
    {e : Event} (i : Inv B C σ) (m : Move B C σ e τ) :
    total τ (ids (sites B [] [])) + 1 ≤
      total σ (ids (sites B [] [])) + (if e.isRetry then 2 else 0) := by
  have mem : ∀ {d : Due V}, d ∈ (walk σ.ended B [] [] C).due →
      σ.ended d.id = none ∧ d.id ∈ ids (sites B [] []) := by
    intro d hd
    obtain ⟨a, b⟩ := due_site B _ _ _ d hd
    exact ⟨a, List.mem_map.mpr ⟨_, b, rfl⟩⟩
  cases m with
  | next h hf =>
    obtain ⟨hn, hm⟩ := mem h
    rename_i d
    have := total_change (σ := σ)
      (τ := { σ with attempt := upd σ.attempt d.id (σ.attempt d.id + 1), held := upd σ.held d.id true })
      (fun t ht => by simp [left, upd_other _ _ ht]) hu hm
    simp [left, hn, hf, upd_same] at this
    simp [Event.isRetry]; omega
  | complete h ho hp hs =>
    rename_i d ws
    obtain ⟨hn, hm⟩ := mem h
    have := total_change (σ := σ)
      (τ := { σ with ended := upd σ.ended d.id (some (.wrote ws)), held := upd σ.held d.id false })
      (fun t ht => by simp [left, upd_other _ _ ht]) hu hm
    simp [left, hn, ho, upd_same] at this
    simp [Event.isRetry]; omega
  | choose h ho hv hne hs =>
    rename_i d vs
    obtain ⟨hn, hm⟩ := mem h
    have := total_change (σ := σ)
      (τ := { σ with ended := upd σ.ended d.id (some (.chose vs)), held := upd σ.held d.id false })
      (fun t ht => by simp [left, upd_other _ _ ht]) hu hm
    simp [left, hn, ho, upd_same] at this
    simp [Event.isRetry]; omega
  | retry ho =>
    obtain ⟨d, hd, rfl⟩ := i.held _ ho
    obtain ⟨hn, hm⟩ := mem hd
    have := total_change (σ := σ) (τ := { σ with held := upd σ.held d.id false })
      (fun t ht => by simp [left, upd_other _ _ ht]) hu hm
    simp [left, hn, ho, upd_same] at this
    simp [Event.isRetry]; omega
  | @skip _ w ho =>
    obtain ⟨d, hd, rfl⟩ := i.held _ ho
    obtain ⟨hn, hm⟩ := mem hd
    have := total_change (σ := σ)
      (τ := { σ with ended := upd σ.ended d.id (some (.skip w)), held := upd σ.held d.id false })
      (fun t ht => by simp [left, upd_other _ _ ht]) hu hm
    simp [left, hn, ho, upd_same] at this
    simp [Event.isRetry]; omega

/-- **Every run ends.** Whatever the host does and whatever the steps answer, a run makes at most
two moves for each place a step can be handed out, and two more for each retry. -/
theorem ends {B : Body} {C : Board V} (hu : (ids (sites B [] [])).Nodup) {τ : State V}
    {es : List Event} (m : Moves B C .start es τ) :
    es.length ≤ 2 * (sites B [] []).length + 2 * es.countP Event.isRetry := by
  have go : ∀ {σ τ : State V} {es : List Event}, Moves B C σ es τ → Inv B C σ →
      total τ (ids (sites B [] [])) + es.length ≤
        total σ (ids (sites B [] [])) + 2 * es.countP Event.isRetry := by
    intro σ τ es m
    induction m with
    | none => intro _; simp
    | more h _ ih =>
      rename_i e es _
      intro i
      have a := move_total hu i h
      have b := ih (i.move hu h)
      simp only [List.length_cons, List.countP_cons]
      cases hr : e.isRetry <;> simp [hr] at a ⊢ <;> omega
  have a := go m (.start B C)
  have b : total (.start : State V) (ids (sites B [] [])) = 2 * (sites B [] []).length := by
    have : ∀ l : List Site, total (.start : State V) (ids l) = 2 * l.length := by
      intro l; induction l with
      | nil => rfl
      | cons x l ih => simp [total, ids, left, State.start] at ih ⊢; omega
    exact this _
  omega

/-! ## The whole of it, for a flow that passes -/

theorem Move.handed {B : Body} {C : Board V} {σ τ : State V} {e : Event} (h : Move B C σ e τ)
    {s : Sid} (hs : τ.ended s ≠ none ∨ τ.held s = true) :
    (σ.ended s ≠ none ∨ σ.held s = true) ∨ e = .next s := by
  cases h with
  | next h hf =>
    rename_i d
    by_cases e : s = d.id
    · subst e; exact Or.inr rfl
    · simp only [upd_other _ _ e] at hs; exact Or.inl hs
  | complete h ho hp hw =>
    rename_i d ws
    by_cases e : s = d.id
    · subst e; exact Or.inl (Or.inr ho)
    · simp only [upd_other _ _ e] at hs; exact Or.inl hs
  | choose h ho hv hn hw =>
    rename_i d vs
    by_cases e : s = d.id
    · subst e; exact Or.inl (Or.inr ho)
    · simp only [upd_other _ _ e] at hs; exact Or.inl hs
  | retry ho =>
    rename_i t
    by_cases e : s = t
    · subst e; exact Or.inl (Or.inr ho)
    · simp only [upd_other _ _ e] at hs; exact Or.inl hs
  | @skip _ w ho =>
    rename_i t
    by_cases e : s = t
    · subst e; exact Or.inl (Or.inr ho)
    · simp only [upd_other _ _ e] at hs; exact Or.inl hs

/-- Only a step that was handed out can end. -/
theorem handed_out {B : Body} {C : Board V} {τ : State V} {es : List Event}
    (m : Moves B C .start es τ) {s : Sid} (h : τ.ended s ≠ none) : Event.next s ∈ es := by
  have go : ∀ {σ τ : State V} {es : List Event}, Moves B C σ es τ →
      (τ.ended s ≠ none ∨ τ.held s = true) → (σ.ended s ≠ none ∨ σ.held s = true) ∨ .next s ∈ es := by
    intro σ τ es m
    induction m with
    | none => intro h; exact Or.inl h
    | more h _ ih =>
      intro hs
      rcases ih hs with hs | hs
      · refine (h.handed hs).imp id (fun e => ?_)
        rw [e]; exact List.mem_cons_self ..
      · exact Or.inr (List.mem_cons_of_mem _ hs)
  exact (go m (Or.inl h)).resolve_left (by simp [State.start])

/-- **A run of a flow that passes**, from what the flow requires, whatever the host does and
whatever the steps answer: it ends; it adds only names the flow's text accounts for; and when it
is over, if a step was passed over or something the flow provides is not there, a step that was
handed out answers for it: it was skipped, or left out data its command declares. -/
theorem run_of_passing {R P I : List Name} {B : Body} (h : check R P I B = []) {C : Board V}
    (hC : R ⊆ names C) {σ : State V} {es : List Event} (m : Moves B C .start es σ) :
    es.length ≤ 2 * (sites B [] []).length + 2 * es.countP Event.isRetry ∧
    names (walk σ.ended B [] [] C).adds ⊆ out B ∧
    ((walk σ.ended B [] [] C).done = true →
      ((walk σ.ended B [] [] C).missed ≠ [] ∨ ¬ P ⊆ names (walk σ.ended B [] [] C).adds) →
      ∃ τ ∈ sites B [] [], .next τ.id ∈ es ∧
        ∃ a, σ.ended τ.id = some a ∧ (a.skipped ∨ ∃ t ∈ τ.Pc, t ∉ a.data)) := by
  have p := check_nil h
  have hu := ids_nodup B [] [] p.names p.distinct
  refine ⟨ends hu m, safe B _ _ _ (Inv.moves hu m (.start B C)).honest, fun hd hn => ?_⟩
  obtain ⟨τ, a, x, b, c⟩ := cause h hC hd hn
  exact ⟨τ, a, handed_out m (by simp [b]), x, b, c⟩

end Slick
