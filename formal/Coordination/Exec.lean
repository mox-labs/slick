import Coordination.Quiet
import Composition.Exec
/-!
# Live flows, executable, and proved to take only the turns of `Defs.lean`
-/
set_option autoImplicit false
namespace Slick
variable {V : Type}

/-- What is wrong with opening these flows on one channel. Feedback is not a fault: `onward` reports it. -/
def openProbs (K : List Live) : List Problem :=
  (repeated [] (K.map (·.name))).map (⟨"duplicate-name", ·, []⟩) ++
    K.flatMap (fun u => reportIf u.R.isEmpty "requires-nothing" u.name) ++
    K.flatMap (fun u => report "requires-twice" u.name (repeated [] u.R)) ++
    K.flatMap (fun u => reportIf (! (check u.R u.P u.index u.body).isEmpty) "flow-invalid" u.name)

/-- **What a pass says.** The flows' names differ, each requires something, no name twice, and passes its
own check, and so everything proved of live flows holds of them. -/
theorem openProbs_nil {K : List Live} (h : openProbs K = []) :
    (K.map (·.name)).Nodup ∧ (∀ u ∈ K, u.R ≠ [] ∧ u.R.Nodup ∧ check u.R u.P u.index u.body = []) ∧
      Named K := by
  simp only [openProbs, List.append_eq_nil_iff, List.map_eq_nil_iff, List.flatMap_eq_nil_iff,
    reportIf_nil, report_nil] at h
  obtain ⟨⟨⟨a, b⟩, r⟩, c⟩ := h
  have c' : ∀ u ∈ K, check u.R u.P u.index u.body = [] := fun u hu => by simpa using c u hu
  exact ⟨(repeated_nil _ _ a).1,
    fun u hu => ⟨by simpa using b u hu, (repeated_nil _ _ (r u hu)).1, c' u hu⟩,
    named_of_checked c'⟩

/-- Whether something named `y` can come about from something named `x`, through the flows. What a flow makes
anew of a name it requires, such as the next draft, does not count. -/
def leads (K : List Live) (x y : Name) : Bool := go K.length [x]
where
  go : Nat → List Name → Bool
    | 0, _ => false
    | n + 1, S =>
      let T := (K.filter fun v => v.R.any S.contains).flatMap fun v => v.P.filter (! v.R.contains ·)
      T.contains y || go n (S ++ T)

/-- **A hint, not a problem.** A flow requires a name before another that leads to it, and not the other way
round: a review before the draft it is about. It sees only what flows make, nothing that people post. -/
def orderHints (K : List Live) : List Problem :=
  K.flatMap fun u => late u.name u.R
where
  late (n : Name) : List Name → List Problem
    | [] => []
    | r :: rs => report "order" n (rs.filter fun s => leads K s r && ! leads K r s) ++ late n rs

inductive Do (V : Type) where
  | post (e : Entry V)
  | start (i : Nat) (g : List Nat)
  | inside (i : Nat) (g : List Nat) (c : Call V)
  | publish (i : Nat) (g : List Nat)

variable [DecidableEq V]

def turn (K : List Live) (w : World V) : Do V → Except String (World V × Act V)
  | .post e =>
    if K.any (·.name == e.author) then .error "a-flow's-name" else
    if ! e.about.all (fun a => decide (a < w.log.length)) then .error "no-such-entry" else
    .ok ({ w with log := w.log ++ [e] }, .post e)
  | .start i g =>
    match K[i]? with
    | none => .error "no-such-flow"
    | some u =>
      if ! (work u w.log).contains g then .error "not-its-work" else
      match w.pass i g with
      | none => .ok ({ w with pass := w.set i g ⟨.start, 0⟩ }, .start i g)
      | some _ => .error "already-started"
  | .inside i g c =>
    match K[i]?, w.pass i g with
    | some u, some p =>
      match move u.body (board w.log g) p.run c with
      | .ok r => .ok (⟨w.log, w.ends ++ endings u g c.event r, w.set i g ⟨r, p.sent⟩⟩, .inside i g c.event)
      | .error e => .error e
    | _, _ => .error "no-pass"
  | .publish i g =>
    match K[i]?, w.pass i g with
    | some u, some p =>
      match (queue u w.log g p.run)[p.sent]? with
      | some e => .ok (⟨w.log ++ [e], w.ends, w.set i g ⟨p.run, p.sent + 1⟩⟩, .publish i g)
      | none => .error "nothing-to-send"
    | _, _ => .error "no-pass"

/-- **What runs is what is proved.** -/
theorem turn_sound {K : List Live} {w x : World V} {d : Do V} {a : Act V}
    (h : turn K w d = .ok (x, a)) : Turn K w a x := by
  cases d with
  | post e =>
    simp only [turn] at h
    split at h
    · cases h
    · rename_i ha
      split at h
      · cases h
      · rename_i hb; cases h
        refine .post (fun u hu e' => ha ?_) (by simpa using hb)
        exact List.any_eq_true.mpr ⟨u, hu, by simp [e']⟩
  | start i g =>
    simp only [turn] at h
    split at h
    · cases h
    · rename_i u hu
      split at h
      · cases h
      · rename_i hg
        have hg' : g ∈ work u w.log := by
          simp only [Bool.not_eq_true', Bool.not_eq_false, List.contains_iff_mem] at hg
          exact hg
        split at h
        · rename_i hp; cases h
          exact .start hu hg' hp
        · cases h
  | inside i g c =>
    simp only [turn] at h
    split at h
    · rename_i u p hu hp
      split at h
      · rename_i r hr; cases h
        exact .inside hu hp (move_sound hr)
      · cases h
    · cases h
  | publish i g =>
    simp only [turn] at h
    split at h
    · rename_i u p hu hp
      split at h
      · rename_i e hq; cases h
        exact .publish hu hp hq
      · cases h
    · cases h

/-- And it refuses no turn the semantics allows. -/
theorem turn_complete {K : List Live} (hK : Named K) {w x : World V} {a : Act V} (t : Turn K w a x) :
    ∃ d : Do V, turn K w d = .ok (x, a) := by
  cases t with
  | post ha hb =>
    rename_i e
    refine ⟨.post e, ?_⟩
    have h1 : K.any (·.name == e.author) = false := by
      simp only [List.any_eq_false, beq_iff_eq]; exact ha
    have h2 : e.about.all (fun a => decide (a < w.log.length)) = true := by simpa using hb
    simp [turn, h1, h2]
  | start hu hg hp =>
    rename_i i u g
    exact ⟨.start i g, by simp [turn, hu, hg, hp]⟩
  | inside hu hp hm =>
    rename_i i u g p e r
    have hd := hK u (List.mem_of_getElem? hu)
    obtain ⟨c, he, hc⟩ := move_complete (ids_nodup u.body [] [] hd.1 hd.2) hm
    exact ⟨.inside i g c, by simp [turn, hu, hp, hc, he]⟩
  | publish hu hp hq =>
    rename_i i u g p e
    exact ⟨.publish i g, by simp [turn, hu, hp, hq]⟩

/-- The work of each flow that has had no pass: what a host can start. -/
def waiting (K : List Live) (w : World V) : List (Nat × List Nat) :=
  (List.range K.length).flatMap fun i => match K[i]? with
    | some u => ((work u w.log).filter fun g => (w.pass i g).isNone).map (i, ·)
    | none => []

theorem waiting_iff {K : List Live} {w : World V} {i : Nat} {g : List Nat} :
    (i, g) ∈ waiting K w ↔ ∃ u, K[i]? = some u ∧ g ∈ work u w.log ∧ w.pass i g = none := by
  simp only [waiting, List.mem_flatMap, List.mem_range]
  constructor
  · rintro ⟨j, _, hm⟩
    cases hu : K[j]? with
    | none => rw [hu] at hm; simp at hm
    | some u =>
      rw [hu] at hm
      dsimp only at hm
      simp only [List.mem_map, List.mem_filter, Option.isNone_iff_eq_none, Prod.mk.injEq] at hm
      obtain ⟨g', ⟨hg, hp⟩, rfl, rfl⟩ := hm
      exact ⟨u, hu, hg, hp⟩
  · rintro ⟨u, hu, hg, hp⟩
    refine ⟨i, (List.getElem?_eq_some_iff.mp hu).1, ?_⟩
    rw [hu]
    dsimp only
    simp only [List.mem_map, List.mem_filter, Option.isNone_iff_eq_none, Prod.mk.injEq]
    exact ⟨g, ⟨hg, hp⟩, by simp⟩

end Slick
