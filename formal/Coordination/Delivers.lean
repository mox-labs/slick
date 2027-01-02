import Coordination.Channel
/-!
# What is picked up is answered
-/
set_option autoImplicit false
namespace Slick
variable {V : Type}

/-- A pass is over: its run is done, and all it has for the channel is there. -/
def Finished (u : Live) (L : Log V) (g : List Nat) (p : Pass V) : Prop :=
  (outcome u L g p.run).done = true ∧ p.sent = (queue u L g p.run).length

/-- **Never stuck.** A pass that is not over has something slick can do, or a step is out with somebody. -/
theorem goes_on {K : List Live} (hK : Named K) {w : World V} (h : Reach K w) {i : Nat} {u : Live}
    {g : List Nat} {p : Pass V} (hu : K[i]? = some u) (hp : w.pass i g = some p)
    (hf : ¬ Finished u w.log g p) :
    (∃ a x, a.auto = true ∧ Turn K w a x) ∨ ∃ s, p.run.held s = true := by
  obtain ⟨v, hv, s⟩ := (holds hK h).pass i g p hp
  rw [hu] at hv; cases hv
  by_cases hs : p.sent < (queue u w.log g p.run).length
  · exact Or.inl ⟨.publish i g, _, rfl, .publish hu hp (List.getElem?_eq_getElem hs)⟩
  · have hd : (outcome u w.log g p.run).done = false := by
      cases hd : (outcome u w.log g p.run).done with
      | false => rfl
      | true => exact absurd ⟨hd, Nat.le_antisymm s.sent (by omega)⟩ hf
    obtain ⟨d, hd⟩ := never_stuck _ _ _ _ _ hd
    cases ho : p.run.held d.id with
    | false => exact Or.inl ⟨.inside i g (.next d.id), _, rfl, .inside hu hp (.next hd ho)⟩
    | true => exact Or.inr ⟨d.id, ho⟩

/-- **All work is answered.** When there is nothing more slick can do by itself, each set a flow has work
for has had its pass, and that pass is over unless one of its steps is out with somebody. -/
theorem answered {K : List Live} (hK : Named K) {w : World V} (h : Reach K w) (hs : Still K w)
    {i : Nat} {u : Live} {g : List Nat} (hu : K[i]? = some u) (hg : g ∈ work u w.log) :
    ∃ p, w.pass i g = some p ∧ ((∃ s, p.run.held s = true) ∨ Finished u w.log g p) := by
  cases hp : w.pass i g with
  | none => exact absurd (.start hu hg hp) (hs _ _ rfl)
  | some p =>
    refine ⟨p, rfl, ?_⟩
    by_cases hf : Finished u w.log g p
    · exact Or.inr hf
    · rcases goes_on hK h hu hp hf with ⟨a, x, ha, t⟩ | hheld
      · exact absurd t (hs a x ha)
      · exact Or.inl hheld

/-- **What it provides arrives, or a step is why.** Of a pass that is over, whatever else is still under
way. -/
theorem provides_or_why {K : List Live} (hK : Named K) {w : World V} (h : Reach K w)
    {i : Nat} {u : Live} {g : List Nat} {p : Pass V} (hu : K[i]? = some u) (hp : w.pass i g = some p)
    (hf : Finished u w.log g p) (hc : check u.R u.P u.index u.body = []) :
    (∀ t ∈ u.P, ∃ e ∈ w.log, e.author = u.name ∧ e.name = t ∧ e.about = g) ∨
    ∃ σ ∈ sites u.body [] [], ∃ a, p.run.ended σ.id = some a ∧
      (a.skipped ∨ ∃ t ∈ σ.Pc, t ∉ a.data) := by
  obtain ⟨v, hv, s⟩ := (holds hK h).pass i g p hp
  rw [hu] at hv; cases hv
  by_cases hm : u.P ⊆ names (outcome u w.log g p.run).adds
  · refine Or.inl fun t ht => ?_
    obtain ⟨f, hf', rfl⟩ := List.mem_map.mp (hm ht)
    have hmem : (⟨u.name, f.name, f.val, g⟩ : Entry V) ∈ queue u w.log g p.run :=
      mem_queue.mpr ⟨ht, rfl, rfl, f, hf', rfl, rfl⟩
    have hthere : (⟨u.name, f.name, f.val, g⟩ : Entry V) ∈ w.log :=
      s.there _ (by rw [hf.2, List.take_length]; exact hmem)
    exact ⟨⟨u.name, f.name, f.val, g⟩, hthere, rfl, rfl, rfl⟩
  · have full : u.R ⊆ names (board w.log g) := by rw [board_names s.work]; exact fun _ h => h
    exact Or.inr (cause hc full hf.1 (Or.inr hm))
end Slick
