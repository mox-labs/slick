import Composition.Promise
/-!
# What an empty list of problems says, and what a flow that passes delivers
-/
set_option autoImplicit false
namespace Slick
variable {V : Type}

/-! ## Reading the problems -/

theorem missing_nil {X A : List Name} : missing X A = [] ↔ X ⊆ A := by
  simp [missing, List.filter_eq_nil_iff, List.subset_def]

theorem report_nil {c : String} {n : Name} {l : List Name} : report c n l = [] ↔ l = [] := by
  unfold report; cases l <;> simp

theorem reportIf_nil {b : Bool} {c : String} {n : Name} : reportIf b c n = [] ↔ b = false := by
  unfold reportIf; cases b <;> simp

theorem repeated_nil : ∀ (l seen : List Name), repeated seen l = [] → l.Nodup ∧ ∀ x ∈ l, x ∉ seen
  | [], _, _ => by simp
  | n :: l, seen, h => by
    simp only [repeated, List.append_eq_nil_iff] at h
    obtain ⟨h1, h2⟩ := h
    have hn : n ∉ seen := by intro hc; simp [hc] at h1
    obtain ⟨g1, g2⟩ := repeated_nil l _ h2
    refine ⟨List.nodup_cons.mpr ⟨fun hm => g2 n hm (by simp), g1⟩, fun x hx => ?_⟩
    rcases List.mem_cons.mp hx with rfl | hx
    · exact hn
    · exact fun hs => g2 x hx (by simp [hs])

/-- In every flow used as a step, at any depth, no two steps have one name. -/
def Distinct : Body → Prop
  | .nil => True
  | .step _ _ _ _ _ k => Distinct k
  | .flow _ _ _ _ B k => (stepNames B).Nodup ∧ Distinct B ∧ Distinct k
  | .loop _ _ B k => Distinct B ∧ Distinct k
  | .par _ l r k => Distinct l ∧ Distinct r ∧ Distinct k

/-- Every step provides something, and achieves only conditions of its own flow's index. -/
def Stated : Body → List Name → Prop
  | .nil, _ => True
  | .step _ _ Pc _ Ps k, I => (Pc ≠ [] ∨ Ps ≠ []) ∧ Ps ⊆ I ∧ Stated k I
  | .flow _ _ _ I' B k, I => Stated B I' ∧ Stated k I
  | .loop _ _ B k, I => Stated B I ∧ Stated k I
  | .par _ l r k, I => Stated l I ∧ Stated r I ∧ Stated k I

theorem bodyProbs_nil (B : Body) : ∀ (I A : List Name), bodyProbs B I A = [] →
    Fed B A ∧ Sound B ∧ Distinct B ∧ Stated B I := by
  induction B with
  | nil => intros; simp [Fed, Sound, Distinct, Stated]
  | step n Rc Pc Rs Ps k ih =>
    intro I A h
    simp only [bodyProbs, List.append_eq_nil_iff, report_nil, reportIf_nil, missing_nil] at h
    obtain ⟨⟨⟨h1, h2⟩, h3⟩, h4⟩ := h
    obtain ⟨a, b, c, d⟩ := ih _ _ h4
    refine ⟨⟨h1, a⟩, b, c, ?_, h3, d⟩
    cases Pc <;> cases Ps <;> simp_all
  | flow n R P I' B k ihB ih =>
    intro I A h
    simp only [bodyProbs, List.append_eq_nil_iff, report_nil, reportIf_nil, missing_nil,
      Bool.not_eq_false', Bool.and_eq_true, List.isEmpty_iff] at h
    obtain ⟨⟨h1, ⟨⟨⟨h2, h3⟩, _⟩, h4⟩, _⟩, h6⟩ := h
    obtain ⟨a, b, c, d⟩ := ih _ _ h6
    obtain ⟨a', b', c', d'⟩ := ihB _ _ h3
    exact ⟨⟨h1, a', a⟩, ⟨h4, b', b⟩, ⟨(repeated_nil _ _ h2).1, c', c⟩, d', d⟩
  | loop n K B k ihB ih =>
    intro I A h
    simp only [bodyProbs, List.append_eq_nil_iff, reportIf_nil] at h
    obtain ⟨⟨h1, h2⟩, h3⟩ := h
    obtain ⟨a, b, c, d⟩ := ih _ _ h3
    obtain ⟨a', b', c', d'⟩ := ihB _ _ h2
    exact ⟨⟨a', a⟩, ⟨by simp at h1; omega, b', b⟩, ⟨c', c⟩, d', d⟩
  | par ns l r k ihl ihr ih =>
    intro I A h
    simp only [bodyProbs, List.append_eq_nil_iff] at h
    obtain ⟨⟨h1, h2⟩, h3⟩ := h
    obtain ⟨a, b, c, d⟩ := ih _ _ h3
    obtain ⟨a', b', c', d'⟩ := ihl _ _ h1
    obtain ⟨a'', b'', c'', d''⟩ := ihr _ _ h2
    exact ⟨⟨a', a'', a⟩, ⟨b', b'', b⟩, ⟨c', c'', c⟩, d', d'', d⟩

structure Passes (R P I : List Name) (B : Body) : Prop where
  fed : Fed B R
  sound : Sound B
  names : (stepNames B).Nodup
  distinct : Distinct B
  stated : Stated B I
  provides : P ≠ []
  exports : P ⊆ out B
  uses : R ⊆ req B

/-- **What the check checks.** -/
theorem check_nil {R P I : List Name} {B : Body} (h : check R P I B = []) : Passes R P I B := by
  simp only [check, List.append_eq_nil_iff, List.map_eq_nil_iff, report_nil, reportIf_nil,
    missing_nil] at h
  obtain ⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩ := h
  obtain ⟨a, b, c, d⟩ := bodyProbs_nil _ _ _ h2
  exact ⟨a, b, (repeated_nil _ _ h1).1, c, d, by simpa using h3, h4, h5⟩

/-! ## Every place a step can be handed out has its own id -/

theorem site_id (B : Body) : ∀ (pre : Sid) (rs : List Nat), ∀ σ ∈ sites B pre rs,
    ∃ n ∈ stepNames B, ∃ rs' tl, σ.id = pre ++ (n, rs ++ rs') :: tl := by
  induction B with
  | nil => intro _ _ σ h; simp [sites] at h
  | step n Rc Pc Rs Ps k ih =>
    intro pre rs σ h
    simp only [sites, List.mem_cons] at h
    rcases h with rfl | h
    · exact ⟨n, by simp [stepNames], [], [], by simp⟩
    · obtain ⟨m, hm, r⟩ := ih _ _ σ h; exact ⟨m, by simp [stepNames, hm], r⟩
  | flow n R P I B k ihB ih =>
    intro pre rs σ h
    simp only [sites, List.mem_append] at h
    rcases h with h | h
    · obtain ⟨m, _, rs', tl, e⟩ := ihB _ _ σ h
      exact ⟨n, by simp [stepNames], [], (m, rs') :: tl, by simp [e]⟩
    · obtain ⟨m, hm, r⟩ := ih _ _ σ h; exact ⟨m, by simp [stepNames, hm], r⟩
  | loop n K B k ihB ih =>
    intro pre rs σ h
    simp only [sites, List.mem_append, List.mem_flatMap] at h
    rcases h with ⟨j, _, h⟩ | h
    · obtain ⟨m, hm, rs', tl, e⟩ := ihB _ _ σ h
      exact ⟨m, by simp [stepNames, hm], j :: rs', tl, by simp [e]⟩
    · obtain ⟨m, hm, r⟩ := ih _ _ σ h; exact ⟨m, by simp [stepNames, hm], r⟩
  | par ns l r k ihl ihr ih =>
    intro pre rs σ h
    simp only [sites, List.mem_append] at h
    rcases h with (h | h) | h
    · obtain ⟨m, hm, r⟩ := ihl _ _ σ h; exact ⟨m, by simp [stepNames, hm], r⟩
    · obtain ⟨m, hm, r⟩ := ihr _ _ σ h; exact ⟨m, by simp [stepNames, hm], r⟩
    · obtain ⟨m, hm, r⟩ := ih _ _ σ h; exact ⟨m, by simp [stepNames, hm], r⟩

def ids (l : List Site) : List Sid := l.map (·.id)

theorem apart {X Y : Body} {pre : Sid} {rs : List Nat}
    (h : ∀ a ∈ stepNames X, ∀ b ∈ stepNames Y, a ≠ b) :
    ∀ a ∈ ids (sites X pre rs), ∀ b ∈ ids (sites Y pre rs), a ≠ b := by
  intro a ha b hb e
  simp only [ids, List.mem_map] at ha hb
  obtain ⟨σ, hσ, rfl⟩ := ha
  obtain ⟨τ, hτ, rfl⟩ := hb
  obtain ⟨m, hm, _, _, e1⟩ := site_id X _ _ σ hσ
  obtain ⟨m', hm', _, _, e2⟩ := site_id Y _ _ τ hτ
  rw [e1, e2] at e
  have := List.append_cancel_left e
  simp only [List.cons.injEq, Prod.mk.injEq] at this
  exact h m hm m' hm' this.1.1

/-- **One id, one place.** -/
theorem ids_nodup (B : Body) : ∀ (pre : Sid) (rs : List Nat), (stepNames B).Nodup → Distinct B →
    (ids (sites B pre rs)).Nodup := by
  have join : ∀ {a b : List Sid}, a.Nodup → b.Nodup → (∀ x ∈ a, ∀ y ∈ b, x ≠ y) → (a ++ b).Nodup :=
    fun h1 h2 h3 => List.nodup_append.mpr ⟨h1, h2, h3⟩
  induction B with
  | nil => intros; simp [ids, sites]
  | step n Rc Pc Rs Ps k ih =>
    intro pre rs hn hd
    simp only [stepNames, List.nodup_cons] at hn
    simp only [ids, sites, List.map_cons, List.nodup_cons]
    refine ⟨fun hm => ?_, ih _ _ hn.2 hd⟩
    obtain ⟨σ, hσ, e⟩ := List.mem_map.mp hm
    obtain ⟨m, hm, _, _, e1⟩ := site_id k _ _ σ hσ
    rw [e1] at e
    have := List.append_cancel_left e
    simp only [List.cons.injEq, Prod.mk.injEq] at this
    exact hn.1 (this.1.1 ▸ hm)
  | flow n R P I B k ihB ih =>
    intro pre rs hn hd
    simp only [stepNames, List.nodup_cons] at hn
    simp only [ids, sites, List.map_append]
    refine join (ihB _ _ hd.1 hd.2.1) (ih _ _ hn.2 hd.2.2) (fun a ha b hb e => ?_)
    obtain ⟨σ, hσ, rfl⟩ := List.mem_map.mp ha
    obtain ⟨τ, hτ, rfl⟩ := List.mem_map.mp hb
    obtain ⟨_, _, _, _, e1⟩ := site_id B _ _ σ hσ
    obtain ⟨m, hm, _, _, e2⟩ := site_id k _ _ τ hτ
    rw [e1, e2, List.append_assoc] at e
    have := List.append_cancel_left e
    simp only [List.singleton_append, List.cons.injEq, Prod.mk.injEq] at this
    exact hn.1 (this.1.1 ▸ hm)
  | loop n K B k ihB ih =>
    intro pre rs hn hd
    simp only [stepNames, List.nodup_cons, List.nodup_append] at hn
    obtain ⟨_, hB, hk, hx⟩ := hn
    simp only [ids, sites, List.map_append]
    refine join ?_ (ih _ _ hk hd.2) (fun a ha b hb e => ?_)
    · rw [List.map_flatMap]
      have go : ∀ (l : List Nat), l.Nodup →
          (l.flatMap (fun j => (sites B pre (rs ++ [j])).map (·.id))).Nodup := by
        intro l
        induction l with
        | nil => simp
        | cons j l il =>
          intro hl
          simp only [List.nodup_cons] at hl
          rw [List.flatMap_cons]
          refine join (ihB _ _ hB hd.1) (il hl.2) (fun a ha b hb e => ?_)
          obtain ⟨σ, hσ, rfl⟩ := List.mem_map.mp ha
          obtain ⟨i, hi, hb⟩ := List.mem_flatMap.mp hb
          obtain ⟨τ, hτ, rfl⟩ := List.mem_map.mp hb
          obtain ⟨_, _, _, _, e1⟩ := site_id B _ _ σ hσ
          obtain ⟨_, _, _, _, e2⟩ := site_id B _ _ τ hτ
          rw [e1, e2] at e
          have := List.append_cancel_left e
          simp only [List.append_assoc, List.singleton_append, List.cons.injEq, Prod.mk.injEq] at this
          have := List.append_cancel_left this.1.2
          simp only [List.cons.injEq] at this
          exact hl.1 (this.1 ▸ hi)
      exact go _ (List.nodup_range' ..)
    · obtain ⟨σ, hσ, rfl⟩ := List.mem_map.mp ha
      obtain ⟨τ, hτ, rfl⟩ := List.mem_map.mp hb
      obtain ⟨j, _, hσ⟩ := List.mem_flatMap.mp hσ
      obtain ⟨m, hm, _, _, e1⟩ := site_id B _ _ σ hσ
      obtain ⟨m', hm', _, _, e2⟩ := site_id k _ _ τ hτ
      rw [e1, e2] at e
      have := List.append_cancel_left e
      simp only [List.cons.injEq, Prod.mk.injEq] at this
      exact hx m hm m' hm' this.1.1
  | par ns l r k ihl ihr ih =>
    intro pre rs hn hd
    simp only [stepNames, List.nodup_append, List.mem_append] at hn
    obtain ⟨⟨⟨_, hl, _⟩, hr, h1⟩, hk, h2⟩ := hn
    simp only [ids, sites, List.map_append]
    refine join (join (ihl _ _ hl hd.1) (ihr _ _ hr hd.2.1)
      (apart (fun a ha b hb => h1 a (Or.inr ha) b hb))) (ih _ _ hk hd.2.2) (fun a ha b hb => ?_)
    rcases List.mem_append.mp ha with ha | ha
    · exact apart (fun a ha b hb => h2 a (Or.inl (Or.inr ha)) b hb) a ha b hb
    · exact apart (fun a ha b hb => h2 a (Or.inr ha) b hb) a ha b hb

theorem site_unique {l : List Site} (h : (ids l).Nodup) {σ τ : Site} (hσ : σ ∈ l) (hτ : τ ∈ l)
    (e : σ.id = τ.id) : σ = τ := by
  induction l with
  | nil => simp at hσ
  | cons x l ih =>
    simp only [ids, List.map_cons, List.nodup_cons, List.mem_map, not_exists, not_and] at h
    rcases List.mem_cons.mp hσ with h1 | h1 <;> rcases List.mem_cons.mp hτ with h2 | h2
    · rw [h1, h2]
    · subst h1; exact absurd e.symm (h.1 τ h2)
    · subst h2; exact absurd e (h.1 σ h1)
    · exact ih h.2 h1 h2

/-! ## What a flow that passes delivers -/

/-- **Delivery.** In a run of a flow that passes, as long as no step is skipped and each writes
what its command declares, no step is passed over, and at the end everything it provides is there. -/
theorem delivers {R P I : List Name} {B : Body} (h : check R P I B = []) {E : Ended V} {C : Board V}
    (hC : R ⊆ names C) (hw : Whole E (sites B [] [])) :
    (walk E B [] [] C).missed = [] ∧
      ((walk E B [] [] C).done = true → P ⊆ names (walk E B [] [] C).adds) := by
  have p := check_nil h
  obtain ⟨a, b⟩ := whole_delivers B [] [] C R p.fed p.sound hC hw
  exact ⟨a, fun hd t ht => b hd (p.exports ht)⟩

/-- **Nothing is missing without a cause.** If a flow that passes hands back less than it
provides, or passes a step over, then some step ended by being skipped, or without writing
something its command declares. The fault is never in the wiring. `run_of_passing` adds that the
step was handed out. -/
theorem cause {R P I : List Name} {B : Body} (h : check R P I B = []) {E : Ended V} {C : Board V}
    (hC : R ⊆ names C) (hd : (walk E B [] [] C).done = true)
    (hm : (walk E B [] [] C).missed ≠ [] ∨ ¬ P ⊆ names (walk E B [] [] C).adds) :
    ∃ σ ∈ sites B [] [], ∃ a, E σ.id = some a ∧ (a.skipped ∨ ∃ t ∈ σ.Pc, t ∉ a.data) := by
  apply Classical.byContradiction
  intro hn
  have hw : Whole E (sites B [] []) := by
    intro σ hσ a ha
    refine ⟨fun e => hn ⟨σ, hσ, a, ha, Or.inl e⟩, fun t ht => ?_⟩
    apply Classical.byContradiction
    exact fun hx => hn ⟨σ, hσ, a, ha, Or.inr ⟨t, ht, hx⟩⟩
  obtain ⟨a, b⟩ := delivers h hC hw
  exact hm.elim (fun f => f a) (fun f => f (b hd))

/-- **The least it delivers.** `least` ends each step with only what that step is sure to write,
or skips it if it can fail. Whatever that run delivers, every run that does at least as much
delivers too. -/
theorem at_least {least E : Ended V} (hu : Under least E) (B : Body) (C : Board V)
    (h : (walk least B [] [] C).done = true) (h' : (walk E B [] [] C).done = true) :
    names (walk least B [] [] C).adds ⊆ names (walk E B [] [] C).adds :=
  monotone hu B [] [] C C (fun _ h => h) h h'

/-- Every step completes and writes all its command declares. -/
def allWrite (l : List Site) : Ended V := fun s =>
  (l.find? (fun σ => σ.id == s)).map (fun σ => .wrote (σ.Pc.map (·, none)))

theorem allWrite_at {l : List Site} (h : (ids l).Nodup) {σ : Site} (hσ : σ ∈ l) :
    (allWrite l : Ended V) σ.id = some (.wrote (σ.Pc.map (·, none))) := by
  unfold allWrite
  cases hf : l.find? (fun τ => τ.id == σ.id) with
  | none => have := List.find?_eq_none.mp hf σ hσ; simp at this
  | some τ =>
    have e : τ.id = σ.id := by simpa using List.find?_some hf
    rw [site_unique h (List.mem_of_find?_eq_some hf) hσ e]; rfl

/-- **The check is exact about wiring.** With names distinct, loops of at least a round and
nested flows that have what they export, a flow's steps are all fed exactly when some run of it
passes no step over. So `not-fed` never refuses a flow that could have run whole. -/
theorem fed_iff {B : Body} {R : List Name} {C : Board V} (hn : (stepNames B).Nodup)
    (hd : Distinct B) (hs : Sound B) (h1 : R ⊆ names C) (h2 : names C ⊆ R) :
    Fed B R ↔ ∃ E : Ended V, Honest E (sites B [] []) ∧ (walk E B [] [] C).done = true ∧
      (walk E B [] [] C).missed = [] := by
  constructor
  · intro hf
    have nd := ids_nodup B [] [] hn hd
    have data : ∀ (l : List Name), (Ans.wrote (V := V) (l.map (·, none))).data = l := by
      intro l; simp [Ans.data, Function.comp_def]
    refine ⟨allWrite (sites B [] []), fun σ hσ a ha => ?_, ?_, ?_⟩
    · rw [allWrite_at nd hσ] at ha; cases ha; rw [data]; exact fun _ h => h
    · rw [done_iff]
      cases hx : (walk (allWrite (sites B [] [])) B [] [] C).due with
      | nil => rfl
      | cons d ds =>
        obtain ⟨a, b⟩ := due_site B [] [] C d (by rw [hx]; simp)
        rw [allWrite_at nd b] at a; simp at a
    · refine (whole_delivers B [] [] C R hf hs h1 (fun σ hσ a ha => ?_)).1
      rw [allWrite_at nd hσ] at ha; cases ha; exact ⟨by simp, by rw [data]; exact fun _ h => h⟩
  · rintro ⟨E, hh, hd, hm⟩
    exact fed_of_run B [] [] C R hs h2 hh hd hm

end Slick
