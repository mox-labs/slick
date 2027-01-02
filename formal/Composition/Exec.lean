import Composition.Run
import Composition.Once
/-!
# The run, executable, and proved to make only the moves of `Run.lean`
-/
set_option autoImplicit false
namespace Slick
variable {V : Type} [DecidableEq V]

/-- What a host calls. -/
inductive Call (V : Type) where
  | next (s : Sid)
  | complete (s : Sid) (attempt : Nat) (ws : List (Name × Option V))
  /-- Completes by choosing: the places, from 0, of the chosen frames among those handed, each item once. -/
  | choose (s : Sid) (attempt : Nat) (places : List Nat)
  | retry (s : Sid) (attempt : Nat)
  | skip (s : Sid) (attempt : Nat) (why : Why)

def Call.event : Call V → Event
  | .next s => .next s
  | .complete s n _ => .complete s n
  | .choose s n _ => .complete s n
  | .retry s n => .retry s n
  | .skip s n _ => .skip s n

def dueNow (B : Body) (C : Board V) (σ : State V) : List (Due V) := (walk σ.ended B [] [] C).due

/-- The step `next` hands out: of those due that the host does not have, the one written first. -/
def first (B : Body) (C : Board V) (σ : State V) : Option (Due V) :=
  (dueNow B C σ).find? (fun d => ! σ.held d.id)

/-- One call, or the reason it is refused. A refused call changes nothing. -/
def move (B : Body) (C : Board V) (σ : State V) : Call V → Except String (State V)
  | .next s =>
    match (dueNow B C σ).find? (fun d => d.id == s) with
    | none => .error "not-due"
    | some d =>
      if σ.held d.id then .error "not-due" else
        .ok { σ with attempt := upd σ.attempt d.id (σ.attempt d.id + 1), held := upd σ.held d.id true }
  | .complete s n ws =>
    if ! σ.held s then .error "not-handed-out" else
    if n != σ.attempt s then .error "wrong-attempt" else
    match (dueNow B C σ).find? (fun d => d.id == s) with
    | none => .error "not-due"
    | some d =>
      if ! (ws.map (·.1)).all d.Pc.contains then .error "not-provided" else
      if ws.isEmpty && d.Ps.isEmpty then .error "nothing-added" else
        .ok { σ with ended := upd σ.ended d.id (some (.wrote ws)), held := upd σ.held d.id false }
  | .choose s n ps =>
    if ! σ.held s then .error "not-handed-out" else
    if n != σ.attempt s then .error "wrong-attempt" else
    match (dueNow B C σ).find? (fun d => d.id == s) with
    | none => .error "not-due"
    | some d =>
      let handed := once d.handed
      if ps.any (handed.length ≤ ·) then .error "not-handed" else
      if ps.isEmpty || d.Ps.isEmpty then .error "nothing-added" else
        .ok { σ with
          ended := upd σ.ended d.id (some (.chose (ps.filterMap (fun i => handed[i]?.map (·.val)))))
          held := upd σ.held d.id false }
  | .retry s n =>
    if ! σ.held s then .error "not-handed-out" else
    if n != σ.attempt s then .error "wrong-attempt" else
      .ok { σ with held := upd σ.held s false }
  | .skip s n w =>
    if ! σ.held s then .error "not-handed-out" else
    if n != σ.attempt s then .error "wrong-attempt" else
      .ok { σ with ended := upd σ.ended s (some (.skip w)), held := upd σ.held s false }

/-- **What runs is what is proved.** -/
theorem move_sound {B : Body} {C : Board V} {σ τ : State V} {a : Call V}
    (h : move B C σ a = .ok τ) : Move B C σ a.event τ := by
  cases a with
  | next s =>
    simp only [move] at h
    split at h
    · cases h
    · rename_i d hf
      have e : d.id = s := by simpa using List.find?_some hf
      split at h
      · cases h
      · rename_i hh; cases h; subst e
        exact .next (List.mem_of_find?_eq_some hf) (by simpa using hh)
  | complete s n ws =>
    simp only [move] at h
    split at h
    · cases h
    · rename_i hh
      split at h
      · cases h
      · rename_i hn
        have hn : n = σ.attempt s := by simpa using hn
        split at h
        · cases h
        · rename_i d hf
          have e : d.id = s := by simpa using List.find?_some hf
          split at h
          · cases h
          · rename_i hp
            split at h
            · cases h
            · rename_i hs; cases h; subst e; subst hn
              refine .complete (List.mem_of_find?_eq_some hf) (by simpa using hh) ?_ ?_
              · intro t ht
                have : (ws.map (·.1)).all d.Pc.contains = true := by simpa using hp
                simpa using List.all_eq_true.mp this t ht
              · cases ws with
                | nil => right; intro hx; simp [hx] at hs
                | cons => left; simp
  | choose s n ps =>
    simp only [move] at h
    split at h
    · cases h
    · rename_i hh
      split at h
      · cases h
      · rename_i hn
        have hn : n = σ.attempt s := by simpa using hn
        split at h
        · cases h
        · rename_i d hf
          have e : d.id = s := by simpa using List.find?_some hf
          split at h
          · cases h
          · rename_i hp
            split at h
            · cases h
            · rename_i hs; cases h; subst e; subst hn
              simp only [Bool.or_eq_true, List.isEmpty_iff, not_or] at hs
              refine .choose (List.mem_of_find?_eq_some hf) (by simpa using hh) ?_ ?_ hs.2
              · intro v hv
                simp only [List.mem_filterMap, Option.map_eq_some_iff] at hv
                obtain ⟨i, _, f, hi, rfl⟩ := hv
                exact List.mem_map.mpr ⟨f, (once_sublist _).subset (List.mem_of_getElem? hi), rfl⟩
              · cases ps with
                | nil => exact absurd rfl hs.1
                | cons i ps =>
                  have hi : i < (once d.handed).length := by simp at hp; exact hp.1
                  simp [hi]
  | retry s n =>
    simp only [move] at h
    split at h
    · cases h
    · rename_i hh; split at h
      · cases h
      · rename_i hn; cases h
        have hn : n = σ.attempt s := by simpa using hn
        subst hn; exact .retry (by simpa using hh)
  | skip s n w =>
    simp only [move] at h
    split at h
    · cases h
    · rename_i hh; split at h
      · cases h
      · rename_i hn; cases h
        have hn : n = σ.attempt s := by simpa using hn
        subst hn; exact .skip (by simpa using hh)

omit [DecidableEq V] in
theorem places_of {H : Board V} : ∀ {vs : List (Option V)}, vs ⊆ H.map (·.val) →
    ∃ ps : List Nat, (∀ i ∈ ps, i < H.length) ∧
      ps.filterMap (fun i => H[i]?.map (·.val)) = vs := by
  intro vs
  induction vs with
  | nil => intro _; exact ⟨[], by simp, rfl⟩
  | cons v vs ih =>
    intro h
    obtain ⟨ps, a, b⟩ := ih (fun _ m => h (List.mem_cons_of_mem _ m))
    obtain ⟨f, hf, rfl⟩ := List.mem_map.mp (h (List.mem_cons_self ..))
    obtain ⟨i, hi, e⟩ := List.getElem_of_mem hf
    refine ⟨i :: ps, ?_, ?_⟩
    · intro j hj; rcases List.mem_cons.mp hj with rfl | hj
      · exact hi
      · exact a j hj
    · simp [hi, e, b]

omit [DecidableEq V] in
theorem due_unique {E : Ended V} {B : Body} {C : Board V} (hu : (ids (sites B [] [])).Nodup)
    {d d' : Due V} (h : d ∈ (walk E B [] [] C).due) (h' : d' ∈ (walk E B [] [] C).due)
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

/-- **And all of it runs.** Every move the semantics allows is made by some call, so the executable
refuses nothing it should accept. -/
theorem move_complete {B : Body} {C : Board V} (hu : (ids (sites B [] [])).Nodup) {σ τ : State V}
    {e : Event} (m : Move B C σ e τ) : ∃ a : Call V, a.event = e ∧ move B C σ a = .ok τ := by
  have found : ∀ {d : Due V}, d ∈ dueNow B C σ →
      ∃ d', (dueNow B C σ).find? (fun x => x.id == d.id) = some d' ∧ d' ∈ dueNow B C σ ∧
        d'.id = d.id := by
    intro d h
    cases hf : (dueNow B C σ).find? (fun x => x.id == d.id) with
    | none => exact absurd (List.find?_eq_none.mp hf d h) (by simp)
    | some d' => exact ⟨d', rfl, List.mem_of_find?_eq_some hf, by simpa using List.find?_some hf⟩
  cases m with
  | next h hf =>
    rename_i d
    obtain ⟨d', f, _, e⟩ := found h
    exact ⟨.next d.id, rfl, by simp only [move, f, e, hf]; rfl⟩
  | complete h ho hp hs =>
    rename_i d ws
    obtain ⟨d', f, h', e⟩ := found h
    obtain ⟨_, s⟩ := due_site B _ _ _ d h
    obtain ⟨_, s'⟩ := due_site B _ _ _ d' h'
    have same := site_unique hu s' s e
    simp only [Site.mk.injEq] at same
    refine ⟨.complete d.id (σ.attempt d.id) ws, rfl, ?_⟩
    have a : (ws.map (·.1)).all d'.Pc.contains = true := by
      simp only [List.all_eq_true, List.contains_iff_mem]
      intro t ht; rw [same.2.1]; exact hp ht
    have b : (ws.isEmpty && d'.Ps.isEmpty) = false := by
      rw [same.2.2]; rcases hs with hs | hs <;> simp [hs]
    simp only [move, ho, f, a, b, e, Bool.not_true, bne_self_eq_false, Bool.false_eq_true, ite_false]
  | choose h ho hv hn hs =>
    rename_i d vs
    obtain ⟨d', f, h', e⟩ := found h
    have := due_unique hu h h' e
    subst this
    have hv : vs ⊆ (once d'.handed).map (·.val) := by
      intro v m
      obtain ⟨f, hf, rfl⟩ := List.mem_map.mp (hv m)
      obtain ⟨g, hg, _, e⟩ := once_keeps hf
      exact List.mem_map.mpr ⟨g, hg, e⟩
    obtain ⟨ps, a, b⟩ := places_of hv
    refine ⟨.choose d'.id (σ.attempt d'.id) ps, rfl, ?_⟩
    have a' : ps.any ((once d'.handed).length ≤ ·) = false := by
      simp only [List.any_eq_false, decide_eq_true_eq, Nat.not_le]; exact a
    have c : (ps.isEmpty || d'.Ps.isEmpty) = false := by
      cases ps with
      | nil => simp at b; exact absurd b hn
      | cons => simp [hs]
    simp only [move, ho, f, a', c, b, Bool.not_true, bne_self_eq_false, Bool.false_eq_true, ite_false]
  | retry ho => exact ⟨.retry _ _, rfl, by simp [move, ho]⟩
  | @skip _ w ho => exact ⟨.skip _ _ w, rfl, by simp [move, ho]⟩

end Slick
