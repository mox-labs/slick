import Composition.Walk
/-!
# Why a step was given up changes nothing

The reason is kept for whoever reads the record. No rule looks at it.
-/
set_option autoImplicit false
namespace Slick
variable {V : Type}

/-- The same answer, with every reason made one. -/
def Ans.blur : Ans V → Ans V
  | .skip _ => .skip .failed
  | a => a

/-- The same endings but for the reasons. -/
def SameButWhy (E E' : Ended V) : Prop := ∀ s, (E s).map Ans.blur = (E' s).map Ans.blur

theorem added_blur (n : Name) (Ps : List Name) (a : Ans V) : added n Ps a.blur = added n Ps a := by
  cases a <;> rfl

/-- **No rule reads the reason.** The board, the steps due and what each is handed, the steps passed over, and
whether the run is over, are the same whatever the reasons. -/
theorem why_unread {E E' : Ended V} (h : SameButWhy E E') (B : Body) :
    ∀ (pre : Sid) (rs : List Nat) (C : Board V), walk E B pre rs C = walk E' B pre rs C := by
  have hs : ∀ id n Rc Pc Rs Ps C, stepOut E id n Rc Pc Rs Ps C = stepOut E' id n Rc Pc Rs Ps C := by
    intro id n Rc Pc Rs Ps C
    have e := h id
    unfold stepOut; split
    · cases a : E id <;> cases b : E' id <;> simp only [a, b, Option.map_some, Option.map_none,
        Option.some.injEq, reduceCtorEq] at e ⊢
      rename_i x y
      rw [← added_blur n Ps x, e, added_blur]
    · rfl
  induction B with
  | nil => intros; rfl
  | step n Rc Pc Rs Ps k ih => intros; simp only [walk, hs, ih]
  | flow n R P I B k ihB ih =>
    intros; simp only [walk, ih, show ∀ a b, walk E B a b = walk E' B a b from fun a b => funext (ihB a b)]
  | loop n K B k ihB ih =>
    intros; simp only [walk, ih, show ∀ a b, walk E B a b = walk E' B a b from fun a b => funext (ihB a b)]
  | par ns l r k ihl ihr ih => intros; simp only [walk, ihl, ihr, ih]

end Slick
