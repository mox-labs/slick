import Composition.Defs
/-!
# The walk: a run is never stuck, and what has happened is never undone
-/
set_option autoImplicit false
namespace Slick
variable {V : Type}

/-! ## Not done exactly when something is due -/

def Out.Good (a : Out V) : Prop := a.done = a.due.isEmpty

theorem andThen_good {a : Out V} {f : Board V → Out V} (ha : a.Good) (hf : ∀ D, (f D).Good) :
    (a.andThen f).Good := by
  have h := hf a.adds
  unfold Out.Good Out.andThen at *
  cases hd : a.done <;> simp_all

theorem stepOut_good (E : Ended V) (id : Sid) (n : Name) (Rc Pc Rs Ps : List Name) (C : Board V) :
    (stepOut E id n Rc Pc Rs Ps C).Good := by
  unfold stepOut Out.Good; split
  · split <;> rfl
  · rfl

theorem flowOut_good (id : Sid) (n : Name) (R P : List Name) {inner : Board V → Out V} (C : Board V)
    (h : ∀ D, (inner D).Good) : (flowOut id n R P inner C).Good := by
  have h := h (restrict R C)
  unfold flowOut Out.Good at *
  cases hd : (inner (restrict R C)).done <;> split <;> simp_all

theorem rounds_good {f : Nat → Board V → Out V} (h : ∀ j D, (f j D).Good) :
    ∀ (k j : Nat) (C : Board V), (rounds f k j C).Good
  | 0, _, _ => rfl
  | k + 1, j, C => andThen_good (h j C) (fun _ => rounds_good h k (j + 1) _)

theorem parOut_good {a b : Out V} (ha : a.Good) (hb : b.Good) : (parOut a b).Good := by
  unfold parOut Out.Good at *
  cases h1 : a.done <;> cases h2 : b.done <;> simp_all

theorem walk_good (E : Ended V) (B : Body) :
    ∀ (pre : Sid) (rs : List Nat) (C : Board V), (walk E B pre rs C).Good := by
  induction B with
  | nil => intros; rfl
  | step n Rc Pc Rs Ps k ih => intros; exact andThen_good (stepOut_good ..) (fun _ => ih ..)
  | flow n R P I B k ihB ih =>
    intros; exact andThen_good (flowOut_good _ _ _ _ _ (fun _ => ihB ..)) (fun _ => ih ..)
  | loop n K B k ihB ih =>
    intros; exact andThen_good (rounds_good (fun _ _ => ihB ..) _ _ _) (fun _ => ih ..)
  | par ns l r k ihl ihr ih =>
    intros; exact andThen_good (parOut_good (ihl ..) (ihr ..)) (fun _ => ih ..)

/-- **Never stuck.** A run that is not done has a step due. -/
theorem never_stuck (E : Ended V) (B : Body) (pre : Sid) (rs : List Nat) (C : Board V)
    (h : (walk E B pre rs C).done = false) : ∃ d, d ∈ (walk E B pre rs C).due := by
  have g := walk_good E B pre rs C
  unfold Out.Good at g
  cases hd : (walk E B pre rs C).due with
  | nil => simp [hd, h] at g
  | cons d ds => exact ⟨d, by simp⟩

theorem done_iff (E : Ended V) (B : Body) (pre : Sid) (rs : List Nat) (C : Board V) :
    (walk E B pre rs C).done = true ↔ (walk E B pre rs C).due = [] := by
  rw [walk_good E B pre rs C, List.isEmpty_iff]

/-! ## More steps ending changes nothing that was settled -/

/-- `E'` has every ending `E` has. -/
def Extends (E E' : Ended V) : Prop := ∀ s a, E s = some a → E' s = some a

/-- What was done is the same, and what was due and has not ended is still due, with the same
frames. -/
def Out.Keeps (E' : Ended V) (a a' : Out V) : Prop :=
  (a.done = true → a' = a) ∧ ∀ d ∈ a.due, E' d.id = none → d ∈ a'.due

theorem andThen_keeps {E' : Ended V} {a a' : Out V} {f f' : Board V → Out V}
    (ha : a.Keeps E' a') (hf : ∀ D, (f D).Keeps E' (f' D)) :
    (a.andThen f).Keeps E' (a'.andThen f') := by
  obtain ⟨h1, h2⟩ := ha
  cases hd : a.done
  · have e : a.andThen f = a := by simp [Out.andThen, hd]
    rw [e]
    refine ⟨by simp [hd], fun d hm hn => ?_⟩
    have := h2 d hm hn
    unfold Out.andThen; split <;> simp [this]
  · have := h1 hd; subst this
    obtain ⟨g1, g2⟩ := hf a'.adds
    simp only [Out.andThen, hd, ite_true]
    refine ⟨fun h => by simp [g1 h], fun d hm hn => ?_⟩
    simp only [List.mem_append] at hm ⊢
    exact hm.imp id (fun h => g2 d h hn)

theorem stepOut_keeps {E E' : Ended V} (hE : Extends E E') (id : Sid) (n : Name)
    (Rc Pc Rs Ps : List Name) (C : Board V) :
    (stepOut E id n Rc Pc Rs Ps C).Keeps E' (stepOut E' id n Rc Pc Rs Ps C) := by
  unfold stepOut
  split
  · cases h : E id with
    | some a => simp [hE _ _ h, Out.Keeps]
    | none =>
      refine ⟨by simp, fun d hm hn => ?_⟩
      simp at hm; subst hm; simp at hn; simp [hn]
  · simp [Out.Keeps]

theorem flowOut_keeps {E' : Ended V} (id : Sid) (n : Name) (R P : List Name)
    {f f' : Board V → Out V} (C : Board V) (hg : ∀ D, (f' D).Good)
    (h : ∀ D, (f D).Keeps E' (f' D)) :
    (flowOut id n R P f C).Keeps E' (flowOut id n R P f' C) := by
  obtain ⟨h1, h2⟩ := h (restrict R C)
  have g := hg (restrict R C)
  unfold flowOut
  split
  · cases hd : (f (restrict R C)).done
    · refine ⟨by simp [hd], fun d hm hn => ?_⟩
      simp [hd] at hm
      have hm' := h2 d hm hn
      have : (f' (restrict R C)).done = false := by
        rw [g]; cases hx : (f' (restrict R C)).due <;> simp_all
      simp [this, hm']
    · simp [h1 hd, hd, Out.Keeps]
  · simp [Out.Keeps]

theorem rounds_keeps {E' : Ended V} {f f' : Nat → Board V → Out V}
    (h : ∀ j D, (f j D).Keeps E' (f' j D)) :
    ∀ (k j : Nat) (C : Board V), (rounds f k j C).Keeps E' (rounds f' k j C)
  | 0, _, _ => by simp [rounds, Out.Keeps, Out.empty]
  | k + 1, j, C => andThen_keeps (h j C) (fun _ => rounds_keeps h k (j + 1) _)

theorem parOut_keeps {E' : Ended V} {a a' b b' : Out V} (ga : a'.Good) (gb : b'.Good)
    (ha : a.Keeps E' a') (hb : b.Keeps E' b') : (parOut a b).Keeps E' (parOut a' b') := by
  obtain ⟨a1, a2⟩ := ha
  obtain ⟨b1, b2⟩ := hb
  unfold Out.Good at ga gb
  cases hd : (a.done && b.done)
  · refine ⟨by simp [parOut, hd], fun d hm hn => ?_⟩
    simp only [parOut, hd, Bool.false_eq_true, ite_false, List.mem_append] at hm
    have hm' : d ∈ a'.due ∨ d ∈ b'.due := hm.imp (a2 d · hn) (b2 d · hn)
    have hx : (a'.done && b'.done) = false := by
      rw [ga, gb]
      rcases hm' with h | h
      · cases hq : a'.due <;> simp_all
      · cases hq : b'.due <;> simp_all
    simp only [parOut, hx, Bool.false_eq_true, ite_false, List.mem_append]
    exact hm'
  · simp only [Bool.and_eq_true] at hd
    simp [a1 hd.1, b1 hd.2, Out.Keeps, parOut, hd]

theorem walk_keeps {E E' : Ended V} (hE : Extends E E') (B : Body) :
    ∀ (pre : Sid) (rs : List Nat) (C : Board V),
      (walk E B pre rs C).Keeps E' (walk E' B pre rs C) := by
  induction B with
  | nil => intros; simp [walk, Out.Keeps, Out.empty]
  | step n Rc Pc Rs Ps k ih => intros; exact andThen_keeps (stepOut_keeps hE ..) (fun _ => ih ..)
  | flow n R P I B k ihB ih =>
    intros
    exact andThen_keeps (flowOut_keeps _ _ _ _ _ (fun _ => walk_good ..) (fun _ => ihB ..))
      (fun _ => ih ..)
  | loop n K B k ihB ih =>
    intros; exact andThen_keeps (rounds_keeps (fun _ _ => ihB ..) _ _ _) (fun _ => ih ..)
  | par ns l r k ihl ihr ih =>
    intros
    exact andThen_keeps (parOut_keeps (walk_good ..) (walk_good ..) (ihl ..) (ihr ..))
      (fun _ => ih ..)

/-- **What is due stays due**, handed the same frames, whatever else ends meanwhile. -/
theorem due_stable {E E' : Ended V} (hE : Extends E E') {B : Body} {pre : Sid} {rs : List Nat}
    {C : Board V} {d : Due V} (h : d ∈ (walk E B pre rs C).due) (hn : E' d.id = none) :
    d ∈ (walk E' B pre rs C).due :=
  (walk_keeps hE B pre rs C).2 d h hn

/-- **Order does not matter.** Two finished runs of a flow in which no step ended two ways have
the same board. A run is its answers: nothing else about it can be told from what it leaves. -/
theorem same_answers {E E' : Ended V} {B : Body} {pre : Sid} {rs : List Nat} {C : Board V}
    (hd : (walk E B pre rs C).done = true) (hd' : (walk E' B pre rs C).done = true)
    (h : ∀ s a a', E s = some a → E' s = some a' → a = a') :
    walk E B pre rs C = walk E' B pre rs C := by
  let U : Ended V := fun s => (E s).or (E' s)
  have h1 : Extends E U := fun s a hs => by simp [U, hs]
  have h2 : Extends E' U := fun s a hs => by
    cases he : E s with
    | none => simp [U, he, hs]
    | some b => simp [U, he, h s b a he hs]
  rw [← (walk_keeps h1 B pre rs C).1 hd, ← (walk_keeps h2 B pre rs C).1 hd']

/-! ## The board only grows -/

theorem andThen_prefix {E' : Ended V} {a a' : Out V} {f f' : Board V → Out V}
    (hk : a.Keeps E' a') (ha : a.adds <+: a'.adds) (hf : ∀ D, (f D).adds <+: (f' D).adds) :
    (a.andThen f).adds <+: (a'.andThen f').adds := by
  cases hd : a.done
  · have e : a.andThen f = a := by simp [Out.andThen, hd]
    rw [e]
    refine ha.trans ?_
    unfold Out.andThen; split
    · exact List.prefix_append ..
    · exact List.prefix_refl _
  · have := hk.1 hd; subst this
    simp only [Out.andThen, hd, ite_true]
    exact (List.prefix_append_right_inj _).mpr (hf _)

/-- **The board only grows.** As more steps end, frames are added after the ones there, and none
is changed, moved or taken back. So a frame may be shown to others the moment it lands. -/
theorem walk_prefix {E E' : Ended V} (hE : Extends E E') (B : Body) :
    ∀ (pre : Sid) (rs : List Nat) (C : Board V),
      (walk E B pre rs C).adds <+: (walk E' B pre rs C).adds := by
  have whole : ∀ {a a' : Out V}, a.Keeps E' a' → (a.done = false → a.adds = []) →
      a.adds <+: a'.adds := by
    intro a a' hk h
    cases hd : a.done
    · rw [h hd]; exact List.nil_prefix
    · rw [hk.1 hd]; exact List.prefix_refl _
  induction B with
  | nil => intros; exact List.prefix_refl _
  | step n Rc Pc Rs Ps k ih =>
    intros
    refine andThen_prefix (stepOut_keeps hE ..) (whole (stepOut_keeps hE ..) ?_) (fun _ => ih ..)
    unfold stepOut; split
    · split <;> simp
    · simp
  | flow n R P I B k ihB ih =>
    intro pre rs C
    have hk := flowOut_keeps (V := V) (E' := E') (f := walk E B (pre ++ [(n, rs)]) [])
      (f' := walk E' B (pre ++ [(n, rs)]) []) (pre ++ [(n, rs)]) n R P C
      (fun _ => walk_good ..) (fun _ => walk_keeps hE ..)
    refine andThen_prefix hk (whole hk ?_) (fun _ => ih ..)
    unfold flowOut; split
    · dsimp only; split <;> simp
    · simp
  | loop n K B k ihB ih =>
    intro pre rs C
    have go : ∀ (m j : Nat) (C : Board V),
        (rounds (fun j => walk E B pre (rs ++ [j])) m j C).adds <+:
          (rounds (fun j => walk E' B pre (rs ++ [j])) m j C).adds := by
      intro m
      induction m with
      | zero => intros; exact List.prefix_refl _
      | succ m im => intros; exact andThen_prefix (walk_keeps hE ..) (ihB ..) (fun _ => im ..)
    exact andThen_prefix (rounds_keeps (fun _ _ => walk_keeps hE ..) _ _ _) (go ..) (fun _ => ih ..)
  | par ns l r k ihl ihr ih =>
    intro pre rs C
    have hk := parOut_keeps (walk_good ..) (walk_good ..) (walk_keeps hE l pre rs C)
      (walk_keeps hE r pre rs C)
    refine andThen_prefix hk (whole hk ?_) (fun _ => ih ..)
    unfold parOut; split <;> simp

/-! ## Where due steps come from -/

theorem due_site {E : Ended V} (B : Body) :
    ∀ (pre : Sid) (rs : List Nat) (C : Board V), ∀ d ∈ (walk E B pre rs C).due,
      E d.id = none ∧ (⟨d.id, d.Pc, d.Ps⟩ : Site) ∈ sites B pre rs := by
  have split : ∀ {a : Out V} {f : Board V → Out V} {d : Due V},
      d ∈ (a.andThen f).due → d ∈ a.due ∨ d ∈ (f a.adds).due := by
    intro a f d h; unfold Out.andThen at h; split at h
    · simpa using h
    · exact Or.inl h
  induction B with
  | nil => intro pre rs C d h; simp [walk, Out.empty] at h
  | step n Rc Pc Rs Ps k ih =>
    intro pre rs C d h
    rcases split h with h | h
    · unfold stepOut at h
      split at h
      · split at h
        · simp at h
        · simp at h; subst h; simp [sites, *]
      · simp at h
    · obtain ⟨a, b⟩ := ih _ _ _ d h; exact ⟨a, by simp [sites, b]⟩
  | flow n R P I B k ihB ih =>
    intro pre rs C d h
    rcases split h with h | h
    · unfold flowOut at h
      split at h
      · dsimp only at h
        split at h
        · simp at h
        · obtain ⟨a, b⟩ := ihB _ _ _ d h; exact ⟨a, by simp [sites, b]⟩
      · simp at h
    · obtain ⟨a, b⟩ := ih _ _ _ d h; exact ⟨a, by simp [sites, b]⟩
  | loop n K B k ihB ih =>
    intro pre rs C d h
    rcases split h with h | h
    · have go : ∀ (m j : Nat) (C : Board V),
          d ∈ (rounds (fun j => walk E B pre (rs ++ [j])) m j C).due →
          ∃ i ∈ List.range' j m, E d.id = none ∧
            (⟨d.id, d.Pc, d.Ps⟩ : Site) ∈ sites B pre (rs ++ [i]) := by
        intro m
        induction m with
        | zero => intro j C h; simp [rounds, Out.empty] at h
        | succ m im =>
          intro j C h
          rcases split h with h | h
          · exact ⟨j, by simp [List.range'_succ], ihB _ _ _ d h⟩
          · obtain ⟨i, hi, r⟩ := im _ _ h
            exact ⟨i, by simp only [List.range'_succ, List.mem_cons]; exact Or.inr hi, r⟩
      obtain ⟨i, hi, a, b⟩ := go K 1 C h
      refine ⟨a, ?_⟩
      simp only [sites, List.mem_append, List.mem_flatMap]
      exact Or.inl ⟨i, hi, b⟩
    · obtain ⟨a, b⟩ := ih _ _ _ d h; exact ⟨a, by simp [sites, b]⟩
  | par ns l r k ihl ihr ih =>
    intro pre rs C d h
    rcases split h with h | h
    · unfold parOut at h
      split at h
      · simp at h
      · simp only [List.mem_append] at h
        rcases h with h | h
        · obtain ⟨a, b⟩ := ihl _ _ _ d h; exact ⟨a, by simp [sites, b]⟩
        · obtain ⟨a, b⟩ := ihr _ _ _ d h; exact ⟨a, by simp [sites, b]⟩
    · obtain ⟨a, b⟩ := ih _ _ _ d h; exact ⟨a, by simp [sites, b]⟩

/-- A step is due in one place only: the due steps stand in the order of the flow's places. -/
theorem due_sublist (E : Ended V) (B : Body) : ∀ (pre : Sid) (rs : List Nat) (C : Board V),
    ((walk E B pre rs C).due.map (·.id)).Sublist ((sites B pre rs).map (·.id)) := by
  have join : ∀ {a : Out V} {f : Board V → Out V} {X Y : List Site},
      (a.due.map (·.id)).Sublist (X.map (·.id)) →
      ((f a.adds).due.map (·.id)).Sublist (Y.map (·.id)) →
      ((a.andThen f).due.map (·.id)).Sublist ((X ++ Y).map (·.id)) := by
    intro a f X Y h1 h2
    rw [List.map_append]
    unfold Out.andThen; split
    · simpa using h1.append h2
    · exact h1.trans (List.sublist_append_left ..)
  induction B with
  | nil => intros; simp [walk, Out.empty]
  | step n Rc Pc Rs Ps k ih =>
    intro pre rs C
    refine join (X := [⟨pre ++ [(n, rs)], Pc, Ps⟩]) ?_ (ih ..)
    unfold stepOut; split
    · split <;> simp
    · simp
  | flow n R P I B k ihB ih =>
    intro pre rs C
    refine join ?_ (ih ..)
    unfold flowOut; split
    · dsimp only; split
      · simp
      · exact ihB ..
    · simp
  | loop n K B k ihB ih =>
    intro pre rs C
    refine join ?_ (ih ..)
    have go : ∀ (m j : Nat) (C : Board V),
        ((rounds (fun j => walk E B pre (rs ++ [j])) m j C).due.map (·.id)).Sublist
          (((List.range' j m).flatMap (fun j => sites B pre (rs ++ [j]))).map (·.id)) := by
      intro m
      induction m with
      | zero => intros; simp [rounds, Out.empty]
      | succ m im =>
        intro j C
        rw [List.range'_succ, List.flatMap_cons]
        exact join (ihB ..) (im ..)
    exact go K 1 C
  | par ns l r k ihl ihr ih =>
    intro pre rs C
    refine join ?_ (ih ..)
    rw [List.map_append]
    unfold parOut; split
    · simp
    · simpa using (ihl pre rs C).append (ihr pre rs C)

end Slick
