import Coordination.Defs
/-!
# What is proved of the rule for work
-/
set_option autoImplicit false
namespace Slick
variable {V : Type}

/-! ## Helpers -/

private theorem filter_congr' {α : Type} {f g : α → Bool} : ∀ {l : List α},
    (∀ x ∈ l, f x = g x) → l.filter f = l.filter g
  | [], _ => rfl
  | x :: l, h => by
    have hx := h x (List.mem_cons_self ..)
    rw [List.filter_cons, List.filter_cons, hx, filter_congr' (fun y hy => h y (List.mem_cons_of_mem _ hy))]

private theorem all_congr' {α : Type} {f g : α → Bool} : ∀ {l : List α},
    (∀ x ∈ l, f x = g x) → l.all f = l.all g
  | [], _ => rfl
  | x :: l, h => by
    have hx := h x (List.mem_cons_self ..)
    have hl := all_congr' (fun y hy => h y (List.mem_cons_of_mem _ hy))
    simp [hx, hl]

private theorem flatMap_congr' {α β : Type} {f g : α → List β} : ∀ {l : List α},
    (∀ x ∈ l, f x = g x) → l.flatMap f = l.flatMap g
  | [], _ => rfl
  | x :: l, h => by
    rw [List.flatMap_cons, List.flatMap_cons, h x (List.mem_cons_self ..),
      flatMap_congr' (fun y hy => h y (List.mem_cons_of_mem _ hy))]

private theorem all_eq_true_iff {α : Type} {l : List α} {p : α → Bool} :
    l.all p = true ↔ ∀ x ∈ l, p x = true := by
  simp

private theorem or_eq_true_iff {a b : Bool} : (a || b) = true ↔ a = true ∨ b = true := by
  cases a <;> cases b <;> simp

private theorem not_contains_iff {l : List Nat} {a : Nat} :
    (!l.contains a) = true ↔ a ∉ l := by
  cases h : l.contains a with
  | false =>
    refine ⟨fun _ hm => ?_, fun _ => rfl⟩
    have := List.contains_iff_mem.mpr hm
    rw [h] at this
    cases this
  | true =>
    exact ⟨fun hc => (by cases hc), fun hm => absurd (List.contains_iff_mem.mp h) hm⟩

private theorem zip_cons_cons' {α β : Type} (x : α) (l₁ : List α) (y : β) (l₂ : List β) :
    (x :: l₁).zip (y :: l₂) = (x, y) :: l₁.zip l₂ := by
  simp

private theorem mem_zip_snd {α β : Type} : ∀ {l₁ : List α} {l₂ : List β} {p : α × β},
    p ∈ l₁.zip l₂ → p.2 ∈ l₂
  | [], _, _, h => by simp at h
  | _ :: _, [], _, h => by simp at h
  | x :: l₁, y :: l₂, p, h => by
    rw [zip_cons_cons'] at h
    rcases List.mem_cons.mp h with rfl | h
    · exact List.mem_cons_self ..
    · exact List.mem_cons_of_mem _ (mem_zip_snd h)

private theorem mem_zip_of_mem_right {α β : Type} : ∀ {l₁ : List α} {l₂ : List β},
    l₁.length = l₂.length → ∀ {y : β}, y ∈ l₂ → ∃ x, (x, y) ∈ l₁.zip l₂
  | [], [], _, _, hy => by simp at hy
  | [], _ :: _, h, _, _ => by simp at h
  | _ :: _, [], h, _, _ => by simp at h
  | x :: l₁, y' :: l₂, h, y, hy => by
    rw [zip_cons_cons']
    rcases List.mem_cons.mp hy with rfl | hy
    · exact ⟨x, List.mem_cons_self ..⟩
    · obtain ⟨x', hx'⟩ := mem_zip_of_mem_right (by simp at h; omega) hy
      exact ⟨x', List.mem_cons_of_mem _ hx'⟩

private theorem zip_getElem?_of {α β : Type} : ∀ {l₁ : List α} {l₂ : List β} {i : Nat} {x : α} {y : β},
    l₁[i]? = some x → l₂[i]? = some y → (l₁.zip l₂)[i]? = some (x, y)
  | [], _, _, _, _, hx, _ => by simp at hx
  | _, [], _, _, _, _, hy => by simp at hy
  | a :: l₁, b :: l₂, 0, x, y, hx, hy => by
    simp at hx hy
    subst hx; subst hy
    rw [zip_cons_cons']; simp
  | a :: l₁, b :: l₂, i + 1, x, y, hx, hy => by
    simp at hx hy
    rw [zip_cons_cons']
    simpa using zip_getElem?_of hx hy

private theorem getElem?_of_zip {α β : Type} : ∀ {l₁ : List α} {l₂ : List β} {i : Nat} {x : α} {y : β},
    (l₁.zip l₂)[i]? = some (x, y) → l₁[i]? = some x ∧ l₂[i]? = some y
  | [], _, _, _, _, h => by simp at h
  | _ :: _, [], _, _, _, h => by simp at h
  | a :: l₁, b :: l₂, 0, x, y, h => by
    rw [zip_cons_cons'] at h
    simp at h
    rcases h with ⟨rfl, rfl⟩
    simp
  | a :: l₁, b :: l₂, i + 1, x, y, h => by
    rw [zip_cons_cons'] at h
    have h' : (l₁.zip l₂)[i]? = some (x, y) := by simpa using h
    obtain ⟨h1, h2⟩ := getElem?_of_zip h'
    exact ⟨by simpa using h1, by simpa using h2⟩

private theorem getElem?_some_of_lt {α : Type} : ∀ {l : List α} {i : Nat},
    i < l.length → ∃ x, l[i]? = some x
  | [], _, h => by simp at h
  | x :: _, 0, _ => ⟨x, by simp⟩
  | _ :: l, i + 1, h => by
    obtain ⟨x, hx⟩ := getElem?_some_of_lt (l := l) (i := i) (by simp at h; omega)
    exact ⟨x, by simpa using hx⟩

private theorem exists_getElem?_of_mem {α : Type} : ∀ {l : List α} {x : α},
    x ∈ l → ∃ i : Nat, l[i]? = some x
  | [], _, h => by simp at h
  | a :: l, x, h => by
    rcases List.mem_cons.mp h with rfl | h
    · exact ⟨0, by simp⟩
    · obtain ⟨i, hi⟩ := exists_getElem?_of_mem h
      exact ⟨i + 1, by simpa using hi⟩

private theorem list_max_mem : ∀ {l : List Nat}, l ≠ [] → ∃ a ∈ l, ∀ x ∈ l, x ≤ a
  | [], h => absurd rfl h
  | [x], _ => ⟨x, List.mem_cons_self .., fun y hy => by
      simp only [List.mem_singleton] at hy; omega⟩
  | x :: y :: xs, _ => by
    obtain ⟨a, ha, hmax⟩ := list_max_mem (l := y :: xs) (fun h => by cases h)
    by_cases hxa : x ≤ a
    · refine ⟨a, List.mem_cons_of_mem _ ha, fun z hz => ?_⟩
      rcases List.mem_cons.mp hz with rfl | hz
      · exact hxa
      · exact hmax z hz
    · refine ⟨x, List.mem_cons_self .., fun z hz => ?_⟩
      rcases List.mem_cons.mp hz with rfl | hz
      · exact Nat.le_refl _
      · have := hmax z hz; omega

private theorem foldl_max_ge : ∀ (l : List Nat) (a : Nat),
    a ≤ l.foldl max a ∧ ∀ k ∈ l, k ≤ l.foldl max a
  | [], a => ⟨Nat.le_refl _, fun _ h => by simp at h⟩
  | x :: l, a => by
    have ⟨h1, h2⟩ := foldl_max_ge l (max a x)
    have hax : a ≤ max a x := by omega
    have hxx : x ≤ max a x := by omega
    refine ⟨Nat.le_trans hax h1, fun k hk => ?_⟩
    rcases List.mem_cons.mp hk with rfl | hk
    · exact Nat.le_trans hxx h1
    · exact h2 k hk

private theorem foldl_max_mem : ∀ (l : List Nat) (a : Nat),
    l.foldl max a = a ∨ l.foldl max a ∈ l
  | [], _ => Or.inl rfl
  | x :: l, a => by
    change l.foldl max (max a x) = a ∨ l.foldl max (max a x) ∈ x :: l
    rcases foldl_max_mem l (max a x) with h | h
    · by_cases hax : a ≤ x
      · have hm : max a x = x := by omega
        exact Or.inr (by rw [h, hm]; exact List.mem_cons_self ..)
      · have hm : max a x = a := by omega
        exact Or.inl (by rw [h, hm])
    · exact Or.inr (List.mem_cons_of_mem _ h)

private theorem foldl_max_zero_mem {a : Nat} {gs : List Nat} :
    (a :: gs).foldl max 0 ∈ a :: gs := by
  have h0 : max 0 a = a := by omega
  change gs.foldl max (max 0 a) ∈ a :: gs
  rw [h0]
  rcases foldl_max_mem gs a with h | h
  · rw [h]; exact List.mem_cons_self ..
  · exact List.mem_cons_of_mem _ h

private theorem foldl_max_zero_ge {a : Nat} {gs : List Nat} :
    ∀ k ∈ a :: gs, k ≤ (a :: gs).foldl max 0 := by
  have h0 : max 0 a = a := by omega
  change ∀ k ∈ a :: gs, k ≤ gs.foldl max (max 0 a)
  rw [h0]
  have ⟨h1, h2⟩ := foldl_max_ge gs a
  intro k hk
  rcases List.mem_cons.mp hk with rfl | hk
  · exact h1
  · exact h2 k hk

private theorem named_lt {L : Log V} {r : Name} {m : Nat} (h : named L r m = true) :
    m < L.length := by
  unfold named at h
  cases he : L[m]? with
  | none => simp [he] at h
  | some e => exact (List.getElem?_eq_some_iff.mp he).1

private theorem Back.le {L : Log V} {m a : Nat} (h : Back L m a) : a ≤ m := by
  induction h with
  | self _ => exact Nat.le_refl _
  | step _ _ hm _ ih => omega

private theorem pastOf_back {L : Log V} : ∀ {k m a : Nat}, a ∈ pastOf L k m → Back L m a
  | 0, _, _, h => by simp [pastOf] at h
  | k + 1, m, a, h => by
    simp only [pastOf] at h
    cases he : L[m]? with
    | none => rw [he] at h; simp at h
    | some e =>
      rw [he] at h
      dsimp only at h
      rcases List.mem_cons.mp h with rfl | h
      · exact .self he
      · obtain ⟨j, hj, ha⟩ := List.mem_flatMap.mp h
        obtain ⟨hj, hjm⟩ := List.mem_filter.mp hj
        exact .step he hj (by simpa using hjm) (pastOf_back ha)

private theorem back_pastOf {L : Log V} {m a : Nat} (h : Back L m a) :
    ∀ {k : Nat}, m < k → a ∈ pastOf L k m := by
  induction h with
  | self he =>
    intro fuel hfuel
    cases fuel with
    | zero => omega
    | succ fuel =>
      simp only [pastOf, he]
      exact List.mem_cons_self ..
  | step he hj hjm _ ih =>
    intro fuel hfuel
    cases fuel with
    | zero => omega
    | succ fuel =>
      simp only [pastOf, he]
      exact List.mem_cons_of_mem _
        (List.mem_flatMap.mpr ⟨_, List.mem_filter.mpr ⟨hj, by simpa using hjm⟩, ih (by omega)⟩)

theorem mem_past {L : Log V} {m a : Nat} : a ∈ past L m ↔ Back L m a :=
  ⟨pastOf_back, fun h => back_pastOf h (by omega)⟩

theorem mem_version {L : Log V} {m a : Nat} {r : Name} : a ∈ version L m r ↔ Latest L m r a := by
  unfold version Latest
  dsimp only
  simp only [List.mem_filter, all_eq_true_iff, or_eq_true_iff, beq_iff_eq, not_contains_iff, mem_past]
  constructor
  · rintro ⟨⟨ha, hna⟩, hall⟩
    refine ⟨ha, hna, fun b hb hnb hba => ?_⟩
    rcases hall b ⟨hb, hnb⟩ with rfl | hnot
    · rfl
    · exact absurd hba hnot
  · rintro ⟨ha, hna, hlat⟩
    refine ⟨⟨ha, hna⟩, fun b ⟨hb, hnb⟩ => ?_⟩
    by_cases hba : Back L b a
    · exact Or.inl (hlat b hb hnb hba)
    · exact Or.inr hba

/-- What goes back to a name goes back to a latest entry of that name. -/
theorem some_latest {L : Log V} {m b : Nat} {r : Name} (h : Back L m b) (hb : named L r b = true) :
    ∃ a, Latest L m r a := by
  let l := (past L m).filter (named L r)
  have hbl : b ∈ l := List.mem_filter.mpr ⟨mem_past.mpr h, hb⟩
  have hne : l ≠ [] := fun he => by simp [he] at hbl
  obtain ⟨a, hal, hmax⟩ := list_max_mem hne
  obtain ⟨ha, hna⟩ := List.mem_filter.mp hal
  refine ⟨a, mem_past.mp ha, hna, fun c hc hnc hca => ?_⟩
  have hcl : c ∈ l := List.mem_filter.mpr ⟨mem_past.mpr hc, hnc⟩
  have h1 : c ≤ a := hmax c hcl
  have h2 : a ≤ c := Back.le hca
  omega

theorem mem_picks {L : Log V} {R : List Name} {g : List Nat} :
    g ∈ picks L R ↔ g.length = R.length ∧ ∀ (i : Nat) (r : Name) (a : Nat), R[i]? = some r → g[i]? = some a → named L r a = true := by
  induction R generalizing g with
  | nil =>
    simp only [picks, List.mem_singleton]
    constructor
    · rintro rfl
      exact ⟨rfl, fun i r a hr _ => by simp at hr⟩
    · rintro ⟨hl, _⟩
      cases g with
      | nil => rfl
      | cons _ _ => simp at hl
  | cons r rs ih =>
    simp only [picks, List.mem_flatMap, List.mem_filter, List.mem_range, List.mem_map]
    constructor
    · rintro ⟨m, ⟨_, hm⟩, gs, hgs, rfl⟩
      obtain ⟨hl, hall⟩ := ih.mp hgs
      refine ⟨by simp [hl], fun i r' a hr ha => ?_⟩
      cases i with
      | zero =>
        simp at hr ha
        subst hr; subst ha; exact hm
      | succ i =>
        simp at hr ha
        exact hall i r' a hr ha
    · rintro ⟨hl, hall⟩
      cases g with
      | nil => simp at hl
      | cons m gs =>
        have hm : named L r m = true := hall 0 r m (by simp) (by simp)
        have hgs : gs ∈ picks L rs := ih.mpr ⟨by simp at hl; omega, fun i r' a hr ha =>
          hall (i + 1) r' a (by simpa using hr) (by simpa using ha)⟩
        exact ⟨m, ⟨named_lt hm, hm⟩, gs, hgs, rfl⟩

private theorem named_append {L L' : Log V} {r : Name} {m : Nat} (hm : m < L.length) :
    named (L ++ L') r m = named L r m := by
  simp only [named, List.getElem?_append_left hm]

private theorem pastOf_append {L L' : Log V} : ∀ (k : Nat) {m : Nat}, m < L.length →
    pastOf (L ++ L') k m = pastOf L k m
  | 0, _, _ => rfl
  | k + 1, m, hm => by
    simp only [pastOf, List.getElem?_append_left hm]
    cases he : L[m]? with
    | none => rfl
    | some e =>
      dsimp only
      rw [flatMap_congr' (g := pastOf L k) fun j hj => by
        have hjm : j < m := by simpa using (List.mem_filter.mp hj).2
        exact pastOf_append k (by omega)]

private theorem past_append {L L' : Log V} {m : Nat} (hm : m < L.length) :
    past (L ++ L') m = past L m :=
  pastOf_append (m + 1) hm

private theorem version_append {L L' : Log V} {m : Nat} {r : Name} (hm : m < L.length) :
    version (L ++ L') m r = version L m r := by
  unfold version
  dsimp only
  rw [past_append hm]
  have hf : (past L m).filter (named (L ++ L') r) = (past L m).filter (named L r) :=
    filter_congr' fun a ha => named_append (Nat.lt_of_le_of_lt (Back.le (mem_past.mp ha)) hm)
  rw [hf]
  exact filter_congr' fun a _ => all_congr' fun b hb => by
    have hbm : b < L.length := Nat.lt_of_le_of_lt (Back.le (mem_past.mp (List.mem_filter.mp hb).1)) hm
    rw [past_append hbm]

private theorem okFor_append {L L' : Log V} {m a : Nat} {r : Name} (hm : m < L.length) :
    okFor (L ++ L') m r a = okFor L m r a := by
  simp only [okFor, version_append hm]

private theorem alone_get {L : Log V} {g : List Nat} {m i : Nat} :
    (alone L g m)[i]? = (L[i]?).map fun e => if g.contains i && i != m then { e with about := [] } else e := by
  simp [alone, List.getElem?_mapIdx]

/-- What an entry goes back to by itself, it goes back to. -/
theorem back_of_alone {L : Log V} {g : List Nat} {n m a : Nat} (h : Back (alone L g n) m a) : Back L m a := by
  induction h with
  | self he =>
    rw [alone_get] at he
    obtain ⟨e, he, _⟩ := Option.map_eq_some_iff.mp he
    exact .self he
  | step he hk hm _ ih =>
    rw [alone_get] at he
    obtain ⟨e, he, heq⟩ := Option.map_eq_some_iff.mp he
    refine .step he ?_ hm ih
    subst heq
    split at hk
    · simp at hk
    · exact hk

theorem mem_own {L : Log V} {g : List Nat} {m a : Nat} : a ∈ own L g m ↔ Back (alone L g m) m a := mem_past

private theorem own_append {L L' : Log V} {g : List Nat} {m : Nat} (hm : m < L.length) :
    own (L ++ L') g m = own L g m := by
  have h : alone (L ++ L') g m = alone L g m ++
      L'.mapIdx fun i e => if g.contains (i + L.length) && (i + L.length) != m then { e with about := [] } else e := by
    simp [alone, List.mapIdx_append]
  unfold own
  rw [h]
  exact past_append (by simpa [alone] using hm)

private theorem holdsTo_append {L L' : Log V} {g : List Nat} {m a : Nat} {r : Name} (hm : m < L.length) :
    holdsTo (L ++ L') g m r a = holdsTo L g m r a := by
  have hn : (own L g m).any (named (L ++ L') r) = (own L g m).any (named L r) := by
    rw [Bool.eq_iff_iff]
    simp only [List.any_eq_true]
    constructor
    · rintro ⟨x, hx, hxn⟩
      exact ⟨x, hx, by rwa [named_append (Nat.lt_of_le_of_lt (back_of_alone (mem_own.mp hx)).le hm)] at hxn⟩
    · rintro ⟨x, hx, hxn⟩
      exact ⟨x, hx, by rwa [named_append (Nat.lt_of_le_of_lt (back_of_alone (mem_own.mp hx)).le hm)]⟩
  simp only [holdsTo, own_append hm, hn, okFor_append hm]

private theorem agree_append {L L' : Log V} {g : List Nat} : ∀ {ps : List (Name × Nat)},
    (∀ p ∈ ps, p.2 < L.length) → agree (L ++ L') g ps = agree L g ps
  | [], _ => rfl
  | (r, a) :: ps, h => by
    have ha : a < L.length := h (r, a) (List.mem_cons_self ..)
    have hps : ∀ p ∈ ps, p.2 < L.length := fun p hp => h p (List.mem_cons_of_mem _ hp)
    have hall :
        ps.all (fun (s, m) => holdsTo (L ++ L') g m r a && ((past (L ++ L') m).contains a || holdsTo (L ++ L') g a s m)) =
        ps.all (fun (s, m) => holdsTo L g m r a && ((past L m).contains a || holdsTo L g a s m)) :=
      all_congr' fun ⟨s, m⟩ hp => by
        have hm : m < L.length := hps (s, m) hp
        simp only [holdsTo_append hm, past_append hm, holdsTo_append ha]
    simp only [agree, hall, agree_append hps]

private theorem fits_append {L L' : Log V} : ∀ {ps : List (Name × Nat)},
    (∀ p ∈ ps, p.2 < L.length) → fits (L ++ L') ps = fits L ps
  | [], _ => rfl
  | (r, a) :: ps, h => by
    have hps : ∀ p ∈ ps, p.2 < L.length := fun p hp => h p (List.mem_cons_of_mem _ hp)
    have hall :
        ps.all (fun (_, m) => (version (L ++ L') m r).contains a) =
        ps.all (fun (_, m) => (version L m r).contains a) :=
      all_congr' fun ⟨s, m⟩ hp => by
        have hm : m < L.length := hps (s, m) hp
        simp only [version_append hm]
    simp only [fits, hall, agree_append hps]

private theorem fresh_append {u : Live} {L L' : Log V} {a : Nat} {gs : List Nat}
    (h : ∀ m ∈ a :: gs, m < L.length) :
    fresh u (L ++ L') (a :: gs) = fresh u L (a :: gs) := by
  unfold fresh
  rw [List.getElem?_append_left (h _ foldl_max_zero_mem)]

/-- **Hosts agree, and work is only ever added to.** -/
theorem work_stands {u : Live} {L L' : Log V} {g : List Nat} (h : ∀ m ∈ g, m < L.length) :
    g ∈ work u (L ++ L') ↔ g ∈ work u L := by
  cases g with
  | nil =>
    have hzip : u.R.zip ([] : List Nat) = [] := by cases u.R <;> simp
    simp [work, hzip, fits]
  | cons a gs =>
    have hpicks : (a :: gs) ∈ picks (L ++ L') u.R ↔ (a :: gs) ∈ picks L u.R := by
      simp only [mem_picks]
      constructor
      · rintro ⟨hl, hall⟩
        refine ⟨hl, fun i r x hr hx => ?_⟩
        rw [← named_append (L' := L') (h x (List.mem_of_getElem? hx))]
        exact hall i r x hr hx
      · rintro ⟨hl, hall⟩
        refine ⟨hl, fun i r x hr hx => ?_⟩
        rw [named_append (h x (List.mem_of_getElem? hx))]
        exact hall i r x hr hx
    have hfits : fits (L ++ L') (u.R.zip (a :: gs)) = fits L (u.R.zip (a :: gs)) :=
      fits_append fun p hp => h p.2 (mem_zip_snd hp)
    have hfresh : fresh u (L ++ L') (a :: gs) = fresh u L (a :: gs) := fresh_append h
    simp only [work, List.mem_filter, Bool.and_eq_true, hpicks, hfits, hfresh]

private theorem picks_unused {L : Log V} {e : Entry V} : ∀ {R : List Name},
    e.name ∉ R → picks (L ++ [e]) R = picks L R
  | [], _ => rfl
  | r :: rs, h => by
    have hne : e.name ≠ r := fun heq => h (heq ▸ List.mem_cons_self ..)
    have hrs : e.name ∉ rs := fun hm => h (List.mem_cons_of_mem _ hm)
    have hfilt : (List.range (L ++ [e]).length).filter (named (L ++ [e]) r) =
        (List.range L.length).filter (named L r) := by
      have hlen : (L ++ [e]).length = L.length + 1 := by simp
      rw [hlen, List.range_succ, List.filter_append]
      have h1 : (List.range L.length).filter (named (L ++ [e]) r) =
          (List.range L.length).filter (named L r) :=
        filter_congr' fun m hm => named_append (List.mem_range.mp hm)
      have hlast : named (L ++ [e]) r L.length = false := by
        unfold named
        rw [List.getElem?_append_right (Nat.le_refl _)]
        simp [hne]
      rw [h1]
      simp [hlast]
    unfold picks
    rw [hfilt, picks_unused hrs]

private theorem picks_lt {L : Log V} : ∀ {R : List Name} {g : List Nat},
    g ∈ picks L R → ∀ m ∈ g, m < L.length
  | [], g, hg, m, hm => by
    simp only [picks, List.mem_singleton] at hg
    subst hg; simp at hm
  | r :: rs, g, hg, m, hm => by
    simp only [picks, List.mem_flatMap, List.mem_filter, List.mem_range, List.mem_map] at hg
    obtain ⟨x, ⟨hx, _⟩, gs, hgs, rfl⟩ := hg
    rcases List.mem_cons.mp hm with rfl | hm
    · exact hx
    · exact picks_lt hgs m hm

/-- An entry the flow does not require makes no work for it. -/
theorem work_unused {u : Live} {L : Log V} {e : Entry V} (h : e.name ∉ u.R) :
    work u (L ++ [e]) = work u L := by
  unfold work
  rw [picks_unused h]
  refine filter_congr' fun g hg => ?_
  cases g with
  | nil =>
    have hzip : u.R.zip ([] : List Nat) = [] := by cases u.R <;> simp
    simp [hzip, fits]
  | cons a gs =>
    have hlt : ∀ m ∈ a :: gs, m < L.length := picks_lt hg
    rw [fits_append (fun p hp => hlt p.2 (mem_zip_snd hp)), fresh_append hlt]

/-- **All of it is about one thing.** -/
theorem one_thing {u : Live} {L : Log V} {g : List Nat} (h : g ∈ work u L) {a m : Nat}
    (ha : g[0]? = some a) (hm : m ∈ g) : Back L m a := by
  simp only [work, List.mem_filter, Bool.and_eq_true] at h
  obtain ⟨hpicks, hfits, _⟩ := h
  obtain ⟨hl, hnamed⟩ := mem_picks.mp hpicks
  cases g with
  | nil => simp at ha
  | cons a' gs =>
    cases hR : u.R with
    | nil => rw [hR] at hl; simp at hl
    | cons r rs =>
      rw [hR] at hfits hl
      have hlen : rs.length = gs.length := by simp at hl; omega
      have hself : Back L a' a' := by
        have hna : named L r a' = true := hnamed 0 r a' (by simp [hR]) (by simp)
        unfold named at hna
        cases he : L[a']? with
        | none => simp [he] at hna
        | some e => exact .self he
      have ha' : a' = a := by simpa using ha
      subst ha'
      rcases List.mem_cons.mp hm with rfl | hm
      · exact hself
      · rw [zip_cons_cons'] at hfits
        simp only [fits, Bool.and_eq_true, all_eq_true_iff] at hfits
        obtain ⟨s, hsm⟩ := mem_zip_of_mem_right hlen hm
        have hcon : (version L m r).contains a' = true := hfits.1 (s, m) hsm
        exact (mem_version.mp (List.contains_iff_mem.mp hcon)).1

private theorem agree_pair {L : Log V} {g : List Nat} : ∀ {ps : List (Name × Nat)} {i j : Nat}
    {r s : Name} {a m : Nat},
    agree L g ps = true → i < j → ps[i]? = some (r, a) → ps[j]? = some (s, m) →
    holdsTo L g m r a = true ∧ ((past L m).contains a || holdsTo L g a s m) = true
  | [], _, _, _, _, _, _, _, _, hi, _ => by simp at hi
  | (r0, a0) :: ps, 0, 0, _, _, _, _, _, hij, _, _ => by omega
  | (r0, a0) :: ps, 0, j + 1, r, s, a, m, hag, _, hi, hj => by
    simp at hi
    rcases hi with ⟨rfl, rfl⟩
    have hj' : ps[j]? = some (s, m) := by simpa using hj
    simp only [agree, Bool.and_eq_true, all_eq_true_iff] at hag
    have hpair := hag.1 (s, m) (List.mem_of_getElem? hj')
    exact hpair
  | (r0, a0) :: ps, i + 1, 0, _, _, _, _, _, hij, _, _ => by omega
  | (r0, a0) :: ps, i + 1, j + 1, r, s, a, m, hag, hij, hi, hj => by
    simp only [agree, Bool.and_eq_true] at hag
    exact agree_pair (i := i) (j := j) hag.2 (by omega) (by simpa using hi) (by simpa using hj)

private theorem latest_of_okFor {L : Log V} {m a b : Nat} {r : Name}
    (hok : okFor L m r a = true) (hb : Back L m b) (hn : named L r b = true) :
    Latest L m r a := by
  obtain ⟨c, hc⟩ := some_latest hb hn
  have hcm : c ∈ version L m r := mem_version.mpr hc
  have hne : (version L m r).isEmpty = false := by
    cases hv : version L m r with
    | nil => rw [hv] at hcm; simp at hcm
    | cons _ _ => rfl
  unfold okFor at hok
  rw [hne] at hok
  rcases or_eq_true_iff.mp hok with h1 | h2
  · cases h1
  · exact mem_version.mp (List.contains_iff_mem.mp h2)

private theorem okFor_of_holdsTo {L : Log V} {g : List Nat} {m a b : Nat} {r : Name}
    (h : holdsTo L g m r a = true) (hb : Back (alone L g m) m b) (hn : named L r b = true) : okFor L m r a = true := by
  rcases or_eq_true_iff.mp h with h | h
  · have : (own L g m).any (named L r) = true := List.any_eq_true.mpr ⟨b, mem_own.mpr hb, hn⟩
    rw [this] at h
    cases h
  · exact h

/-- **Versions are never mixed.** If one entry of the set goes back to the name of an earlier one of the
set, other than through another of the set, that one is a latest it goes back to. So an approval of one draft
never releases another. -/
theorem never_mixed {u : Live} {L : Log V} {g : List Nat} (h : g ∈ work u L) {i j : Nat} (hij : i < j)
    {r : Name} {a m b : Nat} (hr : u.R[i]? = some r) (ha : g[i]? = some a) (hm : g[j]? = some m)
    (hb : Back (alone L g m) m b) (hn : named L r b = true) : Latest L m r a := by
  simp only [work, List.mem_filter, Bool.and_eq_true] at h
  obtain ⟨hpicks, hfits, _⟩ := h
  obtain ⟨hl, _⟩ := mem_picks.mp hpicks
  cases hR : u.R with
  | nil => rw [hR] at hr; simp at hr
  | cons r0 rs =>
    cases g with
    | nil => simp at ha
    | cons a0 gs =>
      rw [hR] at hfits hl hr
      rw [zip_cons_cons'] at hfits
      simp only [fits, Bool.and_eq_true, all_eq_true_iff] at hfits
      have hlen : gs.length = rs.length := by simp at hl; omega
      cases j with
      | zero => omega
      | succ j' =>
        have hmj' : gs[j']? = some m := by simpa using hm
        have hjlt : j' < rs.length := by
          have := (List.getElem?_eq_some_iff.mp hmj').1
          omega
        obtain ⟨s, hsj'⟩ := getElem?_some_of_lt hjlt
        have hzj' : (rs.zip gs)[j']? = some (s, m) := zip_getElem?_of hsj' hmj'
        cases i with
        | zero =>
          simp at hr ha
          subst hr; subst ha
          exact mem_version.mp (List.contains_iff_mem.mp
            (hfits.1 (s, m) (List.mem_of_getElem? hzj')))
        | succ i' =>
          have hri' : rs[i']? = some r := by simpa using hr
          have hai' : gs[i']? = some a := by simpa using ha
          have hzi' : (rs.zip gs)[i']? = some (r, a) := zip_getElem?_of hri' hai'
          have hok := (agree_pair hfits.2 (by omega) hzi' hzj').1
          have hz : ((r0, a0) :: rs.zip gs).map (·.2) = a0 :: gs := by
            simp [List.map_snd_zip (Nat.le_of_eq hlen)]
          rw [hz] at hok
          exact latest_of_okFor (okFor_of_holdsTo hok hb hn) (back_of_alone hb) hn

/-- The other way round, unless the later was made from the earlier. -/
theorem never_mixed_back {u : Live} {L : Log V} {g : List Nat} (h : g ∈ work u L) {i j : Nat} (h0 : 0 < i)
    (hij : i < j) {s : Name} {a m b : Nat} (hs : u.R[j]? = some s) (ha : g[i]? = some a)
    (hm : g[j]? = some m) (no : ¬ Back L m a) (hb : Back (alone L g a) a b) (hn : named L s b = true) :
    Latest L a s m := by
  simp only [work, List.mem_filter, Bool.and_eq_true] at h
  obtain ⟨hpicks, hfits, _⟩ := h
  obtain ⟨hl, _⟩ := mem_picks.mp hpicks
  cases hR : u.R with
  | nil => rw [hR] at hs; simp at hs
  | cons r0 rs =>
    cases g with
    | nil => simp at ha
    | cons a0 gs =>
      rw [hR] at hfits hl hs
      rw [zip_cons_cons'] at hfits
      simp only [fits, Bool.and_eq_true] at hfits
      have hlen : gs.length = rs.length := by simp at hl; omega
      cases i with
      | zero => omega
      | succ i' =>
        cases j with
        | zero => omega
        | succ j' =>
          have hai' : gs[i']? = some a := by simpa using ha
          have hsj' : rs[j']? = some s := by simpa using hs
          have hmj' : gs[j']? = some m := by simpa using hm
          have hilt : i' < rs.length := by
            have := (List.getElem?_eq_some_iff.mp hai').1
            omega
          obtain ⟨r, hri'⟩ := getElem?_some_of_lt hilt
          have hzi' : (rs.zip gs)[i']? = some (r, a) := zip_getElem?_of hri' hai'
          have hzj' : (rs.zip gs)[j']? = some (s, m) := zip_getElem?_of hsj' hmj'
          have hor := (agree_pair hfits.2 (by omega) hzi' hzj').2
          have hz : ((r0, a0) :: rs.zip gs).map (·.2) = a0 :: gs := by
            simp [List.map_snd_zip (Nat.le_of_eq hlen)]
          rw [hz] at hor
          rcases or_eq_true_iff.mp hor with hmem | hok
          · exact absurd (mem_past.mp (List.contains_iff_mem.mp hmem)) no
          · exact latest_of_okFor (okFor_of_holdsTo hok hb hn) (back_of_alone hb) hn

private theorem agree_of_pairs {L : Log V} {g : List Nat} : ∀ {ps : List (Name × Nat)},
    (∀ (i j : Nat) (r s : Name) (a m : Nat), i < j → ps[i]? = some (r, a) → ps[j]? = some (s, m) →
      holdsTo L g m r a = true ∧ ((past L m).contains a || holdsTo L g a s m) = true) →
    agree L g ps = true
  | [], _ => rfl
  | (r, a) :: ps, h => by
    simp only [agree, Bool.and_eq_true, all_eq_true_iff]
    refine ⟨fun ⟨s, m⟩ hsm => ?_, agree_of_pairs fun i j r' s a' m hij hi hj =>
      h (i + 1) (j + 1) r' s a' m (by omega) (by simpa using hi) (by simpa using hj)⟩
    obtain ⟨j, hj⟩ := exists_getElem?_of_mem hsm
    have hp := h 0 (j + 1) r s a m (by omega) (by simp) (by simpa using hj)
    exact hp

private theorem okFor_of_imp {L : Log V} {m a : Nat} {r : Name}
    (h : (∃ b, Back L m b ∧ named L r b = true) → Latest L m r a) :
    okFor L m r a = true := by
  unfold okFor
  cases hv : version L m r with
  | nil => rfl
  | cons b bs =>
    have hbm : b ∈ version L m r := by rw [hv]; exact List.mem_cons_self ..
    have hlat := mem_version.mp hbm
    have ha : a ∈ version L m r := mem_version.mpr (h ⟨b, hlat.1, hlat.2.1⟩)
    rw [hv] at ha
    exact or_eq_true_iff.mpr (Or.inr (List.contains_iff_mem.mpr ha))

private theorem holdsTo_of_imp {L : Log V} {g : List Nat} {m a : Nat} {r : Name}
    (h : (∃ b, Back (alone L g m) m b ∧ named L r b = true) → Latest L m r a) : holdsTo L g m r a = true := by
  unfold holdsTo
  cases hv : (own L g m).any (named L r) with
  | false => rfl
  | true =>
    obtain ⟨b, hb, hn⟩ := List.any_eq_true.mp hv
    exact okFor_of_imp fun _ => h ⟨b, mem_own.mp hb, hn⟩

/-- **Ready means picked up.** -/
theorem picked_up {u : Live} {L : Log V} {g : List Nat} (hR : u.R ≠ []) (hl : g.length = u.R.length)
    (hn : ∀ (i : Nat) (r : Name) (a : Nat), u.R[i]? = some r → g[i]? = some a → named L r a = true)
    (root : ∀ (r : Name) (a m : Nat), u.R[0]? = some r → g[0]? = some a → m ∈ g → Latest L m r a)
    (fwd : ∀ (i j : Nat) (r : Name) (a m : Nat), 0 < i → i < j → u.R[i]? = some r → g[i]? = some a → g[j]? = some m →
      (∃ b, Back (alone L g m) m b ∧ named L r b = true) → Latest L m r a)
    (bwd : ∀ (i j : Nat) (s : Name) (a m : Nat), 0 < i → i < j → u.R[j]? = some s → g[i]? = some a → g[j]? = some m →
      ¬ Back L m a → (∃ b, Back (alone L g a) a b ∧ named L s b = true) → Latest L a s m)
    (new : ∀ m ∈ g, (∀ k ∈ g, k ≤ m) → ∃ e, L[m]? = some e ∧ e.author ≠ u.name) :
    g ∈ work u L := by
  simp only [work, List.mem_filter, Bool.and_eq_true]
  refine ⟨mem_picks.mpr ⟨hl, hn⟩, ?_, ?_⟩
  · cases hRu : u.R with
    | nil => exact absurd hRu hR
    | cons r0 rs =>
      cases g with
      | nil => rw [hRu] at hl; simp at hl
      | cons a0 gs =>
        rw [zip_cons_cons']
        simp only [fits, Bool.and_eq_true, all_eq_true_iff]
        have hz : ((r0, a0) :: rs.zip gs).map (·.2) = a0 :: gs := by
          have hlen : gs.length = rs.length := by rw [hRu] at hl; simpa using hl
          simp [List.map_snd_zip (Nat.le_of_eq hlen)]
        rw [hz]
        refine ⟨fun ⟨_, m⟩ hsm => ?_, agree_of_pairs fun i j r s a m hij hi hj => ?_⟩
        · have hlat : Latest L m r0 a0 :=
            root r0 a0 m (by simp [hRu]) (by simp) (List.mem_cons_of_mem _ (mem_zip_snd hsm))
          exact List.contains_iff_mem.mpr (mem_version.mpr hlat)
        · obtain ⟨hri, hai⟩ := getElem?_of_zip hi
          obtain ⟨hsj, hmj⟩ := getElem?_of_zip hj
          have hri' : u.R[i + 1]? = some r := by rw [hRu]; simpa using hri
          have hai' : (a0 :: gs)[i + 1]? = some a := by simpa using hai
          have hsj' : u.R[j + 1]? = some s := by rw [hRu]; simpa using hsj
          have hmj' : (a0 :: gs)[j + 1]? = some m := by simpa using hmj
          refine ⟨holdsTo_of_imp (fwd (i + 1) (j + 1) r a m (by omega) (by omega) hri' hai' hmj'), ?_⟩
          cases hp : (past L m).contains a with
          | true => rfl
          | false =>
            have hno : ¬ Back L m a := fun hba => by
              have := List.contains_iff_mem.mpr (mem_past.mpr hba)
              rw [hp] at this
              cases this
            exact or_eq_true_iff.mpr (Or.inr
              (holdsTo_of_imp (bwd (i + 1) (j + 1) s a m (by omega) (by omega) hsj' hai' hmj' hno)))
  · cases g with
    | nil =>
      cases hRu : u.R with
      | nil => exact absurd hRu hR
      | cons _ _ => rw [hRu] at hl; simp at hl
    | cons a0 gs =>
      obtain ⟨e, he, hne⟩ := new _ foldl_max_zero_mem foldl_max_zero_ge
      unfold fresh
      rw [he]
      simp [hne]
end Slick
