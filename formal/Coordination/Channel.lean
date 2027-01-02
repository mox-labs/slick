import Coordination.Work
/-!
# What holds of a channel at every point
-/
set_option autoImplicit false
namespace Slick
variable {V : Type}

private theorem picks_lt' {L : Log V} : ∀ {R : List Name} {g : List Nat},
    g ∈ picks L R → ∀ m ∈ g, m < L.length
  | [], g, hg, m, hm => by
    simp only [picks, List.mem_singleton] at hg
    subst hg; simp at hm
  | _ :: _, g, hg, m, hm => by
    simp only [picks, List.mem_flatMap, List.mem_filter, List.mem_range, List.mem_map] at hg
    obtain ⟨x, ⟨hx, _⟩, gs, hgs, rfl⟩ := hg
    rcases List.mem_cons.mp hm with rfl | hm
    · exact hx
    · exact picks_lt' hgs m hm

theorem work_lt {u : Live} {L : Log V} {g : List Nat} (h : g ∈ work u L) : ∀ m ∈ g, m < L.length := by
  simp only [work, List.mem_filter] at h
  exact picks_lt' h.1

/-- What belongs together stays so as the channel grows. -/
theorem work_grown {u : Live} {L L' : Log V} (h : L <+: L') {g : List Nat} (hg : g ∈ work u L) :
    g ∈ work u L' := by
  obtain ⟨t, rfl⟩ := h
  exact (work_stands (work_lt hg)).mpr hg

private theorem filter_flatMap' {α β : Type} (f : α → List β) (p : β → Bool) :
    ∀ (l : List α), (l.flatMap f).filter p = l.flatMap fun x => (f x).filter p
  | [] => rfl
  | x :: l => by
    simp only [List.flatMap_cons, List.filter_append, filter_flatMap' f p l]

private theorem filter_map' {α β : Type} (f : α → β) (p : β → Bool) :
    ∀ (l : List α), (l.map f).filter p = (l.filter fun x => p (f x)).map f
  | [] => rfl
  | x :: l => by
    simp only [List.map_cons, List.filter_cons]
    cases p (f x) <;> simp [filter_map' f p l]

private theorem flatMap_append' {α β : Type} (f : α → List β) :
    ∀ (l₁ l₂ : List α), (l₁ ++ l₂).flatMap f = l₁.flatMap f ++ l₂.flatMap f
  | [], _ => rfl
  | x :: l₁, l₂ => by
    change (x :: (l₁ ++ l₂)).flatMap f = (x :: l₁).flatMap f ++ l₂.flatMap f
    simp only [List.flatMap_cons, flatMap_append' f l₁ l₂, List.append_assoc]

private theorem filter_congr'' {α : Type} {f g : α → Bool} : ∀ {l : List α},
    (∀ x ∈ l, f x = g x) → l.filter f = l.filter g
  | [], _ => rfl
  | x :: l, h => by
    rw [List.filter_cons, List.filter_cons, h x (List.mem_cons_self ..),
      filter_congr'' (fun y hy => h y (List.mem_cons_of_mem _ hy))]

private theorem flatMap_congr'' {α β : Type} {f g : α → List β} : ∀ {l : List α},
    (∀ x ∈ l, f x = g x) → l.flatMap f = l.flatMap g
  | [], _ => rfl
  | x :: l, h => by
    rw [List.flatMap_cons, List.flatMap_cons, h x (List.mem_cons_self ..),
      flatMap_congr'' (fun y hy => h y (List.mem_cons_of_mem _ hy))]

private theorem filter_eq_nil' {α : Type} {p : α → Bool} : ∀ {l : List α},
    (∀ x ∈ l, p x = false) → l.filter p = []
  | [], _ => rfl
  | x :: l, h => by
    rw [List.filter_cons, h x (List.mem_cons_self ..)]
    simp only [Bool.false_eq_true, ite_false]
    exact filter_eq_nil' (fun y hy => h y (List.mem_cons_of_mem _ hy))

private theorem foldl_max_ge' : ∀ (l : List Nat) (a : Nat),
    a ≤ l.foldl max a ∧ ∀ k ∈ l, k ≤ l.foldl max a
  | [], a => ⟨Nat.le_refl _, fun _ h => by simp at h⟩
  | x :: l, a => by
    have ⟨h1, h2⟩ := foldl_max_ge' l (max a x)
    have hax : a ≤ max a x := by omega
    have hxx : x ≤ max a x := by omega
    refine ⟨Nat.le_trans hax h1, fun k hk => ?_⟩
    rcases List.mem_cons.mp hk with rfl | hk
    · exact Nat.le_trans hxx h1
    · exact h2 k hk

private theorem foldl_max_le' : ∀ (l : List Nat) (a b : Nat),
    a ≤ b → (∀ k ∈ l, k ≤ b) → l.foldl max a ≤ b
  | [], a, _, hab, _ => hab
  | x :: l, a, b, hab, h =>
    foldl_max_le' l (max a x) b
      (by have := h x (List.mem_cons_self ..); omega)
      (fun k hk => h k (List.mem_cons_of_mem _ hk))

private theorem picks_filter_drop_last {L : Log V} {e : Entry V} :
    ∀ (R : List Name) (q : List Nat → Bool),
      (∀ g ∈ picks (L ++ [e]) R, L.length ∈ g → q g = false) →
      (picks (L ++ [e]) R).filter q = (picks L R).filter q
  | [], _, _ => rfl
  | r :: rs, q, hq => by
    have hlen : (L ++ [e]).length = L.length + 1 := by simp
    have hrange : (List.range (L ++ [e]).length).filter (named (L ++ [e]) r) =
        (List.range L.length).filter (named L r) ++
          [L.length].filter (named (L ++ [e]) r) := by
      rw [hlen, List.range_succ, List.filter_append]
      congr 1
      exact filter_congr'' fun m hm => by
        simp only [named, List.getElem?_append_left (List.mem_range.mp hm)]
    have htail : ([L.length].filter (named (L ++ [e]) r)).flatMap
        (fun m => ((picks (L ++ [e]) rs).map (m :: ·)).filter q) = [] := by
      cases hn : named (L ++ [e]) r L.length with
      | false =>
        have h1 : [L.length].filter (named (L ++ [e]) r) = [] := by simp [hn]
        rw [h1]; rfl
      | true =>
        have h1 : [L.length].filter (named (L ++ [e]) r) = [L.length] := by simp [hn]
        rw [h1]
        change ((picks (L ++ [e]) rs).map (L.length :: ·)).filter q ++ [] = []
        rw [List.append_nil]
        refine filter_eq_nil' fun g hg => ?_
        obtain ⟨gs, hgs, rfl⟩ := List.mem_map.mp hg
        refine hq (L.length :: gs) ?_ (List.mem_cons_self ..)
        simp only [picks, List.mem_flatMap, List.mem_filter, List.mem_range, List.mem_map]
        exact ⟨L.length, ⟨by simp, hn⟩, gs, hgs, rfl⟩
    simp only [picks, filter_flatMap']
    rw [hrange, flatMap_append', htail, List.append_nil]
    refine flatMap_congr'' fun m hm => ?_
    obtain ⟨hm_lt, hm_named⟩ := List.mem_filter.mp hm
    have hm_lt' : m < L.length := List.mem_range.mp hm_lt
    rw [filter_map', filter_map']
    congr 1
    refine picks_filter_drop_last rs (fun gs => q (m :: gs)) fun gs hgs hmem => ?_
    refine hq (m :: gs) ?_ (List.mem_cons_of_mem _ hmem)
    simp only [picks, List.mem_flatMap, List.mem_filter, List.mem_range, List.mem_map]
    refine ⟨m, ⟨by simp; omega, ?_⟩, gs, hgs, rfl⟩
    simp only [named, List.getElem?_append_left hm_lt']
    exact hm_named

/-- **A flow makes no work for itself.** -/
theorem work_own {u : Live} {L : Log V} {e : Entry V} (h : e.author = u.name) :
    work u (L ++ [e]) = work u L := by
  unfold work
  have hdrop : (picks (L ++ [e]) u.R).filter
      (fun g => fits (L ++ [e]) (u.R.zip g) && fresh u (L ++ [e]) g) =
      (picks L u.R).filter
      (fun g => fits (L ++ [e]) (u.R.zip g) && fresh u (L ++ [e]) g) := by
    refine picks_filter_drop_last u.R _ fun g hg hmem => ?_
    have hge : L.length ≤ g.foldl max 0 := (foldl_max_ge' g 0).2 L.length hmem
    have hle : g.foldl max 0 ≤ L.length :=
      foldl_max_le' g 0 L.length (Nat.zero_le _) fun k hk => by
        have := picks_lt' hg k hk; simp at this; omega
    have hmax : g.foldl max 0 = L.length := Nat.le_antisymm hle hge
    have hfr : fresh u (L ++ [e]) g = false := by
      unfold fresh
      rw [hmax, List.getElem?_append_right (Nat.le_refl _)]
      simp [h]
    simp [hfr]
  rw [hdrop]
  refine filter_congr'' fun g hg => ?_
  have hlt : ∀ m ∈ g, m < L.length := picks_lt' hg
  have hg' : g ∈ picks (L ++ [e]) u.R := by
    obtain ⟨hl, hall⟩ := mem_picks.mp hg
    refine mem_picks.mpr ⟨hl, fun (i : Nat) r a hr ha => ?_⟩
    have hm : a < L.length := hlt a (List.mem_of_getElem? ha)
    simp only [named, List.getElem?_append_left hm]
    exact hall i r a hr ha
  have hws := work_stands (u := u) (L := L) (L' := [e]) hlt
  simp only [work, List.mem_filter, hg, hg', true_and] at hws
  cases h1 : fits (L ++ [e]) (u.R.zip g) && fresh u (L ++ [e]) g <;>
    cases h2 : fits L (u.R.zip g) && fresh u L g <;> simp_all

theorem board_stands {L L' : Log V} (h : L <+: L') {g : List Nat} (hg : ∀ m ∈ g, m < L.length) :
    board L' g = board L g := by
  obtain ⟨t, rfl⟩ := h
  unfold board
  induction g with
  | nil => rfl
  | cons m g ih =>
    simp only [List.filterMap_cons, List.getElem?_append_left (hg m (List.mem_cons_self ..)),
      ih (fun x hx => hg x (List.mem_cons_of_mem _ hx))]

private theorem board_names_picks {L : Log V} : ∀ {R : List Name} {g : List Nat},
    g ∈ picks L R → names (board L g) = R
  | [], g, hg => by
    simp only [picks, List.mem_singleton] at hg
    subst hg; rfl
  | r :: rs, g, hg => by
    simp only [picks, List.mem_flatMap, List.mem_filter, List.mem_range, List.mem_map] at hg
    obtain ⟨m, ⟨_, hm⟩, gs, hgs, rfl⟩ := hg
    unfold named at hm
    cases he : L[m]? with
    | none => simp [he] at hm
    | some e =>
      simp [he] at hm
      have ih := board_names_picks hgs
      simp only [names, board] at ih ⊢
      simp [he, Entry.frame, hm, ih]

/-- A pass starts with everything its flow requires, and nothing else. -/
theorem board_names {u : Live} {L : Log V} {g : List Nat} (h : g ∈ work u L) :
    names (board L g) = u.R := by
  simp only [work, List.mem_filter] at h
  exact board_names_picks h.1

theorem Turn.log_prefix {K : List Live} {w x : World V} {a : Act V} (t : Turn K w a x) :
    w.log <+: x.log := by
  cases t <;> first | exact List.prefix_append .. | exact List.prefix_refl _

/-- **Nothing said is lost or changed.** -/
theorem kept {K : List Live} {w x : World V} {as : List (Act V)} (t : Turns K w as x) :
    w.log <+: x.log ∧ w.ends <+: x.ends := by
  induction t with
  | none => exact ⟨List.prefix_refl _, List.prefix_refl _⟩
  | more _ t ih =>
    refine ⟨ih.1.trans t.log_prefix, ih.2.trans ?_⟩
    cases t <;> first | exact List.prefix_append .. | exact List.prefix_refl _

theorem set_same (w : World V) (i : Nat) (g : List Nat) (p : Pass V) : w.set i g p i g = some p := by
  simp [World.set]
theorem set_other (w : World V) {i j : Nat} {g k : List Nat} (p : Pass V) (h : ¬ (j = i ∧ k = g)) :
    w.set i g p j k = w.pass j k := by simp [World.set, h]

def Act.starts (i : Nat) (g : List Nat) : Act V → Bool
  | .start j k => j == i && k == g
  | _ => false

private theorem one_pass_eq {K : List Live} {w : World V} {as : List (Act V)}
    (t : Turns K .start as w) (i : Nat) (g : List Nat) :
    (as.filter (Act.starts i g)).length = if (w.pass i g).isSome then 1 else 0 := by
  induction t with
  | none => simp [World.start]
  | more _ t ih =>
    rw [List.filter_append, List.length_append, ih]
    cases t with
    | post => simp [Act.starts]
    | start hu hg hp =>
      rename_i j u k
      by_cases e : i = j ∧ g = k
      · obtain ⟨rfl, rfl⟩ := e; simp [Act.starts, hp, set_same]
      · have hne : ¬ (j = i ∧ k = g) := fun h => e ⟨h.1.symm, h.2.symm⟩
        simp only [set_other _ _ e]
        simp [Act.starts, hne]
    | inside hu hp hm =>
      rename_i j u k p ev r
      by_cases e : i = j ∧ g = k
      · obtain ⟨rfl, rfl⟩ := e; simp [Act.starts, hp, set_same]
      · simp only [set_other _ _ e]; simp [Act.starts]
    | publish hu hp hq =>
      rename_i j u k p ev
      by_cases e : i = j ∧ g = k
      · obtain ⟨rfl, rfl⟩ := e; simp [Act.starts, hp, set_same]
      · simp only [set_other _ _ e]; simp [Act.starts]

/-- **Each set gets one pass.** -/
theorem one_pass {K : List Live} {w : World V} {as : List (Act V)} (t : Turns K .start as w)
    (i : Nat) (g : List Nat) : (as.filter (Act.starts i g)).length ≤ 1 := by
  rw [one_pass_eq t i g]
  cases (w.pass i g).isSome <;> simp

def Named (K : List Live) : Prop := ∀ u ∈ K, (stepNames u.body).Nodup ∧ Distinct u.body
theorem named_of_checked {K : List Live} (h : ∀ u ∈ K, check u.R u.P u.index u.body = []) : Named K :=
  fun u hu => ⟨(check_nil (h u hu)).names, (check_nil (h u hu)).distinct⟩

/-- The pass `p` of `u`, given `g`: it is a run from that board, and what it has sent is on the
channel. -/
structure Genuine (u : Live) (L : Log V) (g : List Nat) (p : Pass V) : Prop where
  work : g ∈ work u L
  run : ∃ es, Moves u.body (board L g) .start es p.run
  sent : p.sent ≤ (queue u L g p.run).length
  there : ∀ e ∈ (queue u L g p.run).take p.sent, e ∈ L

structure Holds (K : List Live) (w : World V) : Prop where
  pass : ∀ i g p, w.pass i g = some p → ∃ u, K[i]? = some u ∧ Genuine u w.log g p
  earlier : ∀ (m : Nat) (e : Entry V), w.log[m]? = some e → ∀ a ∈ e.about, a < m
  /-- Each entry in a flow's name is one that a pass of a flow of that name had for the channel. -/
  signed : ∀ e ∈ w.log, (∀ u ∈ K, u.name ≠ e.author) ∨
    ∃ i p u, w.pass i e.about = some p ∧ K[i]? = some u ∧ u.name = e.author ∧
      e ∈ queue u w.log e.about p.run

theorem mem_queue {u : Live} {L : Log V} {g : List Nat} {r : State V} {e : Entry V} :
    e ∈ queue u L g r ↔ e.name ∈ u.P ∧ e.author = u.name ∧ e.about = g ∧
      ∃ f ∈ (outcome u L g r).adds, f.name = e.name ∧ f.val = e.val := by
  simp only [queue, restrict, List.mem_map, List.mem_filter, List.contains_iff_mem]
  constructor
  · rintro ⟨f, ⟨hf, hp⟩, rfl⟩; exact ⟨hp, rfl, rfl, f, hf, rfl, rfl⟩
  · rintro ⟨hp, ha, hb, f, hf, hn, hv⟩
    exact ⟨f, ⟨hf, hn ▸ hp⟩, by cases e; simp_all⟩

theorem queue_grows {u : Live} {L : Log V} {g : List Nat} {r r' : State V}
    (h : Extends r.ended r'.ended) : queue u L g r <+: queue u L g r' := by
  obtain ⟨t, ht⟩ := walk_prefix h u.body [] [] (board L g)
  simp only [queue, outcome, restrict, ← ht, List.filter_append, List.map_append]
  exact List.prefix_append ..

theorem queue_stands {u : Live} {L L' : Log V} {g : List Nat} (r : State V)
    (h : board L' g = board L g) : queue u L' g r = queue u L g r := by
  simp only [queue, outcome, h]

private theorem Genuine.grown {u : Live} {L L' : Log V} {g : List Nat} {p : Pass V}
    (h : Genuine u L g p) (hp : L <+: L') : Genuine u L' g p := by
  have hb := board_stands hp (work_lt h.work)
  refine ⟨work_grown hp h.work, by rw [hb]; exact h.run, by rw [queue_stands _ hb]; exact h.sent,
    fun e he => ?_⟩
  rw [queue_stands _ hb] at he
  exact hp.subset (h.there e he)

private theorem take_of_prefix' {α : Type} {a b : List α} (h : a <+: b) {n : Nat}
    (hn : n ≤ a.length) : b.take n = a.take n := by
  obtain ⟨t, rfl⟩ := h; exact List.take_append_of_le_length hn

private theorem moves_snoc {B : Body} {C : Board V} {σ τ υ : State V} {es : List Event} {e : Event}
    (m : Moves B C σ es τ) (h : Move B C τ e υ) : Moves B C σ (es ++ [e]) υ := by
  induction m with
  | none => exact .more h .none
  | more h' _ ih => exact .more h' (ih h)

private theorem Holds.start (K : List Live) : Holds K (.start : World V) :=
  ⟨by simp [World.start], by simp [World.start], by simp [World.start]⟩

private theorem Holds.turn {K : List Live} (hK : Named K) {w x : World V} {a : Act V} (h : Holds K w)
    (t : Turn K w a x) : Holds K x := by
  have later : ∀ {e : Entry V}, (∀ a ∈ e.about, a < w.log.length) →
      ∀ (m : Nat) (d : Entry V), (w.log ++ [e])[m]? = some d → ∀ a ∈ d.about, a < m := by
    intro e he m d hd a ha
    by_cases hm : m < w.log.length
    · rw [List.getElem?_append_left hm] at hd; exact h.earlier m d hd a ha
    · rw [List.getElem?_append_right (by omega)] at hd
      have : d = e := by
        cases hk : m - w.log.length with
        | zero => simp [hk] at hd; exact hd.symm
        | succ k => simp [hk] at hd
      subst this; have := he a ha; omega
  have signs : ∀ {f : Nat → List Nat → Option (Pass V)} {L : Log V}, w.log <+: L →
      (∀ (i : Nat) g p u, w.pass i g = some p → K[i]? = some u →
        ∃ p', f i g = some p' ∧ queue u w.log g p.run <+: queue u w.log g p'.run) →
      ∀ e ∈ w.log, (∀ u ∈ K, u.name ≠ e.author) ∨
        ∃ i p u, f i e.about = some p ∧ K[i]? = some u ∧ u.name = e.author ∧
          e ∈ queue u L e.about p.run := by
    intro f L hL hf e he
    refine (h.signed e he).imp id ?_
    rintro ⟨i, p, u, hp, hu, ha, hq⟩
    obtain ⟨p', hp', hpre⟩ := hf i e.about p u hp hu
    obtain ⟨u', hu', sg⟩ := h.pass i e.about p hp
    rw [hu] at hu'; cases hu'
    have hb := board_stands hL (work_lt sg.work)
    exact ⟨i, p', u, hp', hu, ha, by rw [queue_stands _ hb]; exact hpre.subset hq⟩
  cases t with
  | post ha hb =>
    rename_i e
    refine ⟨fun i g p hp => ?_, later hb, fun d hd => ?_⟩
    · obtain ⟨u, hu, sg⟩ := h.pass i g p hp
      exact ⟨u, hu, sg.grown (List.prefix_append ..)⟩
    · rcases List.mem_append.mp hd with hd | hd
      · exact signs (List.prefix_append ..) (fun i g p u hp _ => ⟨p, hp, List.prefix_refl _⟩) d hd
      · simp at hd; subst hd; exact Or.inl ha
  | start hu hg hp =>
    rename_i i u g
    refine ⟨fun j k p hj => ?_, h.earlier, signs (List.prefix_refl _) (fun j k p v hj _ => ?_)⟩
    · dsimp only at hj
      by_cases e : j = i ∧ k = g
      · obtain ⟨rfl, rfl⟩ := e
        rw [set_same] at hj; cases hj
        exact ⟨u, hu, hg, ⟨[], .none⟩, Nat.zero_le _, by simp⟩
      · rw [set_other _ _ e] at hj; exact h.pass j k p hj
    · have e : ¬ (j = i ∧ k = g) := by rintro ⟨rfl, rfl⟩; rw [hp] at hj; cases hj
      exact ⟨p, by dsimp only; rw [set_other _ _ e]; exact hj, List.prefix_refl _⟩
  | inside hu hp hm =>
    rename_i i u g p ev r
    obtain ⟨v, hv, s⟩ := h.pass i g p hp
    rw [hu] at hv; cases hv
    obtain ⟨es, m⟩ := s.run
    have hd := hK u (List.mem_of_getElem? hu)
    have inv := Inv.moves (ids_nodup u.body [] [] hd.1 hd.2) m (.start ..)
    have grow := queue_grows (u := u) (L := w.log) (g := g) (hm.extends inv)
    refine ⟨fun j k q hj => ?_, h.earlier, signs (List.prefix_refl _) (fun j k q v hj hv => ?_)⟩
    · dsimp only at hj
      by_cases e : j = i ∧ k = g
      · obtain ⟨rfl, rfl⟩ := e
        rw [set_same] at hj; cases hj
        refine ⟨u, hu, s.work, ⟨_, moves_snoc m hm⟩, Nat.le_trans s.sent grow.length_le, ?_⟩
        dsimp only; rw [take_of_prefix' grow s.sent]; exact s.there
      · rw [set_other _ _ e] at hj; exact h.pass j k q hj
    · by_cases e : j = i ∧ k = g
      · obtain ⟨rfl, rfl⟩ := e
        rw [hp] at hj; cases hj; rw [hu] at hv; cases hv
        exact ⟨_, set_same .., grow⟩
      · exact ⟨q, by dsimp only; rw [set_other _ _ e]; exact hj, List.prefix_refl _⟩
  | publish hu hp hq =>
    rename_i i u g p e
    have hL : w.log <+: w.log ++ [e] := List.prefix_append ..
    obtain ⟨v, hv, s⟩ := h.pass i g p hp
    rw [hu] at hv; cases hv
    have hin := List.mem_of_getElem? hq
    obtain ⟨hl, he⟩ := List.getElem?_eq_some_iff.mp hq
    have hb' := board_stands hL (work_lt s.work)
    have hmq := mem_queue.mp hin
    refine ⟨fun j k q hj => ?_, later (fun a ha => ?_), fun d hd => ?_⟩
    · dsimp only at hj
      by_cases e' : j = i ∧ k = g
      · obtain ⟨rfl, rfl⟩ := e'
        rw [set_same] at hj; cases hj
        have s' := s.grown hL
        refine ⟨u, hu, s'.work, s'.run, by rw [queue_stands _ hb']; exact hl, fun d hd => ?_⟩
        dsimp only at hd
        rw [queue_stands _ hb', List.take_succ_eq_append_getElem hl, he] at hd
        rcases List.mem_append.mp hd with hd | hd
        · exact List.mem_append_left _ (s.there d hd)
        · exact List.mem_append_right _ hd
      · rw [set_other _ _ e'] at hj
        obtain ⟨v, hv, b⟩ := h.pass j k q hj
        exact ⟨v, hv, b.grown hL⟩
    · rw [hmq.2.2.1] at ha
      exact work_lt s.work a ha
    · rcases List.mem_append.mp hd with hd | hd
      · refine signs hL (fun j k q v hj _ => ?_) d hd
        by_cases e' : j = i ∧ k = g
        · obtain ⟨rfl, rfl⟩ := e'
          rw [hp] at hj; cases hj
          exact ⟨_, set_same .., List.prefix_refl _⟩
        · exact ⟨q, by dsimp only; rw [set_other _ _ e']; exact hj, List.prefix_refl _⟩
      · simp at hd; subst hd
        refine Or.inr ⟨i, ⟨p.run, p.sent + 1⟩, u, ?_, hu, hmq.2.1.symm, ?_⟩
        · dsimp only; rw [hmq.2.2.1]; exact set_same ..
        · rw [hmq.2.2.1, queue_stands _ hb']; exact hin

theorem holds {K : List Live} (hK : Named K) {w : World V} (h : Reach K w) : Holds K w := by
  obtain ⟨as, t⟩ := h
  induction t with
  | none => exact .start K
  | more _ t ih => exact ih.turn hK t

theorem Reach.turn {K : List Live} {w x : World V} {a : Act V} (h : Reach K w) (t : Turn K w a x) :
    Reach K x := by
  obtain ⟨as, s⟩ := h; exact ⟨_, .more s t⟩

private theorem getElem?_map_some {α β : Type} (f : α → β) :
    ∀ {l : List α} {i : Nat} {x : α}, l[i]? = some x → (l.map f)[i]? = some (f x)
  | [], _, _, h => by simp at h
  | _ :: _, 0, _, h => by simp at h; subst h; simp
  | _ :: _, _ + 1, _, h => by simpa using getElem?_map_some f (by simpa using h)

private theorem nodup_getElem?_inj {α : Type} : ∀ {l : List α} {i j : Nat} {x : α},
    l.Nodup → l[i]? = some x → l[j]? = some x → i = j
  | [], _, _, _, _, hi, _ => by simp at hi
  | _ :: _, 0, 0, _, _, _, _ => rfl
  | _ :: _, 0, _ + 1, _, hnd, hi, hj => by
    simp only [List.nodup_cons] at hnd
    simp at hi hj
    subst hi
    exact absurd (List.mem_of_getElem? hj) hnd.1
  | _ :: _, _ + 1, 0, _, hnd, hi, hj => by
    simp only [List.nodup_cons] at hnd
    simp at hi hj
    subst hj
    exact absurd (List.mem_of_getElem? hi) hnd.1
  | _ :: _, _ + 1, _ + 1, _, hnd, hi, hj => by
    simp only [List.nodup_cons] at hnd
    exact congrArg Nat.succ (nodup_getElem?_inj hnd.2 (by simpa using hi) (by simpa using hj))

private theorem mem_endings_proj {u : Live} {g : List Nat} {e : Event} {r : State V}
    {x : Ending V} (hx : x ∈ endings u g e r) : x.flow = u.name ∧ x.given = g := by
  unfold endings at hx
  cases ho : e.over with
  | none => rw [ho] at hx; simp at hx
  | some t =>
    rw [ho] at hx
    simp only [List.mem_map] at hx
    obtain ⟨_, _, rfl⟩ := hx
    exact ⟨rfl, rfl⟩

private theorem ended_upd_iff {u : Live} {g : List Nat} {E : Ended V} {d : Sid} {b : Ans V}
    (hn : E d = none) (s : Sid) (a : Ans V) :
    (E s = some a ∨ (⟨u.name, g, s, a⟩ : Ending V) = ⟨u.name, g, d, b⟩) ↔
      upd E d (some b) s = some a := by
  by_cases hs : s = d
  · subst hs
    rw [hn, upd_same]
    constructor
    · rintro (hc | hc)
      · cases hc
      · cases hc; rfl
    · intro hc; cases hc; exact Or.inr rfl
  · rw [upd_other _ _ hs]
    constructor
    · rintro (h1 | hc)
      · exact h1
      · cases hc; exact absurd rfl hs
    · exact Or.inl

private theorem move_endings_iff {u : Live} {L : Log V} {g : List Nat} {σ τ : State V} {e : Event}
    (inv : Inv u.body (board L g) σ) (hm : Move u.body (board L g) σ e τ) (s : Sid) (a : Ans V) :
    (σ.ended s = some a ∨ (⟨u.name, g, s, a⟩ : Ending V) ∈ endings u g e τ) ↔
      τ.ended s = some a := by
  cases hm with
  | next => simp [endings, Event.over]
  | retry => simp [endings, Event.over]
  | @complete d ws h _ _ _ =>
    have hn : σ.ended d.id = none := (due_site u.body [] [] (board L g) d h).1
    have hend : endings u g (.complete d.id (σ.attempt d.id))
        { σ with ended := upd σ.ended d.id (some (.wrote ws)), held := upd σ.held d.id false } =
        [⟨u.name, g, d.id, .wrote ws⟩] := by
      simp only [endings, Event.over, upd_same]; rfl
    rw [hend, List.mem_singleton]
    exact ended_upd_iff hn s a
  | @choose d vs h _ _ _ _ =>
    have hn : σ.ended d.id = none := (due_site u.body [] [] (board L g) d h).1
    have hend : endings u g (.complete d.id (σ.attempt d.id))
        { σ with ended := upd σ.ended d.id (some (.chose vs)), held := upd σ.held d.id false } =
        [⟨u.name, g, d.id, .chose vs⟩] := by
      simp only [endings, Event.over, upd_same]; rfl
    rw [hend, List.mem_singleton]
    exact ended_upd_iff hn s a
  | @skip _ w ho =>
    rename_i t
    obtain ⟨d, hd, rfl⟩ := inv.held t ho
    have hn : σ.ended d.id = none := (due_site u.body [] [] (board L g) d hd).1
    have hend : endings u g (.skip d.id (σ.attempt d.id))
        { σ with ended := upd σ.ended d.id (some (.skip w)), held := upd σ.held d.id false } =
        [⟨u.name, g, d.id, .skip w⟩] := by
      simp only [endings, Event.over, upd_same]; rfl
    rw [hend, List.mem_singleton]
    exact ended_upd_iff hn s a

/-- **How every step ended is on the channel**, as it was, and nothing else is there. -/
theorem on_record {K : List Live} (hK : Named K) (hu : (K.map (·.name)).Nodup) {w : World V}
    (h : Reach K w) {i : Nat} {u : Live} {g : List Nat} (hi : K[i]? = some u) (s : Sid) (a : Ans V) :
    (⟨u.name, g, s, a⟩ : Ending V) ∈ w.ends ↔ ∃ p, w.pass i g = some p ∧ p.run.ended s = some a := by
  obtain ⟨as, ht⟩ := h
  induction ht with
  | none =>
    simp [World.start]
  | more prev t ih =>
    cases t with
    | post => exact ih
    | start hj hg hp =>
      rename_i j v k
      dsimp only
      by_cases e : i = j ∧ g = k
      · obtain ⟨rfl, rfl⟩ := e
        rw [ih, hp, set_same]
        constructor
        · rintro ⟨_, hc, _⟩; cases hc
        · rintro ⟨_, hp', hc⟩; cases hp'; simp [State.start] at hc
      · rw [ih, set_other _ _ e]
    | inside hj hp hm =>
      rename_i j v k q ev r
      dsimp only
      rw [List.mem_append, ih]
      by_cases e : i = j ∧ g = k
      · obtain ⟨rfl, rfl⟩ := e
        rw [hi] at hj; cases hj
        rw [hp, set_same]
        have hholds := holds hK ⟨_, prev⟩
        obtain ⟨u', hu', sg⟩ := hholds.pass i g q hp
        rw [hi] at hu'; cases hu'
        obtain ⟨es, m⟩ := sg.run
        have hd := hK u (List.mem_of_getElem? hi)
        have inv := Inv.moves (ids_nodup u.body [] [] hd.1 hd.2) m (.start ..)
        have hiff := move_endings_iff inv hm s a
        constructor
        · rintro (⟨p, hp', hpe⟩ | hmem)
          · cases hp'; exact ⟨⟨r, q.sent⟩, rfl, hiff.mp (Or.inl hpe)⟩
          · exact ⟨⟨r, q.sent⟩, rfl, hiff.mp (Or.inr hmem)⟩
        · rintro ⟨p, hp', hpe⟩
          cases hp'
          rcases hiff.mpr hpe with h1 | h2
          · exact Or.inl ⟨q, rfl, h1⟩
          · exact Or.inr h2
      · rw [set_other _ _ e]
        have hnot : (⟨u.name, g, s, a⟩ : Ending V) ∉ endings v k ev r := by
          intro hmem
          obtain ⟨hf, hg'⟩ := mem_endings_proj hmem
          have hmi : (K.map (·.name))[i]? = some u.name := getElem?_map_some (·.name) hi
          have hmj : (K.map (·.name))[j]? = some u.name := by
            rw [show u.name = v.name from hf]; exact getElem?_map_some (·.name) hj
          exact e ⟨nodup_getElem?_inj hu hmi hmj, hg'⟩
        simp [hnot]
    | publish hj hp hq =>
      rename_i j v k q ev
      dsimp only
      by_cases e : i = j ∧ g = k
      · obtain ⟨rfl, rfl⟩ := e
        rw [ih, hp, set_same]
        constructor
        · rintro ⟨p, hp', hpe⟩; cases hp'; exact ⟨⟨q.run, q.sent + 1⟩, rfl, hpe⟩
        · rintro ⟨p, hp', hpe⟩; cases hp'; exact ⟨q, rfl, hpe⟩
      · rw [ih, set_other _ _ e]
end Slick
