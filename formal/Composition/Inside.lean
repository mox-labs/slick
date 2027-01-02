import Composition.Run
/-!
# The boards inside a run

A flow used as a step works on a board of its own. The outer board gets what that flow provides and
nothing else, so later steps depend on nothing else. The inner board is still there to look at: it is
worked out from the same answers, at any depth.
-/
set_option autoImplicit false
namespace Slick
variable {V : Type}

def roundBoards (f : Nat → Board V → Out V) (g : Nat → Board V → List (Sid × Board V)) :
    Nat → Nat → Board V → List (Sid × Board V)
  | 0, _, _ => []
  | k + 1, j, C => g j C ++ if (f j C).done then roundBoards f g k (j + 1) (C ++ (f j C).adds) else []

/-- The board of each flow used as a step that has begun, with that step's id. A flow comes before
those inside it. -/
def boards (E : Ended V) : Body → Sid → List Nat → Board V → List (Sid × Board V)
  | .nil, _, _, _ => []
  | .step n Rc Pc Rs Ps k, pre, rs, C =>
    let o := stepOut E (pre ++ [(n, rs)]) n Rc Pc Rs Ps C
    if o.done then boards E k pre rs (C ++ o.adds) else []
  | .flow n R P _ B k, pre, rs, C =>
    let id := pre ++ [(n, rs)]
    let o := flowOut id n R P (walk E B id []) C
    (if ready R C then
      (id, restrict R C ++ (walk E B id [] (restrict R C)).adds) :: boards E B id [] (restrict R C)
     else []) ++ if o.done then boards E k pre rs (C ++ o.adds) else []
  | .loop _ K B k, pre, rs, C =>
    let o := rounds (fun j => walk E B pre (rs ++ [j])) K 1 C
    roundBoards (fun j => walk E B pre (rs ++ [j])) (fun j => boards E B pre (rs ++ [j])) K 1 C ++
      if o.done then boards E k pre rs (C ++ o.adds) else []
  | .par _ l r k, pre, rs, C =>
    let o := parOut (walk E l pre rs C) (walk E r pre rs C)
    boards E l pre rs C ++ boards E r pre rs C ++ if o.done then boards E k pre rs (C ++ o.adds) else []

/-- **What comes out was inside.** Each frame a flow hands back is one its own steps added, of a name it
provides, under the step's name on the outer board. -/
theorem came_from_inside {id : Sid} {n : Name} {R P : List Name} {inner : Board V → Out V}
    {C : Board V} {f : Frame V} (h : f ∈ (flowOut id n R P inner C).adds) :
    f.writer = n ∧ f.name ∈ P ∧
      ∃ g ∈ restrict R C ++ (inner (restrict R C)).adds, g.name = f.name ∧ g.val = f.val := by
  unfold flowOut at h
  split at h
  · dsimp only at h
    split at h
    · simp only [rename, List.mem_map] at h
      obtain ⟨g, hg, rfl⟩ := h
      simp only [restrict, List.mem_filter, List.contains_iff_mem] at hg
      exact ⟨rfl, hg.2, g, List.mem_append_right _ hg.1, rfl, rfl⟩
    · simp at h
  · simp at h

end Slick
