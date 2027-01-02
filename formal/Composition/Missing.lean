import Composition.Checked
/-!
# Whose name is missing

`cause` finds some step at fault. This finds, for each name that is missing, a step that declares it.
-/
set_option autoImplicit false
namespace Slick
variable {V : Type}

def Site.Declares (σ : Site) (t : Name) : Prop := t ∈ σ.Pc ∨ t ∈ σ.Ps

/-- Why a step that declares `t` did not add it: it, or a flow around it, was passed over; or it was
skipped; or it completed without that data. -/
def Lacks (E : Ended V) (missed : List Sid) (σ : Site) (t : Name) : Prop :=
  (∃ m ∈ missed, m <+: σ.id) ∨ (∃ w, E σ.id = some (.skip w)) ∨
    ∃ a, E σ.id = some a ∧ t ∈ σ.Pc ∧ t ∉ a.data

theorem Lacks.mono {E : Ended V} {l l' : List Sid} {σ : Site} {t : Name} (h : Lacks E l σ t)
    (hs : l ⊆ l') : Lacks E l' σ t :=
  h.imp (fun ⟨m, a, b⟩ => ⟨m, hs a, b⟩) id

theorem out_site {t : Name} (B : Body) : ∀ (pre : Sid) (rs : List Nat), Sound B → t ∈ out B →
    ∃ σ ∈ sites B pre rs, σ.Declares t := by
  induction B with
  | nil => intro _ _ _ h; simp [out] at h
  | step n Rc Pc Rs Ps k ih =>
    intro pre rs hs h
    simp only [out, List.mem_append] at h
    rcases h with h | h
    · exact ⟨⟨pre ++ [(n, rs)], Pc, Ps⟩, by simp [sites], h⟩
    · obtain ⟨σ, a, b⟩ := ih pre rs hs h; exact ⟨σ, by simp [sites, a], b⟩
  | flow n R P I B k ihB ih =>
    intro pre rs hs h
    simp only [out, List.mem_append] at h
    rcases h with h | h
    · obtain ⟨σ, a, b⟩ := ihB (pre ++ [(n, rs)]) [] hs.2.1 (hs.1 h); exact ⟨σ, by simp [sites, a], b⟩
    · obtain ⟨σ, a, b⟩ := ih pre rs hs.2.2 h; exact ⟨σ, by simp [sites, a], b⟩
  | loop n K B k ihB ih =>
    intro pre rs hs h
    simp only [out, List.mem_append] at h
    rcases h with h | h
    · obtain ⟨σ, a, b⟩ := ihB pre (rs ++ [1]) hs.2.1 h
      refine ⟨σ, ?_, b⟩
      simp only [sites, List.mem_append, List.mem_flatMap]
      exact Or.inl ⟨1, by simp [List.mem_range']; have := hs.1; omega, a⟩
    · obtain ⟨σ, a, b⟩ := ih pre rs hs.2.2 h
      exact ⟨σ, by simp only [sites, List.mem_append]; exact Or.inr a, b⟩
  | par ns l r k ihl ihr ih =>
    intro pre rs hs h
    simp only [out, List.mem_append] at h
    rcases h with (h | h) | h
    · obtain ⟨σ, a, b⟩ := ihl pre rs hs.1 h; exact ⟨σ, by simp [sites, a], b⟩
    · obtain ⟨σ, a, b⟩ := ihr pre rs hs.2.1 h; exact ⟨σ, by simp [sites, a], b⟩
    · obtain ⟨σ, a, b⟩ := ih pre rs hs.2.2 h; exact ⟨σ, by simp [sites, a], b⟩

theorem andThen_parts {a : Out V} {f : Board V → Out V} (hd : (a.andThen f).done = true) :
    a.done = true ∧ (f a.adds).done = true ∧ (a.andThen f).adds = a.adds ++ (f a.adds).adds ∧
      (a.andThen f).missed = a.missed ++ (f a.adds).missed := by
  have h := (andThen_done hd).1
  refine ⟨h, (andThen_done hd).2.1, ?_, ?_⟩ <;> simp [Out.andThen, h]

theorem lacks {E : Ended V} {t : Name} (B : Body) : ∀ (pre : Sid) (rs : List Nat) (C : Board V),
    Sound B → t ∈ out B → (walk E B pre rs C).done = true → t ∉ names (walk E B pre rs C).adds →
    ∃ σ ∈ sites B pre rs, σ.Declares t ∧ Lacks E (walk E B pre rs C).missed σ t := by
  induction B with
  | nil => intro _ _ _ _ h; simp [out] at h
  | step n Rc Pc Rs Ps k ih =>
    intro pre rs C hs h hd hn
    simp only [walk] at hd hn ⊢
    obtain ⟨d1, d2, e1, e2⟩ := andThen_parts hd
    rw [e1, names_append, List.mem_append, not_or] at hn
    rw [e2]
    simp only [out, List.mem_append] at h
    rcases h with h | h
    · refine ⟨⟨pre ++ [(n, rs)], Pc, Ps⟩, by simp [sites], h, ?_⟩
      have hn := hn.1
      unfold stepOut at d1 hn ⊢
      split at d1
      · rename_i hr
        simp only [hr, ite_true] at hn ⊢
        cases ha : E (pre ++ [(n, rs)]) with
        | none => simp [ha] at d1
        | some a =>
          simp only [ha] at hn
          cases a with
          | skip w => exact Or.inr (Or.inl ⟨w, ha⟩)
          | wrote ws =>
            have hx := not_or.mp (fun hx => hn (mem_added.mpr ⟨by simp, hx⟩))
            exact Or.inr (Or.inr ⟨_, ha, h.resolve_right hx.2, hx.1⟩)
          | chose vs =>
            have hx := not_or.mp (fun hx => hn (mem_added.mpr ⟨by simp, hx⟩))
            exact Or.inr (Or.inr ⟨_, ha, h.resolve_right hx.2, hx.1⟩)
      · rename_i hr
        exact Or.inl ⟨pre ++ [(n, rs)], by simp [hr], List.prefix_refl _⟩
    · obtain ⟨σ, a, b, c⟩ := ih pre rs _ hs h d2 hn.2
      exact ⟨σ, by simp [sites, a], b, c.mono (List.subset_append_right _ _)⟩
  | flow n R P I B k ihB ih =>
    intro pre rs C hs h hd hn
    simp only [walk] at hd hn ⊢
    obtain ⟨d1, d2, e1, e2⟩ := andThen_parts hd
    rw [e1, names_append, List.mem_append, not_or] at hn
    rw [e2]
    simp only [out, List.mem_append] at h
    rcases h with h | h
    · have hn := hn.1
      unfold flowOut at d1 hn ⊢
      split at d1
      · rename_i hr
        simp only [hr, ite_true] at hn ⊢
        dsimp only at d1 hn
        split at d1
        · rename_i hi
          simp only [hi, ite_true] at hn ⊢
          rw [names_rename, mem_names_restrict, not_and] at hn
          obtain ⟨σ, a, b, c⟩ := ihB _ _ _ hs.2.1 (hs.1 h) hi (hn h)
          exact ⟨σ, by simp [sites, a], b, c.mono (List.subset_append_left _ _)⟩
        · simp at d1
      · rename_i hr
        obtain ⟨σ, a, b⟩ := out_site (t := t) B (pre ++ [(n, rs)]) [] hs.2.1 (hs.1 h)
        obtain ⟨m, _, rs', tl, e⟩ := site_id B _ _ σ a
        refine ⟨σ, by simp [sites, a], b, Or.inl ⟨pre ++ [(n, rs)], by simp [hr], ?_⟩⟩
        rw [e]; exact List.prefix_append ..
    · obtain ⟨σ, a, b, c⟩ := ih pre rs _ hs.2.2 h d2 hn.2
      exact ⟨σ, by simp [sites, a], b, c.mono (List.subset_append_right _ _)⟩
  | loop n K B k ihB ih =>
    intro pre rs C hs h hd hn
    simp only [walk] at hd hn ⊢
    obtain ⟨d1, d2, e1, e2⟩ := andThen_parts hd
    rw [e1, names_append, List.mem_append, not_or] at hn
    rw [e2]
    simp only [out, List.mem_append] at h
    rcases h with h | h
    · obtain ⟨K', rfl⟩ : ∃ K', K = K' + 1 := ⟨K - 1, by have := hs.1; omega⟩
      have hn := hn.1
      simp only [rounds] at d1 hn ⊢
      obtain ⟨c1, _, f1, f2⟩ := andThen_parts d1
      rw [f1, names_append, List.mem_append, not_or] at hn
      obtain ⟨σ, a, b, c⟩ := ihB pre (rs ++ [1]) C hs.2.1 h c1 hn.1
      refine ⟨σ, ?_, b, c.mono ?_⟩
      · simp only [sites, List.mem_append, List.mem_flatMap]
        exact Or.inl ⟨1, by simp [List.range'_succ], a⟩
      · rw [f2]; exact fun x hx => List.mem_append_left _ (List.mem_append_left _ hx)
    · obtain ⟨σ, a, b, c⟩ := ih pre rs _ hs.2.2 h d2 hn.2
      exact ⟨σ, by simp only [sites, List.mem_append]; exact Or.inr a, b,
        c.mono (List.subset_append_right _ _)⟩
  | par ns l r k ihl ihr ih =>
    intro pre rs C hs h hd hn
    simp only [walk] at hd hn ⊢
    obtain ⟨d1, d2, e1, e2⟩ := andThen_parts hd
    rw [e1, names_append, List.mem_append, not_or] at hn
    rw [e2]
    simp only [out, List.mem_append] at h
    have both : (walk E l pre rs C).done = true ∧ (walk E r pre rs C).done = true := by
      unfold parOut at d1; split at d1
      · rename_i hb; simpa using hb
      · simp at d1
    have hp : parOut (walk E l pre rs C) (walk E r pre rs C) =
        ⟨(walk E l pre rs C).adds ++ (walk E r pre rs C).adds, true, [],
          (walk E l pre rs C).missed ++ (walk E r pre rs C).missed⟩ := by
      simp [parOut, both.1, both.2]
    rcases h with h | h
    · have hn := hn.1
      rw [hp] at hn ⊢
      simp only [names_append, List.mem_append, not_or] at hn
      rcases h with h | h
      · obtain ⟨σ, a, b, c⟩ := ihl pre rs C hs.1 h both.1 hn.1
        exact ⟨σ, by simp [sites, a], b, c.mono (fun x hx => by simp [hx])⟩
      · obtain ⟨σ, a, b, c⟩ := ihr pre rs C hs.2.1 h both.2 hn.2
        exact ⟨σ, by simp [sites, a], b, c.mono (fun x hx => by simp [hx])⟩
    · obtain ⟨σ, a, b, c⟩ := ih pre rs _ hs.2.2 h d2 hn.2
      exact ⟨σ, by simp [sites, a], b, c.mono (List.subset_append_right _ _)⟩

/-- **What is missing has a step to answer for it.** For each name a passing flow provides that is
not there at the end, some step declares it, and that step was skipped, or completed without it, or
was itself passed over, with a flow around it or alone, for a name that is missing too. -/
theorem answers_for {R P I : List Name} {B : Body} (h : check R P I B = []) {E : Ended V}
    {C : Board V} (hd : (walk E B [] [] C).done = true) {t : Name} (ht : t ∈ P)
    (hn : t ∉ names (walk E B [] [] C).adds) :
    ∃ σ ∈ sites B [] [], σ.Declares t ∧ Lacks E (walk E B [] [] C).missed σ t := by
  have p := check_nil h
  exact lacks B [] [] C p.sound (p.exports ht) hd hn

end Slick
