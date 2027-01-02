import Composition.Walk
/-!
# What the check promises, whatever the components do
-/
set_option autoImplicit false
namespace Slick
variable {V : Type}

/-! ## Boards and answers -/

theorem names_append (C D : Board V) : names (C ++ D) = names C ++ names D := by simp [names]

theorem ready_iff {R : List Name} {C : Board V} : ready R C = true ↔ R ⊆ names C := by
  simp [ready, has, List.subset_def]

theorem mem_names_restrict {R : List Name} {C : Board V} {t : Name} :
    t ∈ names (restrict R C) ↔ t ∈ R ∧ t ∈ names C := by
  simp only [names, restrict, List.mem_map, List.mem_filter, List.contains_iff_mem]
  constructor
  · rintro ⟨f, ⟨a, b⟩, rfl⟩; exact ⟨b, f, a, rfl⟩
  · rintro ⟨h, f, a, rfl⟩; exact ⟨f, ⟨a, h⟩, rfl⟩

theorem names_rename (n : Name) (C : Board V) : names (rename n C) = names C := by
  simp [names, rename, Function.comp_def]

/-- The data an answer holds. -/
def Ans.data : Ans V → List Name
  | .wrote ws => ws.map (·.1)
  | .chose _ => []
  | .skip _ => []

theorem mem_added {n : Name} {Ps : List Name} {a : Ans V} {t : Name} :
    t ∈ names (added n Ps a) ↔ ¬ a.skipped ∧ (t ∈ a.data ∨ t ∈ Ps) := by
  cases a with
  | skip _ => simp [added, names, Ans.skipped]
  | chose vs =>
    cases vs with
    | nil =>
      simp only [added, achieved, names, Ans.data, List.isEmpty_nil, List.mem_map, List.mem_flatMap,
        ite_true, List.mem_singleton, List.not_mem_nil, false_or, chose_kept,
        not_false_eq_true, true_and]
      constructor
      · rintro ⟨f, ⟨c, hc, rfl⟩, rfl⟩; exact hc
      · intro h; exact ⟨_, ⟨t, h, rfl⟩, rfl⟩
    | cons v vs =>
      simp only [added, achieved, names, Ans.data, List.isEmpty_cons, List.mem_map, List.mem_flatMap,
        List.not_mem_nil, false_or, chose_kept, not_false_eq_true, true_and,
        Bool.false_eq_true, ite_false]
      constructor
      · rintro ⟨f, ⟨c, hc, w, _, rfl⟩, rfl⟩; exact hc
      · intro h; exact ⟨⟨t, n, v⟩, ⟨t, h, v, by simp, rfl⟩, rfl⟩
  | wrote ws =>
    cases ws with
    | nil =>
      simp only [added, names, Ans.data, List.isEmpty_nil, List.map_nil, List.nil_append,
        List.mem_map, List.mem_flatMap, ite_true, List.mem_singleton, List.not_mem_nil, false_or,
        wrote_kept, not_false_eq_true, true_and]
      constructor
      · rintro ⟨f, ⟨c, hc, rfl⟩, rfl⟩; exact hc
      · intro h; exact ⟨_, ⟨t, h, rfl⟩, rfl⟩
    | cons w ws =>
      simp only [added, names, Ans.data, List.isEmpty_cons, List.map_append, List.mem_append,
        List.map_map, List.mem_map, List.mem_flatMap, Function.comp, wrote_kept,
        not_false_eq_true, true_and, Bool.false_eq_true, ite_false]
      constructor
      · rintro (h | ⟨f, ⟨c, hc, w', _, rfl⟩, rfl⟩)
        · exact Or.inl h
        · exact Or.inr hc
      · rintro (h | h)
        · exact Or.inl h
        · exact Or.inr ⟨⟨t, n, w.2⟩, ⟨t, h, w, by simp, rfl⟩, rfl⟩

/-- **A completed step achieves its conditions**, whatever its command wrote. -/
theorem achieves (n : Name) (Ps : List Name) (ws : List (Name × Option V)) :
    Ps ⊆ names (added n Ps (.wrote ws)) :=
  fun _ h => mem_added.mpr ⟨by simp, Or.inr h⟩

theorem mem_andThen {a : Out V} {f : Board V → Out V} {t : Name}
    (h : t ∈ names (a.andThen f).adds) : t ∈ names a.adds ∨ t ∈ names (f a.adds).adds := by
  unfold Out.andThen at h; split at h
  · simpa [names_append] using h
  · exact Or.inl h

/-! ## Safety: nothing undeclared reaches the board -/

/-- Every step that completed wrote only data its command declares. The kernel sees to it. -/
def Honest (E : Ended V) (l : List Site) : Prop :=
  ∀ σ ∈ l, ∀ a, E σ.id = some a → a.data ⊆ σ.Pc

theorem Honest.mono {E : Ended V} {l l' : List Site} (h : Honest E l) (hs : l' ⊆ l) : Honest E l' :=
  fun σ m => h σ (hs m)

theorem stepOut_adds {E : Ended V} {id : Sid} {n : Name} {Rc Pc Rs Ps : List Name} {C : Board V}
    {t : Name} (h : t ∈ names (stepOut E id n Rc Pc Rs Ps C).adds) :
    ∃ a, E id = some a ∧ t ∈ names (added n Ps a) := by
  unfold stepOut at h
  split at h
  · split at h
    · exact ⟨_, by assumption, h⟩
    · simp [names] at h
  · simp [names] at h

theorem flowOut_adds {id : Sid} {n : Name} {R P : List Name} {f : Board V → Out V} {C : Board V}
    {t : Name} (h : t ∈ names (flowOut id n R P f C).adds) :
    t ∈ P ∧ t ∈ names (f (restrict R C)).adds := by
  unfold flowOut at h
  split at h
  · dsimp only at h; split at h
    · simpa [names_rename, mem_names_restrict] using h
    · simp [names] at h
  · simp [names] at h

theorem parOut_adds {a b : Out V} {t : Name} (h : t ∈ names (parOut a b).adds) :
    t ∈ names a.adds ∨ t ∈ names b.adds := by
  unfold parOut at h; split at h
  · simpa [names_append] using h
  · simp [names] at h

theorem rounds_adds {f : Nat → Board V → Out V} {X : List Name} :
    ∀ (k j : Nat) (C : Board V),
      (∀ i ∈ List.range' j k, ∀ D, names (f i D).adds ⊆ X) → names (rounds f k j C).adds ⊆ X
  | 0, _, _, _ => by simp [rounds, Out.empty, names]
  | k + 1, j, C, h => by
    intro t ht
    rcases mem_andThen ht with ht | ht
    · exact h j (by simp [List.range'_succ]) _ ht
    · exact rounds_adds k (j + 1) _ (fun i hi => h i (by simp [List.range'_succ, hi])) ht

/-- **Safety.** A run never adds a name the flow's text does not account for. -/
theorem safe {E : Ended V} (B : Body) : ∀ (pre : Sid) (rs : List Nat) (C : Board V),
    Honest E (sites B pre rs) → names (walk E B pre rs C).adds ⊆ out B := by
  induction B with
  | nil => intro _ _ _ _ t h; simp [walk, Out.empty, names] at h
  | step n Rc Pc Rs Ps k ih =>
    intro pre rs C hh t ht
    simp only [out, List.mem_append]
    rcases mem_andThen ht with h | h
    · obtain ⟨a, ha, hm⟩ := stepOut_adds h
      have := hh ⟨pre ++ [(n, rs)], Pc, Ps⟩ (by simp [sites]) a ha
      exact Or.inl ((mem_added.mp hm).2.imp (fun h => this h) id)
    · exact Or.inr (ih _ _ _ (hh.mono (by simp [sites])) h)
  | flow n R P I B k ihB ih =>
    intro pre rs C hh t ht
    simp only [out, List.mem_append]
    rcases mem_andThen ht with h | h
    · exact Or.inl (flowOut_adds h).1
    · exact Or.inr (ih _ _ _ (hh.mono (by simp [sites])) h)
  | loop n K B k ihB ih =>
    intro pre rs C hh t ht
    simp only [out, List.mem_append]
    rcases mem_andThen ht with h | h
    · refine Or.inl (rounds_adds K 1 C (fun i hi D => ihB _ _ D (hh.mono ?_)) h)
      intro σ hs; simp only [sites, List.mem_append, List.mem_flatMap]; exact Or.inl ⟨i, hi, hs⟩
    · exact Or.inr (ih _ _ _ (hh.mono (by simp [sites])) h)
  | par ns l r k ihl ihr ih =>
    intro pre rs C hh t ht
    simp only [out, List.mem_append]
    rcases mem_andThen ht with h | h
    · exact Or.inl ((parOut_adds h).imp
        (fun h => ihl _ _ _ (hh.mono (fun σ m => by simp [sites, m])) h)
        (fun h => ihr _ _ _ (hh.mono (fun σ m => by simp [sites, m])) h))
    · exact Or.inr (ih _ _ _ (hh.mono (fun σ m => by simp [sites, m])) h)

/-! ## The more is written, the more is delivered -/

/-- Where both ended a step, `E'` completed it if `E` did, with at least the same names. -/
def Under (E E' : Ended V) : Prop :=
  ∀ s a a', E s = some a → E' s = some a' → ¬ a.skipped → ¬ a'.skipped ∧ a.data ⊆ a'.data

theorem andThen_done {a : Out V} {f : Board V → Out V} (h : (a.andThen f).done = true) :
    a.done = true ∧ (f a.adds).done = true ∧ (a.andThen f).adds = a.adds ++ (f a.adds).adds := by
  unfold Out.andThen at *; split at h <;> simp_all

theorem andThen_grows {a a' : Out V} {f f' : Board V → Out V}
    (hd : (a.andThen f).done = true) (hd' : (a'.andThen f').done = true)
    (ha : a.done = true → a'.done = true → names a.adds ⊆ names a'.adds)
    (hf : names a.adds ⊆ names a'.adds → (f a.adds).done = true → (f' a'.adds).done = true →
      names (f a.adds).adds ⊆ names (f' a'.adds).adds) :
    names (a.andThen f).adds ⊆ names (a'.andThen f').adds := by
  obtain ⟨h1, h2, h3⟩ := andThen_done hd
  obtain ⟨g1, g2, g3⟩ := andThen_done hd'
  have hs := ha h1 g1
  rw [h3, g3, names_append, names_append]
  intro t ht
  simp only [List.mem_append] at ht ⊢
  exact ht.imp (fun h => hs h) (fun h => hf hs h2 g2 h)

theorem append_grows {C C' D D' : Board V} (h : names C ⊆ names C') (g : names D ⊆ names D') :
    names (C ++ D) ⊆ names (C' ++ D') := by
  intro t ht; simp only [names_append, List.mem_append] at *
  exact ht.imp (fun x => h x) (fun x => g x)

/-- **Monotone.** Take two finished runs. If every step wrote at least as much in the second as in
the first, the second delivers at least as much.

So the least a flow delivers is what it delivers when each step writes only what it is sure to
write. A flow that branches, or has a step that can fail, is judged by running it once so. -/
theorem monotone {E E' : Ended V} (hu : Under E E') (B : Body) :
    ∀ (pre : Sid) (rs : List Nat) (C C' : Board V), names C ⊆ names C' →
      (walk E B pre rs C).done = true → (walk E' B pre rs C').done = true →
      names (walk E B pre rs C).adds ⊆ names (walk E' B pre rs C').adds := by
  induction B with
  | nil => intros; simp [walk, Out.empty, names]
  | step n Rc Pc Rs Ps k ih =>
    intro pre rs C C' hC hd hd'
    refine andThen_grows hd hd' (fun h h' t ht => ?_) (fun hs => ih _ _ _ _ (append_grows hC hs))
    unfold stepOut at h h' ht ⊢
    split at ht
    · rename_i hr
      have hr' := ready_iff.mpr (fun t m => hC (ready_iff.mp hr m))
      rw [ite_eq_left hr'] at h' ⊢
      split at ht
      · rename_i a ha
        obtain ⟨hs, hm⟩ := mem_added.mp ht
        split at h'
        · rename_i a' ha'
          obtain ⟨hs', hsub⟩ := hu _ a a' ha ha' hs
          exact mem_added.mpr ⟨hs', hm.imp (fun x => hsub x) id⟩
        · simp at h'
      · simp [names] at ht
    · simp [names] at ht
  | flow n R P I B k ihB ih =>
    intro pre rs C C' hC hd hd'
    refine andThen_grows hd hd' (fun h h' t ht => ?_) (fun hs => ih _ _ _ _ (append_grows hC hs))
    have hm := flowOut_adds ht
    unfold flowOut at h h' ht ⊢
    split at ht
    · rename_i hr
      have hr' := ready_iff.mpr (fun t m => hC (ready_iff.mp hr m))
      rw [ite_eq_left hr] at h
      rw [ite_eq_left hr'] at h' ⊢
      dsimp only at h h' ⊢
      split at h'
      · rename_i hi'
        split at h
        · rename_i hi
          simp only [hi', ite_true, names_rename, mem_names_restrict]
          refine ⟨hm.1, ihB _ _ _ _ (fun t m => ?_) hi hi' hm.2⟩
          rw [mem_names_restrict] at m ⊢; exact ⟨m.1, hC m.2⟩
        · simp at h
      · simp at h'
    · simp [names] at ht
  | loop n K B k ihB ih =>
    intro pre rs C C' hC hd hd'
    refine andThen_grows hd hd' ?_ (fun hs => ih _ _ _ _ (append_grows hC hs))
    have go : ∀ (m j : Nat) (C C' : Board V), names C ⊆ names C' →
        (rounds (fun j => walk E B pre (rs ++ [j])) m j C).done = true →
        (rounds (fun j => walk E' B pre (rs ++ [j])) m j C').done = true →
        names (rounds (fun j => walk E B pre (rs ++ [j])) m j C).adds ⊆
          names (rounds (fun j => walk E' B pre (rs ++ [j])) m j C').adds := by
      intro m
      induction m with
      | zero => intros; simp [rounds, Out.empty, names]
      | succ m im =>
        intro j C C' hC hd hd'
        exact andThen_grows hd hd' (ihB _ _ _ _ hC) (fun hs => im _ _ _ (append_grows hC hs))
    exact go K 1 C C' hC
  | par ns l r k ihl ihr ih =>
    intro pre rs C C' hC hd hd'
    refine andThen_grows hd hd' (fun h h' => ?_) (fun hs => ih _ _ _ _ (append_grows hC hs))
    have x : ∀ {a b : Out V}, (parOut a b).done = true →
        a.done = true ∧ b.done = true ∧ (parOut a b).adds = a.adds ++ b.adds := by
      intro a b h; unfold parOut at *; split at h <;> simp_all
    obtain ⟨a1, a2, a3⟩ := x h
    obtain ⟨b1, b2, b3⟩ := x h'
    rw [a3, b3]
    exact append_grows (ihl _ _ _ _ hC a1 b1) (ihr _ _ _ _ hC a2 b2)

/-! ## A flow that passes, and what it takes for it to deliver -/

/-- Every name a step or a flow requires is available where it is written. -/
def Fed : Body → List Name → Prop
  | .nil, _ => True
  | .step _ Rc Pc Rs Ps k, A => Rc ++ Rs ⊆ A ∧ Fed k (A ++ (Pc ++ Ps))
  | .flow _ R P _ B k, A => R ⊆ A ∧ Fed B R ∧ Fed k (A ++ P)
  | .loop _ _ B k, A => Fed B A ∧ Fed k (A ++ out B)
  | .par _ l r k, A => Fed l A ∧ Fed r A ∧ Fed k (A ++ (out l ++ out r))

/-- Every loop has a round, and every flow used as a step has steps for what it provides. -/
def Sound : Body → Prop
  | .nil => True
  | .step _ _ _ _ _ k => Sound k
  | .flow _ _ P _ B k => P ⊆ out B ∧ Sound B ∧ Sound k
  | .loop _ K B k => 1 ≤ K ∧ Sound B ∧ Sound k
  | .par _ l r k => Sound l ∧ Sound r ∧ Sound k

/-- Every step that ended completed, and wrote everything its command declares. -/
def Whole (E : Ended V) (l : List Site) : Prop :=
  ∀ σ ∈ l, ∀ a, E σ.id = some a → ¬ a.skipped ∧ σ.Pc ⊆ a.data

theorem Whole.mono {E : Ended V} {l l' : List Site} (h : Whole E l) (hs : l' ⊆ l) : Whole E l' :=
  fun σ m => h σ (hs m)

/-- No step passed over, and once done everything delivered. -/
def Out.Delivers (a : Out V) (X : List Name) : Prop :=
  a.missed = [] ∧ (a.done = true → X ⊆ names a.adds)

theorem andThen_delivers {a : Out V} {f : Board V → Out V} {X Y : List Name}
    (ha : a.Delivers X) (hf : a.done = true → X ⊆ names a.adds → (f a.adds).Delivers Y) :
    (a.andThen f).Delivers (X ++ Y) := by
  obtain ⟨h1, h2⟩ := ha
  unfold Out.andThen
  split
  · rename_i hd
    obtain ⟨g1, g2⟩ := hf hd (h2 hd)
    refine ⟨by simp [h1, g1], fun h t ht => ?_⟩
    simp only [names_append, List.mem_append] at ht ⊢
    exact ht.imp (fun x => h2 hd x) (fun x => g2 h x)
  · rename_i hd; exact ⟨h1, fun h => absurd h hd⟩

theorem grow {A X : List Name} {C D : Board V} (h : A ⊆ names C) (g : X ⊆ names D) :
    A ++ X ⊆ names (C ++ D) := by
  intro t ht; simp only [names_append, List.mem_append] at *
  exact ht.imp (fun x => h x) (fun x => g x)

theorem whole_delivers {E : Ended V} (B : Body) :
    ∀ (pre : Sid) (rs : List Nat) (C : Board V) (A : List Name),
      Fed B A → Sound B → A ⊆ names C → Whole E (sites B pre rs) →
      (walk E B pre rs C).Delivers (out B) := by
  induction B with
  | nil => intros; simp [walk, Out.empty, Out.Delivers, out]
  | step n Rc Pc Rs Ps k ih =>
    intro pre rs C A hf hs hA hw
    refine andThen_delivers (X := Pc ++ Ps) ?_ (fun _ hx =>
      ih _ _ _ _ hf.2 hs (grow hA hx) (hw.mono (by simp [sites])))
    have hr : ready (Rc ++ Rs) C = true := ready_iff.mpr (fun t m => hA (hf.1 m))
    unfold stepOut
    rw [ite_eq_left hr]
    split
    · rename_i a ha
      obtain ⟨h1, h2⟩ := hw ⟨pre ++ [(n, rs)], Pc, Ps⟩ (by simp [sites]) a ha
      refine ⟨rfl, fun _ t ht => mem_added.mpr ⟨h1, ?_⟩⟩
      exact (List.mem_append.mp ht).imp (fun x => h2 x) id
    · exact ⟨rfl, by simp⟩
  | flow n R P I B k ihB ih =>
    intro pre rs C A hf hs hA hw
    refine andThen_delivers (X := P) ?_ (fun _ hx =>
      ih _ _ _ _ hf.2.2 hs.2.2 (grow hA hx) (hw.mono (by simp [sites])))
    have hr : R ⊆ names C := fun t m => hA (hf.1 m)
    obtain ⟨g1, g2⟩ := ihB (pre ++ [(n, rs)]) [] (restrict R C) R hf.2.1 hs.2.1
      (fun t m => mem_names_restrict.mpr ⟨m, hr m⟩) (hw.mono (by simp [sites]))
    unfold flowOut
    rw [ite_eq_left (ready_iff.mpr hr)]
    dsimp only
    split
    · rename_i hd
      refine ⟨g1, fun _ t ht => ?_⟩
      rw [names_rename, mem_names_restrict]
      exact ⟨ht, g2 hd (hs.1 ht)⟩
    · exact ⟨g1, by simp⟩
  | loop n K B k ihB ih =>
    intro pre rs C A hf hs hA hw
    refine andThen_delivers (X := out B) ?_ (fun _ hx =>
      ih _ _ _ _ hf.2 hs.2.2 (grow hA hx) (hw.mono (by simp [sites])))
    have go : ∀ (m j : Nat) (C : Board V), A ⊆ names C → (∀ i ∈ List.range' j m, i ∈ List.range' 1 K) →
        (rounds (fun j => walk E B pre (rs ++ [j])) m j C).missed = [] ∧
        (1 ≤ m → (rounds (fun j => walk E B pre (rs ++ [j])) m j C).done = true →
          out B ⊆ names (rounds (fun j => walk E B pre (rs ++ [j])) m j C).adds) := by
      intro m
      induction m with
      | zero => intros; simp [rounds, Out.empty]
      | succ m im =>
        intro j C hA hi
        have hj := ihB pre (rs ++ [j]) C A hf.1 hs.2.1 hA (hw.mono (fun σ hσ => by
          simp only [sites, List.mem_append, List.mem_flatMap]
          exact Or.inl ⟨j, hi j (by simp [List.range'_succ]), hσ⟩))
        have hn := im (j + 1) (C ++ (walk E B pre (rs ++ [j]) C).adds)
          (fun t ht => by simp [names_append, hA ht])
          (fun i h => hi i (by simp only [List.range'_succ, List.mem_cons]; exact Or.inr h))
        have := andThen_delivers (a := walk E B pre (rs ++ [j]) C)
          (f := fun D => rounds (fun j => walk E B pre (rs ++ [j])) m (j + 1) (C ++ D))
          (Y := []) hj (fun _ _ => ⟨hn.1, by simp⟩)
        exact ⟨this.1, fun _ hd => by have h := this.2 hd; rw [List.append_nil] at h; exact h⟩
    have := go K 1 C hA (fun _ h => h)
    exact ⟨this.1, this.2 hs.1⟩
  | par ns l r k ihl ihr ih =>
    intro pre rs C A hf hs hA hw
    have e : out (.par ns l r k) = (out l ++ out r) ++ out k := by simp [out]
    rw [e]
    refine andThen_delivers (X := out l ++ out r) ?_ (fun _ hx =>
      ih _ _ _ _ hf.2.2 hs.2.2 (grow hA hx) (hw.mono (fun σ m => by simp [sites, m])))
    obtain ⟨a1, a2⟩ := ihl pre rs C A hf.1 hs.1 hA (hw.mono (fun σ m => by simp [sites, m]))
    obtain ⟨b1, b2⟩ := ihr pre rs C A hf.2.1 hs.2.1 hA (hw.mono (fun σ m => by simp [sites, m]))
    unfold parOut
    split
    · rename_i hd
      simp only [Bool.and_eq_true] at hd
      exact ⟨by simp [a1, b1], fun _ => grow (a2 hd.1) (b2 hd.2)⟩
    · exact ⟨by simp [a1, b1], by simp⟩

/-! ## The check refuses nothing it could have let through -/

theorem andThen_missed {a : Out V} {f : Board V → Out V} (hd : (a.andThen f).done = true)
    (h : (a.andThen f).missed = []) : a.missed = [] ∧ (f a.adds).missed = [] := by
  have := (andThen_done hd).1
  simpa [Out.andThen, this] using h

/-- If a finished run passed nothing over, every name was available where the text needs it. -/
theorem fed_of_run {E : Ended V} (B : Body) :
    ∀ (pre : Sid) (rs : List Nat) (C : Board V) (A : List Name),
      Sound B → names C ⊆ A → Honest E (sites B pre rs) → (walk E B pre rs C).done = true →
      (walk E B pre rs C).missed = [] → Fed B A := by
  have within : ∀ {A X : List Name} {C D : Board V}, names C ⊆ A → names D ⊆ X →
      names (C ++ D) ⊆ A ++ X := by
    intro A X C D h g t ht; simp only [names_append, List.mem_append] at *
    exact ht.imp (fun x => h x) (fun x => g x)
  induction B with
  | nil => intros; trivial
  | step n Rc Pc Rs Ps k ih =>
    intro pre rs C A hs hA hh hd hm
    obtain ⟨d1, d2, _⟩ := andThen_done hd
    obtain ⟨m1, m2⟩ := andThen_missed hd hm
    have hr : ready (Rc ++ Rs) C = true := by
      unfold stepOut at m1; split at m1
      · assumption
      · simp at m1
    refine ⟨fun t m => hA (ready_iff.mp hr m), ih _ _ _ _ hs (within hA ?_)
      (hh.mono (by simp [sites])) d2 m2⟩
    intro t ht
    obtain ⟨a, ha, hx⟩ := stepOut_adds ht
    have := hh ⟨pre ++ [(n, rs)], Pc, Ps⟩ (by simp [sites]) a ha
    exact List.mem_append.mpr ((mem_added.mp hx).2.imp (fun h => this h) id)
  | flow n R P I B k ihB ih =>
    intro pre rs C A hs hA hh hd hm
    obtain ⟨d1, d2, _⟩ := andThen_done hd
    obtain ⟨m1, m2⟩ := andThen_missed hd hm
    have hin : ready R C = true ∧ (walk E B (pre ++ [(n, rs)]) [] (restrict R C)).done = true ∧
        (walk E B (pre ++ [(n, rs)]) [] (restrict R C)).missed = [] := by
      unfold flowOut at m1 d1
      split at m1
      · rename_i hr
        rw [ite_eq_left hr] at d1
        dsimp only at d1 m1
        split at d1
        · rename_i hi; simp only [hi, ite_true] at m1; exact ⟨hr, hi, m1⟩
        · simp at d1
      · simp at m1
    refine ⟨fun t m => hA (ready_iff.mp hin.1 m),
      ihB _ _ _ _ hs.2.1 (fun t m => (mem_names_restrict.mp m).1) (hh.mono (by simp [sites]))
        hin.2.1 hin.2.2,
      ih _ _ _ _ hs.2.2 (within hA (fun t ht => (flowOut_adds ht).1)) (hh.mono (by simp [sites]))
        d2 m2⟩
  | loop n K B k ihB ih =>
    intro pre rs C A hs hA hh hd hm
    obtain ⟨d1, d2, _⟩ := andThen_done hd
    obtain ⟨m1, m2⟩ := andThen_missed hd hm
    have hsite : ∀ i ∈ List.range' 1 K, sites B pre (rs ++ [i]) ⊆ sites (.loop n K B k) pre rs := by
      intro i hi σ hσ; simp only [sites, List.mem_append, List.mem_flatMap]; exact Or.inl ⟨i, hi, hσ⟩
    refine ⟨?_, ih _ _ _ _ hs.2.2 (within hA (rounds_adds K 1 C (fun i hi D =>
      safe B _ _ D (hh.mono (hsite i hi))))) (hh.mono (by simp [sites])) d2 m2⟩
    obtain ⟨K', rfl⟩ : ∃ K', K = K' + 1 := ⟨K - 1, by have := hs.1; omega⟩
    exact ihB pre (rs ++ [1]) C A hs.2.1 hA (hh.mono (hsite 1 (by simp [List.range'_succ])))
      (andThen_done d1).1 (andThen_missed d1 m1).1
  | par ns l r k ihl ihr ih =>
    intro pre rs C A hs hA hh hd hm
    obtain ⟨d1, d2, _⟩ := andThen_done hd
    obtain ⟨m1, m2⟩ := andThen_missed hd hm
    have hl : sites l pre rs ⊆ sites (.par ns l r k) pre rs := fun σ m => by simp [sites, m]
    have hr : sites r pre rs ⊆ sites (.par ns l r k) pre rs := fun σ m => by simp [sites, m]
    unfold parOut at d1 m1
    split at d1
    · rename_i hb
      simp only [hb, ite_true, List.append_eq_nil_iff] at m1
      simp only [Bool.and_eq_true] at hb
      refine ⟨ihl _ _ _ _ hs.1 hA (hh.mono hl) hb.1 m1.1, ihr _ _ _ _ hs.2.1 hA (hh.mono hr) hb.2 m1.2,
        ih _ _ _ _ hs.2.2 (within hA (fun t ht => ?_)) (hh.mono (fun σ m => by simp [sites, m])) d2 m2⟩
      exact List.mem_append.mpr ((parOut_adds ht).imp
        (fun h => safe l _ _ _ (hh.mono hl) h) (fun h => safe r _ _ _ (hh.mono hr) h))
    · simp at d1

end Slick
