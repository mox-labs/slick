import Composition.Settle
import Composition.Missing
/-!
# What an integrator is told of what is missing

The construct keeps, beside the frames, the steps that added nothing and why. Nothing of that is lost and
nothing is made up (`lost_grown`). An integrator is shown every round (`all_rounds`) and branch whose steps can
add a name it requires, and every step that added nothing but for those in other rounds and branches (`prune_lost`).
-/
set_option autoImplicit false
namespace Slick
variable {V : Type}

/-- All the steps a construct says added nothing. -/
def Tree.lost : Tree V → List (Sid × Lost)
  | .nil => []
  | .wrote _ _ ms k => ms ++ k.lost
  | .given t k => t.lost ++ k.lost
  | .rounds _ t k => t.lost ++ k.lost
  | .branches _ t k => t.lost ++ k.lost
  | .part _ _ t k => t.lost ++ k.lost

theorem mem_lostOf {E : Ended V} {ss : List Site} {m : List Sid} {x : Sid × Lost} :
    x ∈ lostOf E ss m ↔ (∃ w, (∃ σ ∈ ss, σ.id = x.1) ∧ E x.1 = some (.skip w) ∧ x.2 = .skipped w) ∨
      (x.1 ∈ m ∧ x.2 = .passedOver) := by
  obtain ⟨s, l⟩ := x
  simp only [lostOf, List.mem_append, List.mem_filterMap, List.mem_map, Prod.mk.injEq]
  constructor
  · rintro (⟨σ, hσ, h⟩ | ⟨t, ht, rfl, rfl⟩)
    · split at h
      · rename_i w hw; cases h; exact Or.inl ⟨w, ⟨σ, hσ, rfl⟩, hw, rfl⟩
      · cases h
    · exact Or.inr ⟨ht, rfl⟩
  · rintro (⟨w, ⟨σ, hσ, rfl⟩, hw, rfl⟩ | ⟨h, rfl⟩)
    · exact Or.inl ⟨σ, hσ, by simp [hw]⟩
    · exact Or.inr ⟨s, h, rfl, rfl⟩

private theorem split_lost {E : Ended V} {a b : List Site} {m n : List Sid} {x : Sid × Lost} :
    x ∈ lostOf E (a ++ b) (m ++ n) ↔ x ∈ lostOf E a m ∨ x ∈ lostOf E b n := by
  simp only [lostOf, List.filterMap_append, List.map_append, List.mem_append]
  constructor
  · rintro ((h | h) | (h | h)) <;> simp [h]
  · rintro ((h | h) | (h | h)) <;> simp [h]

/-- **Told all of it, and only that.** When a list of steps is over, the steps its construct says added nothing
are those that were skipped, each with its reason, and those passed over, at any depth. -/
theorem lost_grown (E : Ended V) (B : Body) : ∀ (pre : Sid) (rs : List Nat) (C : Board V),
    (walk E B pre rs C).done = true → ∀ x,
      x ∈ (grown E B pre rs C).lost ↔ x ∈ lostOf E (sites B pre rs) (walk E B pre rs C).missed := by
  induction B with
  | nil => intros; simp [grown, Tree.lost, walk, Out.empty, sites, lostOf]
  | step n Rc Pc Rs Ps k ih =>
    intro pre rs C hd x
    simp only [walk] at hd ⊢
    obtain ⟨d1, d2, _, e2⟩ := andThen_parts hd
    rw [e2]
    simp only [grown, d1, ite_true, Tree.lost, List.mem_append, ih _ _ _ d2, sites]
    exact (split_lost (a := [_])).symm
  | flow n R P I B k _ ih =>
    intro pre rs C hd x
    simp only [walk] at hd ⊢
    obtain ⟨d1, d2, _, e2⟩ := andThen_parts hd
    rw [e2]
    simp only [grown, d1, ite_true, Tree.lost, List.mem_append, ih _ _ _ d2, sites]
    exact split_lost.symm
  | loop n K B k ihB ih =>
    intro pre rs C hd x
    simp only [walk] at hd ⊢
    obtain ⟨d1, d2, _, e2⟩ := andThen_parts hd
    rw [e2]
    simp only [grown, d1, ite_true, Tree.lost, List.mem_append, ih _ _ _ d2, sites]
    rw [split_lost]
    have go : ∀ (m j : Nat) (D : Board V), (rounds (fun j => walk E B pre (rs ++ [j])) m j D).done = true →
        (x ∈ (roundTrees (out B) (fun j => walk E B pre (rs ++ [j])) (fun j => grown E B pre (rs ++ [j])) m j D).lost ↔
          x ∈ lostOf E ((List.range' j m).flatMap fun j => sites B pre (rs ++ [j]))
            (rounds (fun j => walk E B pre (rs ++ [j])) m j D).missed) := by
      intro m
      induction m with
      | zero => intros; simp [roundTrees, Tree.lost, rounds, Out.empty, lostOf]
      | succ m im =>
        intro j D h
        simp only [rounds] at h ⊢
        obtain ⟨c1, c2, _, c4⟩ := andThen_parts h
        rw [c4, List.range'_succ, List.flatMap_cons, split_lost]
        simp only [roundTrees, c1, ite_true, Tree.lost, List.mem_append, ihB _ _ _ c1, im _ _ c2]
    rw [go K 1 C d1]
  | par ns l r k ihl ihr ih =>
    intro pre rs C hd x
    simp only [walk] at hd ⊢
    obtain ⟨d1, d2, _, e2⟩ := andThen_parts hd
    rw [e2]
    have both : (walk E l pre rs C).done = true ∧ (walk E r pre rs C).done = true := by
      unfold parOut at d1; split at d1
      · rename_i h; simpa using h
      · simp at d1
    have em : (parOut (walk E l pre rs C) (walk E r pre rs C)).missed =
        (walk E l pre rs C).missed ++ (walk E r pre rs C).missed := by
      unfold parOut; split <;> rfl
    simp only [grown, d1, ite_true, Tree.lost, List.append_nil, List.mem_append, ih _ _ _ d2, sites]
    rw [em, split_lost, split_lost, ihl _ _ _ both.1, ihr _ _ _ both.2]

/-- Every round of a loop that is over has its part, empty or not. -/
theorem all_rounds {ps : List Name} {f : Nat → Board V → Out V} {g : Nat → Board V → Tree V} :
    ∀ (k j : Nat) (C : Board V), (rounds f k j C).done = true →
      (roundTrees ps f g k j C).parts.map (·.1) = List.range' j k
  | 0, _, _, _ => rfl
  | k + 1, j, C, h => by
    simp only [rounds] at h
    obtain ⟨a, b, _, _⟩ := andThen_parts h
    simp only [roundTrees, a, ite_true, Tree.parts, List.map_cons, List.range'_succ]
    rw [all_rounds k (j + 1) _ b]

/-- Cutting down keeps every round and branch in its place and with its number; those that have nothing to do with
the names are empty. -/
theorem prune_numbers (R : List Name) : ∀ t : Tree V, (t.prune R).parts.map (·.1) = t.parts.map (·.1)
  | .part _ _ _ k => by simp [Tree.prune, Tree.parts, prune_numbers R k]
  | .nil | .wrote .. | .given .. | .rounds .. | .branches .. => rfl

/-- Every round and branch in a construct is of steps that can add one of the names. -/
def Tree.AllCan (R : List Name) : Tree V → Prop
  | .nil => True
  | .wrote _ _ _ k => k.AllCan R
  | .given t k => t.AllCan R ∧ k.AllCan R
  | .rounds _ t k => t.AllCan R ∧ k.AllCan R
  | .branches _ t k => t.AllCan R ∧ k.AllCan R
  | .part _ ps t k => ps.any R.contains = true ∧ t.AllCan R ∧ k.AllCan R

/-- **Nothing is kept from an integrator.** Cut down to the names it requires, a construct still has every step that
added nothing, where every round and branch can add one of the names. -/
theorem prune_lost {R : List Name} {t : Tree V} (h : t.AllCan R) : (t.prune R).lost = t.lost := by
  induction t <;> simp_all [Tree.prune, Tree.lost, Tree.AllCan]

/-- And nothing is made up. -/
theorem prune_honest (R : List Name) (t : Tree V) : (t.prune R).lost ⊆ t.lost := by
  induction t with
  | nil => simp [Tree.prune]
  | wrote _ _ ms _ ih =>
    simp only [Tree.prune, Tree.lost]
    exact List.append_subset.mpr ⟨List.subset_append_left .., fun _ h => List.mem_append_right _ (ih h)⟩
  | given _ _ iht ihk | rounds _ _ _ iht ihk | branches _ _ _ iht ihk =>
    simp only [Tree.prune, Tree.lost]
    exact List.append_subset.mpr
      ⟨fun _ h => List.mem_append_left _ (iht h), fun _ h => List.mem_append_right _ (ihk h)⟩
  | part _ _ _ _ iht ihk =>
    simp only [Tree.prune, Tree.lost]
    refine List.append_subset.mpr ⟨fun _ h => ?_, fun _ h => List.mem_append_right _ (ihk h)⟩
    split at h
    · exact List.mem_append_left _ (iht h)
    · cases h

end Slick
