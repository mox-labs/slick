import Coordination.Delivers
/-!
# Flows that do not feed each other in a circle come to rest
-/
set_option autoImplicit false
namespace Slick
variable {V : Type}

/-! ## Measures compared from the first that differs -/

abbrev Three := Nat × Nat × Nat
def Three.lt : Three → Three → Prop := Prod.Lex (· < ·) (Prod.Lex (· < ·) (· < ·))
theorem Three.wf : WellFounded Three.lt :=
  (Prod.lex ⟨_, Nat.lt_wfRel.wf⟩ (Prod.lex ⟨_, Nat.lt_wfRel.wf⟩ ⟨_, Nat.lt_wfRel.wf⟩)).wf

/-- Among the first `n`, `f` is smaller at some place and equal before it. -/
def Below (n : Nat) (f g : Nat → Three) : Prop :=
  ∃ i, i < n ∧ Three.lt (f i) (g i) ∧ ∀ j, j < i → f j = g j

theorem Below.wf : ∀ n, WellFounded (Below n)
  | 0 => ⟨fun f => ⟨f, fun g ⟨_, h, _⟩ => absurd h (Nat.not_lt_zero _)⟩⟩
  | n + 1 => by
    refine Subrelation.wf (r := InvImage (Prod.Lex Three.lt (Below n))
      (fun f : Nat → Three => (f 0, fun i => f (i + 1)))) ?_
      (InvImage.wf _ (Prod.lex ⟨_, Three.wf⟩ ⟨_, Below.wf n⟩).wf)
    rintro f g ⟨i, hi, hl, he⟩
    cases i with
    | zero => exact Prod.Lex.left _ _ hl
    | succ i =>
      show Prod.Lex _ _ (f 0, _) (g 0, _)
      rw [he 0 (Nat.succ_pos _)]
      exact Prod.Lex.right _ ⟨i, Nat.lt_of_succ_lt_succ hi, hl, fun j hj => he (j + 1) (by omega)⟩

theorem Below.of_le {n i : Nat} {f g : Nat → Three} (hi : i < n) (h : Three.lt (f i) (g i))
    (hb : ∀ j, j < i → f j = g j ∨ Three.lt (f j) (g j)) : Below n f g := by
  induction i using Nat.strongRecOn with
  | _ i ih =>
    by_cases hx : ∃ j, j < i ∧ Three.lt (f j) (g j)
    · obtain ⟨j, hj, hl⟩ := hx
      exact ih j hj (by omega) hl (fun m hm => hb m (by omega))
    · exact ⟨i, hi, h, fun j hj => (hb j hj).resolve_right (fun hl => hx ⟨j, hj, hl⟩)⟩

/-! ## Who feeds whom -/

/-- `l` lists all the places, once each, and no flow is fed by one listed after it. -/
structure InLine (K : List Live) (l : List Nat) : Prop where
  all : ∀ i, i < K.length → i ∈ l
  lt : ∀ i ∈ l, i < K.length
  once : l.Nodup
  onward : l.Pairwise (fun i j => ∀ u v, K[i]? = some u → K[j]? = some v →
    ∀ p ∈ u.R, p ∉ v.P)

theorem line_inLine {K : List Live} : ∀ (n : Nat) (W l : List Nat), W.Nodup → line K n W = some l →
    (∀ i, i ∈ l ↔ i ∈ W) ∧ l.Nodup ∧ l.Pairwise (fun i j => ∀ u v, K[i]? = some u →
      K[j]? = some v → ∀ p ∈ u.R, p ∉ v.P)
  | n, [], l, _, h => by cases n <;> simp [line] at h <;> subst h <;> simp
  | 0, _ :: _, l, _, h => by simp [line] at h
  | n + 1, x :: W, l, nd, h => by
    unfold line at h
    split at h
    · cases h
    · rename_i i hf
      obtain ⟨m, hm, rfl⟩ := Option.map_eq_some_iff.mp h
      have hi := List.mem_of_find?_eq_some hf
      have hp := List.find?_some hf
      obtain ⟨a, b, c⟩ := line_inLine n _ m (nd.erase i) hm
      have mem : ∀ j, j ∈ m ↔ j ≠ i ∧ j ∈ x :: W := fun j => by rw [a j, nd.mem_erase_iff]
      refine ⟨fun j => ?_, List.nodup_cons.mpr ⟨fun h => ((mem i).mp h).1 rfl, b⟩,
        List.pairwise_cons.mpr ⟨fun j hj u v hu hv p hr hw => ?_, c⟩⟩
      · rw [List.mem_cons, mem j]
        by_cases e : j = i
        · subst e; simp [hi]
        · simp [e]
      · obtain ⟨hne, hj⟩ := (mem j).mp hj
        have := List.all_eq_true.mp hp j hj
        simp only [Bool.or_eq_true, beq_iff_eq, hne, false_or, line.fed, hu, hv, feeds,
          Bool.not_eq_true', List.any_eq_false, List.contains_iff_mem] at this
        exact this p hw hr

theorem onward_inLine {K : List Live} (h : onward K = true) : ∃ l, InLine K l := by
  obtain ⟨l, hl⟩ := Option.isSome_iff_exists.mp h
  obtain ⟨a, b, c⟩ := line_inLine _ _ l List.nodup_range hl
  exact ⟨l, fun i hi => (a i).mpr (List.mem_range.mpr hi), fun i hi => List.mem_range.mp ((a i).mp hi), b, c⟩

/-- **And only feedback is left out.** If there is no such order, some of the flows are each fed by
another of them. -/
theorem feedback {K : List Live} (h : onward K = false) :
    ∃ W : List Nat, W ≠ [] ∧ ∀ i ∈ W, ∃ j ∈ W, j ≠ i ∧ ∃ u v, K[j]? = some u ∧
      K[i]? = some v ∧ ∃ p ∈ u.P, p ∈ v.R := by
  have go : ∀ (n : Nat) (W : List Nat), W.length ≤ n → line K n W = none →
      ∃ W : List Nat, W ≠ [] ∧ ∀ i ∈ W, ∃ j ∈ W, j ≠ i ∧ line.fed K j i = true := by
    intro n
    induction n with
    | zero => intro W hn hl; cases W <;> simp [line] at hn hl
    | succ n ih =>
      intro W hn hl
      cases W with
      | nil => simp [line] at hl
      | cons x W =>
        unfold line at hl
        split at hl
        · rename_i hf
          refine ⟨x :: W, by simp, fun i hi => ?_⟩
          have := List.find?_eq_none.mp hf i hi
          simp only [List.all_eq_true, Bool.or_eq_true, beq_iff_eq, Bool.not_eq_true', Classical.not_forall,
            not_or, Bool.not_eq_false] at this
          obtain ⟨j, hj, hne, hf⟩ := this
          exact ⟨j, hj, hne, hf⟩
        · rename_i i hf
          rw [Option.map_eq_none_iff] at hl
          refine ih _ ?_ hl
          rw [List.length_erase_of_mem (List.mem_of_find?_eq_some hf)]
          simp at hn ⊢; omega
  obtain ⟨W, a, b⟩ := go _ _ (by simp) (Option.isSome_eq_false_iff.mp h |> Option.isNone_iff_eq_none.mp)
  refine ⟨W, a, fun i hi => ?_⟩
  obtain ⟨j, hj, hne, hf⟩ := b i hi
  refine ⟨j, hj, hne, ?_⟩
  unfold line.fed at hf
  split at hf
  · rename_i u v hu hv
    obtain ⟨p, hp, hr⟩ := List.any_eq_true.mp hf
    exact ⟨u, v, hu, hv, p, hp, by simpa using hr⟩
  · cases hf

/-! ## What is left for each flow to do -/

def sumTo (f : Nat → Nat) (n : Nat) : Nat := ((List.range n).map f).sum

theorem sumTo_succ (f : Nat → Nat) (n : Nat) : sumTo f (n + 1) = sumTo f n + f n := by
  simp [sumTo, List.range_succ]

theorem sumTo_congr {f g : Nat → Nat} : ∀ {n : Nat}, (∀ m, m < n → f m = g m) → sumTo f n = sumTo g n
  | 0, _ => rfl
  | n + 1, h => by
    rw [sumTo_succ, sumTo_succ, sumTo_congr (fun m hm => h m (by omega)), h n (by omega)]

theorem sumTo_lt {f g : Nat → Nat} {m : Nat} : ∀ {n : Nat}, m < n → f m < g m →
    (∀ k, k < n → k ≠ m → f k = g k) → sumTo f n < sumTo g n
  | 0, h, _, _ => absurd h (Nat.not_lt_zero _)
  | n + 1, h, hl, he => by
    rw [sumTo_succ, sumTo_succ]
    by_cases e : m = n
    · subst e; rw [sumTo_congr (fun k hk => he k (by omega) (by omega))]; omega
    · have := sumTo_lt (n := n) (by omega) hl (fun k hk => he k (by omega))
      rw [he n (by omega) (fun h => e h.symm)]; omega

private theorem map_sum_cons {α : Type} (f : α → Nat) (x : α) (l : List α) :
    ((x :: l).map f).sum = f x + (l.map f).sum := by
  simp

private theorem map_sum_congr {α : Type} {f g : α → Nat} : ∀ {l : List α},
    (∀ x ∈ l, f x = g x) → (l.map f).sum = (l.map g).sum
  | [], _ => rfl
  | x :: l, h => by
    rw [map_sum_cons, map_sum_cons, h x (List.mem_cons_self ..),
      map_sum_congr (fun y hy => h y (List.mem_cons_of_mem _ hy))]

private theorem map_sum_le {α : Type} {f g : α → Nat} : ∀ {l : List α},
    (∀ x ∈ l, f x ≤ g x) → (l.map f).sum ≤ (l.map g).sum
  | [], _ => Nat.le_refl _
  | x :: l, h => by
    rw [map_sum_cons, map_sum_cons]
    have hx := h x (List.mem_cons_self ..)
    have hl := map_sum_le (fun y hy => h y (List.mem_cons_of_mem _ hy))
    omega

private theorem map_sum_lt {α : Type} {f g : α → Nat} {a : α} : ∀ {l : List α},
    a ∈ l → f a < g a → (∀ x ∈ l, f x ≤ g x) → (l.map f).sum < (l.map g).sum
  | [], hm, _, _ => by simp at hm
  | x :: l, hm, hlt, hle => by
    rw [map_sum_cons, map_sum_cons]
    rcases List.mem_cons.mp hm with rfl | hm
    · have hl := map_sum_le (fun y hy => hle y (List.mem_cons_of_mem _ hy))
      omega
    · have hx := hle x (List.mem_cons_self ..)
      have hl := map_sum_lt hm hlt (fun y hy => hle y (List.mem_cons_of_mem _ hy))
      omega

private def unstarted (w : World V) (i : Nat) (g : List Nat) : Nat :=
  if (w.pass i g).isNone then 1 else 0

private def remMoves (u : Live) (w : World V) (i : Nat) (g : List Nat) : Nat :=
  match w.pass i g with
  | none => 0
  | some p => total p.run (ids (sites u.body [] []))

private def remUnsent (u : Live) (w : World V) (i : Nat) (g : List Nat) : Nat :=
  match w.pass i g with
  | none => 0
  | some p => (queue u w.log g p.run).length - p.sent

private def todo (K : List Live) (w : World V) (i : Nat) : Three :=
  match K[i]? with
  | none => (0, 0, 0)
  | some u =>
    (((work u w.log).map (unstarted w i)).sum,
     ((work u w.log).map (remMoves u w i)).sum,
     ((work u w.log).map (remUnsent u w i)).sum)

private def remaining (K : List Live) (l : List Nat) (w : World V) (n : Nat) : Three :=
  match l[n]? with
  | none => (0, 0, 0)
  | some i => todo K w i

private theorem todo_add {K : List Live} {w : World V} {j : Nat} {v : Live} (hv : K[j]? = some v)
    {e : Entry V} (hn : e.author = v.name ∨ e.name ∉ v.R) :
    todo K { w with log := w.log ++ [e] } j = todo K w j := by
  have hw : work v (w.log ++ [e]) = work v w.log := by
    rcases hn with ha | hr
    · exact work_own ha
    · exact work_unused hr
  have hL : w.log <+: w.log ++ [e] := List.prefix_append ..
  have hq : ∀ g ∈ work v w.log,
      remUnsent v { w with log := w.log ++ [e] } j g = remUnsent v w j g := by
    intro g hg
    have hb : board (w.log ++ [e]) g = board w.log g := board_stands hL (work_lt hg)
    unfold remUnsent
    dsimp only
    cases w.pass j g with
    | none => rfl
    | some p => simp only [queue_stands p.run hb]
  unfold todo
  rw [hv]
  dsimp only
  rw [hw]
  have h1 : ∀ g ∈ work v w.log,
      unstarted { w with log := w.log ++ [e] } j g = unstarted w j g := fun _ _ => rfl
  have h2 : ∀ g ∈ work v w.log,
      remMoves v { w with log := w.log ++ [e] } j g = remMoves v w j g := fun _ _ => rfl
  rw [map_sum_congr h1, map_sum_congr h2, map_sum_congr hq]

private theorem less_to_do {K : List Live} (hK : Named K) {l : List Nat} (hl : InLine K l)
    {w x : World V} {a : Act V} (h : Holds K w) (t : Turn K w a x) (ha : a.renews = false) :
    Below l.length (remaining K l x) (remaining K l w) := by
  have at_ : ∀ {i : Nat} {u : Live}, K[i]? = some u → Three.lt (todo K x i) (todo K w i) →
      (∀ (j : Nat) (v : Live), j ≠ i → K[j]? = some v → (∀ p ∈ v.R, p ∉ u.P) →
        todo K x j = todo K w j) →
      Below l.length (remaining K l x) (remaining K l w) := by
    intro i u hu hlt hsame
    obtain ⟨n, hn, e⟩ := List.getElem_of_mem (hl.all i (List.getElem?_eq_some_iff.mp hu).1)
    refine Below.of_le hn ?_ (fun m hm => Or.inl ?_)
    · simp only [remaining, List.getElem?_eq_getElem hn, e]; exact hlt
    · have hm' : m < l.length := Nat.lt_trans hm hn
      simp only [remaining, List.getElem?_eq_getElem hm']
      have hj := hl.lt _ (List.getElem_mem hm')
      refine hsame _ _ (fun e' => ?_) (List.getElem?_eq_getElem hj) ?_
      · have := (hl.once.getElem_inj (hi := hm') (hj := hn)).mp (e'.trans e.symm)
        omega
      · exact List.pairwise_iff_getElem.mp hl.onward m n hm' hn hm _ _
          (List.getElem?_eq_getElem hj) (by rw [e]; exact hu)
  have same_todo : ∀ {j : Nat} {x' : World V}, x'.log = w.log → (∀ k, x'.pass j k = w.pass j k) →
      todo K x' j = todo K w j := by
    intro j x' hlog hpass
    unfold todo
    cases K[j]? with
    | none => rfl
    | some v =>
      dsimp only
      rw [hlog]
      have h1 : ∀ g ∈ work v w.log, unstarted x' j g = unstarted w j g := fun g _ => by
        simp only [unstarted, hpass]
      have h2 : ∀ g ∈ work v w.log, remMoves v x' j g = remMoves v w j g := fun g _ => by
        simp only [remMoves, hpass]
      have h3 : ∀ g ∈ work v w.log, remUnsent v x' j g = remUnsent v w j g := fun g _ => by
        simp only [remUnsent, hlog, hpass]
      rw [map_sum_congr h1, map_sum_congr h2, map_sum_congr h3]
  have same : ∀ {i : Nat} {g k : List Nat} {p : Pass V}, k ≠ g → w.set i g p i k = w.pass i k :=
    fun hk => set_other w _ (fun h => hk h.2)
  cases t with
  | post => cases ha
  | start hu hg hp =>
    rename_i i u g
    refine at_ hu ?_ (fun j _ hj _ _ => same_todo rfl (fun k => set_other w _ (fun h => hj h.1)))
    unfold todo
    rw [hu]
    dsimp only
    refine Prod.Lex.left _ _ (map_sum_lt hg ?_ (fun k _ => ?_))
    · simp [unstarted, set_same, hp]
    · by_cases ek : k = g
      · subst ek; simp [unstarted, set_same, hp]
      · simp only [unstarted, same ek]; exact Nat.le_refl _
  | inside hu hp hm =>
    rename_i i u g p e r
    refine at_ hu ?_ (fun j _ hj _ _ => same_todo rfl (fun k => set_other w _ (fun h => hj h.1)))
    obtain ⟨v, hv, s⟩ := h.pass i g p hp
    rw [hu] at hv; cases hv
    obtain ⟨es, ms⟩ := s.run
    have hd := hK u (List.mem_of_getElem? hu)
    have nd := ids_nodup u.body [] [] hd.1 hd.2
    have less := move_total nd (Inv.moves nd ms (.start ..)) hm
    have hr : e.isRetry = false := ha
    simp only [hr, Bool.false_eq_true, ite_false] at less
    have e1 : ((work u w.log).map (unstarted ⟨w.log, w.ends ++ endings u g e r, w.set i g ⟨r, p.sent⟩⟩ i)).sum =
        ((work u w.log).map (unstarted w i)).sum := map_sum_congr fun k _ => by
      by_cases ek : k = g
      · subst ek; simp [unstarted, hp, set_same]
      · simp only [unstarted, same ek]
    unfold todo
    rw [hu]
    dsimp only
    rw [e1]
    refine Prod.Lex.right _ (Prod.Lex.left _ _ (map_sum_lt s.work ?_ (fun k _ => ?_)))
    · dsimp only [remMoves]; rw [set_same, hp]; dsimp only; omega
    · by_cases ek : k = g
      · subst ek; dsimp only [remMoves]; rw [set_same, hp]; dsimp only; omega
      · dsimp only [remMoves]; rw [same ek]; exact Nat.le_refl _
  | publish hu hp hq =>
    rename_i i u g p e
    obtain ⟨v, hv, s⟩ := h.pass i g p hp
    rw [hu] at hv; cases hv
    obtain ⟨hne, hau, _, _⟩ := mem_queue.mp (List.mem_of_getElem? hq)
    have hlen := (List.getElem?_eq_some_iff.mp hq).1
    have add : ∀ (j : Nat) (v : Live), K[j]? = some v → (e.author = v.name ∨ e.name ∉ v.R) →
        todo K ⟨w.log ++ [e], w.ends, w.set i g ⟨p.run, p.sent + 1⟩⟩ j =
          todo K { w with pass := w.set i g ⟨p.run, p.sent + 1⟩ } j :=
      fun j v hv hx => todo_add (w := { w with pass := w.set i g ⟨p.run, p.sent + 1⟩ }) hv hx
    refine at_ hu ?_ (fun j v hj hv hx => ?_)
    · rw [add i u hu (Or.inl hau)]
      have e1 : ((work u w.log).map (unstarted { w with pass := w.set i g ⟨p.run, p.sent + 1⟩ } i)).sum =
          ((work u w.log).map (unstarted w i)).sum := map_sum_congr fun k _ => by
        by_cases ek : k = g
        · subst ek; simp [unstarted, hp, set_same]
        · simp only [unstarted, same ek]
      have e2 : ((work u w.log).map (remMoves u { w with pass := w.set i g ⟨p.run, p.sent + 1⟩ } i)).sum =
          ((work u w.log).map (remMoves u w i)).sum := map_sum_congr fun k _ => by
        by_cases ek : k = g
        · subst ek; dsimp only [remMoves]; rw [set_same, hp]
        · dsimp only [remMoves]; rw [same ek]
      unfold todo
      rw [hu]
      dsimp only
      rw [e1, e2]
      refine Prod.Lex.right _ (Prod.Lex.right _ (map_sum_lt s.work ?_ (fun k _ => ?_)))
      · dsimp only [remUnsent]; rw [set_same, hp]; dsimp only; omega
      · by_cases ek : k = g
        · subst ek; dsimp only [remUnsent]; rw [set_same, hp]; dsimp only; omega
        · dsimp only [remUnsent]; rw [same ek]; exact Nat.le_refl _
    · rw [add j v hv (Or.inr (fun hr => hx _ hr hne))]
      exact same_todo rfl (fun k => set_other w _ (fun h => hj h.1))

private theorem auto_not_renews {a : Act V} (h : a.auto = true) : a.renews = false := by
  cases a with
  | post _ => cases h
  | start _ _ => rfl
  | publish _ _ => rfl
  | inside _ _ e =>
    cases e with
    | next _ => rfl
    | complete _ _ => cases h
    | retry _ _ => cases h
    | skip _ _ => cases h

/-- **It goes quiet.** Flows that do not feed each other in a circle cannot go on for ever by themselves:
however long it runs, someone has again put something on the channel or had a step tried again. -/
theorem goes_quiet {K : List Live} (hK : Named K) (ho : onward K = true)
    (w : Nat → World V) (a : Nat → Act V) (h0 : Reach K (w 0))
    (ht : ∀ n, Turn K (w n) (a n) (w (n + 1))) (N : Nat) : ∃ n, N ≤ n ∧ (a n).renews = true := by
  obtain ⟨l, hl⟩ := onward_inLine ho
  apply Classical.byContradiction
  intro hn
  have own : ∀ n, N ≤ n → (a n).renews = false := by
    intro n h; cases hx : (a n).renews with
    | false => rfl
    | true => exact absurd ⟨n, h, hx⟩ hn
  have hr : ∀ n, Reach K (w n) := by
    intro n; induction n with
    | zero => exact h0
    | succ n ih => exact ih.turn (ht n)
  have go : ∀ f, ∀ n, N ≤ n → remaining K l (w n) = f → False := by
    intro f
    induction f using (Below.wf l.length).induction with
    | _ f ih =>
      intro n hN he
      subst he
      exact ih _ (less_to_do hK hl (holds hK (hr n)) (ht n) (own n hN)) (n + 1) (by omega) rfl
  exact go _ N (Nat.le_refl _) rfl

/-- **And it comes to rest.** From wherever such flows are, what slick does by itself leads to a moment
when it has nothing more to do. Then `answered` says what is on the channel. -/
theorem comes_to_rest {K : List Live} (hK : Named K) (ho : onward K = true) {w : World V}
    (h : Reach K w) : ∃ as x, Turns K w as x ∧ (∀ a ∈ as, a.auto = true) ∧ Still K x := by
  obtain ⟨l, hl⟩ := onward_inLine ho
  have go : ∀ f, ∀ y : World V, Reach K y → remaining K l y = f → ∀ as, Turns K w as y →
      (∀ a ∈ as, a.auto = true) →
      ∃ as x, Turns K w as x ∧ (∀ a ∈ as, a.auto = true) ∧ Still K x := by
    intro f
    induction f using (Below.wf l.length).induction with
    | _ f ih =>
      intro y hy he as t hauto
      subst he
      by_cases hs : Still K y
      · exact ⟨as, y, t, hauto, hs⟩
      · simp only [Still, Classical.not_forall, Classical.not_not] at hs
        obtain ⟨a, x, ha, tx⟩ := hs
        refine ih _ (less_to_do hK hl (holds hK hy) tx (auto_not_renews ha)) x (hy.turn tx) rfl _
          (.more t tx) (fun b hb => ?_)
        rcases List.mem_append.mp hb with hb | hb
        · exact hauto b hb
        · simp at hb; exact hb ▸ ha
  exact go _ w h rfl [] .none (by simp)

end Slick
