import Composition.Run
/-!
# Why flows compose

A flow used as a step is a component like any other, and a part of a flow can be exchanged for
another that asks no more and gives no less.
-/
set_option autoImplicit false
namespace Slick
variable {V : Type}

/-- One list of steps after another. -/
def Body.seq : Body → Body → Body
  | .nil, Y => Y
  | .step n Rc Pc Rs Ps k, Y => .step n Rc Pc Rs Ps (k.seq Y)
  | .flow n R P I B k, Y => .flow n R P I B (k.seq Y)
  | .loop n K B k, Y => .loop n K B (k.seq Y)
  | .par ns l r k, Y => .par ns l r (k.seq Y)

theorem andThen_assoc (a : Out V) (f : Board V → Out V) (g : Board V → Out V) :
    (a.andThen f).andThen g = a.andThen (fun D => (f D).andThen (fun D' => g (D ++ D'))) := by
  unfold Out.andThen
  cases h : a.done <;> simp [h]
  cases h' : (f a.adds).done <;> simp [h']

/-- **Sequence.** Running two lists of steps joined is running the first, and then the second on
the board it left. -/
theorem walk_seq (E : Ended V) (X Y : Body) : ∀ (pre : Sid) (rs : List Nat) (C : Board V),
    walk E (X.seq Y) pre rs C = (walk E X pre rs C).andThen (fun D => walk E Y pre rs (C ++ D)) := by
  induction X with
  | nil => intro pre rs C; simp [Body.seq, walk, Out.andThen, Out.empty]
  | step n Rc Pc Rs Ps k ih => intros; simp only [Body.seq, walk, ih, andThen_assoc, List.append_assoc]
  | flow n R P I B k _ ih => intros; simp only [Body.seq, walk, ih, andThen_assoc, List.append_assoc]
  | loop n K B k _ ih => intros; simp only [Body.seq, walk, ih, andThen_assoc, List.append_assoc]
  | par ns l r k _ _ ih => intros; simp only [Body.seq, walk, ih, andThen_assoc, List.append_assoc]

theorem out_seq (X Y : Body) : out (X.seq Y) = out X ++ out Y := by
  induction X <;> simp_all [Body.seq, out]

theorem Fed.more {B : Body} : ∀ {A A' : List Name}, Fed B A → A ⊆ A' → Fed B A' := by
  have g : ∀ {A A' X : List Name}, A ⊆ A' → A ++ X ⊆ A' ++ X := by
    intro A A' X h t ht; simp only [List.mem_append] at *; exact ht.imp (fun x => h x) id
  induction B with
  | nil => intros; trivial
  | step n Rc Pc Rs Ps k ih => intro A A' h s; exact ⟨fun _ m => s (h.1 m), ih h.2 (g s)⟩
  | flow n R P I B k _ ih => intro A A' h s; exact ⟨fun _ m => s (h.1 m), h.2.1, ih h.2.2 (g s)⟩
  | loop n K B k ihB ih => intro A A' h s; exact ⟨ihB h.1 s, ih h.2 (g s)⟩
  | par ns l r k ihl ihr ih =>
    intro A A' h s; exact ⟨ihl h.1 s, ihr h.2.1 s, ih h.2.2 (g s)⟩

theorem fed_seq {X Y : Body} : ∀ {A : List Name},
    Fed (X.seq Y) A ↔ Fed X A ∧ Fed Y (A ++ out X) := by
  induction X <;> intro A <;> simp_all [Body.seq, Fed, out, and_assoc]

/-- **Exchange.** In a flow whose steps are fed, a part `M` can be exchanged for any `N` that is
fed by the same names and provides at least what `M` does. Every step is still fed, and the flow
provides at least what it did. This is about the wiring: the other rules of the
check, on names and the index, have to be run again. -/
theorem exchange {X M N Y : Body} {A : List Name} (h : Fed (X.seq (M.seq Y)) A)
    (hN : Fed N (A ++ out X)) (hp : out M ⊆ out N) :
    Fed (X.seq (N.seq Y)) A ∧ out (X.seq (M.seq Y)) ⊆ out (X.seq (N.seq Y)) := by
  rw [fed_seq, fed_seq] at h ⊢
  refine ⟨⟨h.1, hN, h.2.2.more ?_⟩, ?_⟩
  · intro t ht; simp only [List.mem_append] at *; exact ht.imp id (fun x => hp x)
  · intro t ht; simp only [out_seq, List.mem_append] at *
    exact ht.imp id (fun x => x.imp (fun y => hp y) id)

/-- **A flow is a component.** What a finished flow adds as a step is what a step with the same
requires and provides adds when its command writes those frames. So what comes after it cannot tell
the two apart by the board. (A flow can end having added nothing, which a step cannot complete with.) -/
theorem flow_is_component (id : Sid) (n : Name) (R P : List Name) (inner : Board V → Out V)
    (C : Board V) (hr : ready R C = true) (hd : (inner (restrict R C)).done = true) :
    ∃ ws : List (Name × Option V), ws.map (·.1) ⊆ P ∧
      (flowOut id n R P inner C).adds =
        (stepOut (fun _ => some (.wrote ws)) id n R P [] [] C).adds := by
  refine ⟨(restrict P (inner (restrict R C)).adds).map (fun f => (f.name, f.val)), ?_, ?_⟩
  · intro t ht
    simp only [List.map_map, List.mem_map, Function.comp, restrict, List.mem_filter,
      List.contains_iff_mem] at ht
    obtain ⟨f, ⟨_, h⟩, rfl⟩ := ht; exact h
  · simp [flowOut, stepOut, hr, hd, added, rename, Function.comp_def]

end Slick
