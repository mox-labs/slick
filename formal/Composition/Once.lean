import Composition.Defs
/-!
# The same item counts once under a name

A value stands for one produced item: which one it is, and not what it says. Choosing an item again, or
achieving a condition with it, puts it on the board again, and the board keeps that, since it says who chose
what and when. `once` is how such a list is handed over and counted: an item that is there more than once under
a name is taken where it was made or chosen last. A frame without a value is no item, and each stays.
-/
set_option autoImplicit false
namespace Slick
variable {V : Type} [DecidableEq V]

/-- What is handed over of a list of frames. -/
def once : Board V → Board V
  | [] => []
  | f :: k =>
    if f.val.isSome && k.any (fun g => g.name == f.name && g.val == f.val) then once k else f :: once k

theorem once_sublist : ∀ C : Board V, (once C).Sublist C
  | [] => by simp [once]
  | f :: k => by
    simp only [once]; split
    · exact (once_sublist k).cons _
    · exact (once_sublist k).cons_cons _

/-- Nothing is lost: each item is still there under each of its names. -/
theorem once_keeps : ∀ {C : Board V} {f : Frame V}, f ∈ C → ∃ g ∈ once C, g.name = f.name ∧ g.val = f.val
  | f :: k, g, h => by
    rcases List.mem_cons.mp h with rfl | h
    · simp only [once]; split
      · rename_i hc
        simp only [Bool.and_eq_true, List.any_eq_true, beq_iff_eq] at hc
        obtain ⟨_, x, hx, a, b⟩ := hc
        obtain ⟨y, hy, c, d⟩ := once_keeps hx
        exact ⟨y, hy, c.trans a, d.trans b⟩
      · exact ⟨g, List.mem_cons_self .., rfl, rfl⟩
    · obtain ⟨y, hy, e⟩ := once_keeps h
      simp only [once]; split
      · exact ⟨y, hy, e⟩
      · exact ⟨y, List.mem_cons_of_mem _ hy, e⟩

/-- Once: no item is there twice under a name. -/
theorem once_nodup : ∀ C : Board V,
    (((once C).filter (·.val.isSome)).map fun f => (f.name, f.val)).Nodup
  | [] => by simp [once]
  | f :: k => by
    simp only [once]; split
    · exact once_nodup k
    · rename_i hc
      cases hs : f.val.isSome with
      | false => simpa [List.filter_cons, hs] using once_nodup k
      | true =>
        rw [List.filter_cons]; simp only [hs, ite_true, List.map_cons, List.nodup_cons]
        refine ⟨fun hm => hc ?_, once_nodup k⟩
        obtain ⟨g, hg, e⟩ := List.mem_map.mp hm
        simp only [Prod.mk.injEq] at e
        simp only [hs, Bool.true_and, List.any_eq_true, Bool.and_eq_true, beq_iff_eq]
        exact ⟨g, (once_sublist k).subset (List.mem_filter.mp hg).1, e.1, e.2⟩

/-- A frame without a value is never left out. -/
theorem once_empties : ∀ C : Board V, (once C).filter (·.val.isNone) = C.filter (·.val.isNone)
  | [] => rfl
  | f :: k => by
    simp only [once]; split
    · rename_i hc
      have hs : f.val.isSome = true := by simp only [Bool.and_eq_true] at hc; exact hc.1
      have hn : f.val.isNone = false := by cases hv : f.val <;> simp_all
      rw [List.filter_cons]; simp [hn, once_empties k]
    · simp only [List.filter_cons, once_empties k]

/-- What came last is still last. -/
theorem once_last (f : Frame V) : ∀ C : Board V, ∃ D, once (C ++ [f]) = D ++ [f]
  | [] => ⟨[], by simp [once]⟩
  | g :: k => by
    obtain ⟨D, h⟩ := once_last f k
    simp only [List.cons_append, once]; split
    · exact ⟨D, h⟩
    · exact ⟨g :: D, by simp [h]⟩

theorem once_isEmpty (C : Board V) : (once C).isEmpty = C.isEmpty := by
  cases C with
  | nil => rfl
  | cons f k =>
    obtain ⟨g, hg, _⟩ := once_keeps (List.mem_cons_self (a := f) (l := k))
    cases h : once (f :: k) with
    | nil => rw [h] at hg; cases hg
    | cons _ _ => rfl

private theorem length_le_of_subset {α : Type} [DecidableEq α] :
    ∀ {l m : List α}, l.Nodup → l ⊆ m → l.length ≤ m.length
  | [], _, _, _ => Nat.zero_le _
  | a :: l, m, hn, h => by
    have ha : a ∈ m := h (List.mem_cons_self ..)
    have hn := List.nodup_cons.mp hn
    have : l ⊆ m.erase a := fun x hx =>
      (List.mem_erase_of_ne (fun e : x = a => hn.1 (e ▸ hx))).mpr (h (List.mem_cons_of_mem _ hx))
    have ih := length_le_of_subset hn.2 this
    rw [List.length_erase_of_mem ha] at ih
    have := List.length_pos_of_mem ha
    simp only [List.length_cons]; omega

/-- **No growth by repeating.** Of frames under one name that each hold one of the items `vs`, there are at
most as many left as there are items, however often each was put there. -/
theorem once_bound {C : Board V} {t : Name} {vs : List V}
    (h : ∀ f ∈ C, f.name = t ∧ ∃ v ∈ vs, f.val = some v) : (once C).length ≤ vs.length := by
  have sub := (once_sublist C).subset
  have hf : (once C).filter (·.val.isSome) = once C := by
    apply List.filter_eq_self.mpr
    intro f hm; obtain ⟨_, v, _, e⟩ := h f (sub hm); simp [e]
  have hn := once_nodup C
  rw [hf] at hn
  have hs : (once C).map (fun f => (f.name, f.val)) ⊆ vs.map (fun v => (t, some v)) := by
    intro p hp
    obtain ⟨f, hm, rfl⟩ := List.mem_map.mp hp
    obtain ⟨a, v, hv, e⟩ := h f (sub hm)
    exact List.mem_map.mpr ⟨v, hv, by rw [a, e]⟩
  simpa using length_le_of_subset hn hs

end Slick
