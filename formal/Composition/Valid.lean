import Composition.Language
/-!
# The rules for a valid flow and the check agree

And in a valid flow, what slick brings together by itself never waits.
-/
set_option autoImplicit false
namespace Slick
variable {V : Type}

/-- Every nested flow provides something and uses everything it requires. -/
def NestedOk : Body → Prop
  | .nil => True
  | .step _ _ _ _ _ k => NestedOk k
  | .flow _ R P _ B k => P ≠ [] ∧ R ⊆ req B ∧ NestedOk B ∧ NestedOk k
  | .loop _ _ B k => NestedOk B ∧ NestedOk k
  | .par _ l r k => NestedOk l ∧ NestedOk r ∧ NestedOk k

private theorem repeated_of_nodup :
    ∀ (l seen : List Name), l.Nodup → (∀ x ∈ l, x ∉ seen) → repeated seen l = []
  | [], _, _, _ => rfl
  | n :: l, seen, hn, hs => by
    simp only [List.nodup_cons] at hn
    have hns : seen.contains n = false := by
      cases hc : seen.contains n with
      | false => rfl
      | true => exact absurd (List.contains_iff_mem.mp hc) (hs n (List.mem_cons_self ..))
    have hrec : repeated (n :: seen) l = [] :=
      repeated_of_nodup l (n :: seen) hn.2 (fun x hx hmem => by
        rcases List.mem_cons.mp hmem with rfl | hmem
        · exact hn.1 hx
        · exact hs x (List.mem_cons_of_mem n hx) hmem)
    simp only [repeated, hns, hrec]; rfl

private theorem isEmpty_false_of_ne_nil {α : Type} {l : List α} (h : l ≠ []) : l.isEmpty = false := by
  cases l with
  | nil => exact absurd rfl h
  | cons _ _ => rfl

private theorem bodyProbs_of_passes (B : Body) :
    ∀ (I A : List Name), Fed B A → Sound B → Distinct B → Stated B I → NestedOk B →
      bodyProbs B I A = [] := by
  induction B with
  | nil => intros; rfl
  | step n Rc Pc Rs Ps k ih =>
    intro I A hf hs hd hst hok
    simp only [Fed] at hf
    simp only [Stated] at hst
    simp only [bodyProbs, List.append_eq_nil_iff, report_nil, reportIf_nil, missing_nil]
    have hne : (Pc.isEmpty && Ps.isEmpty) = false := by
      rcases hst.1 with h | h
      · simp [isEmpty_false_of_ne_nil h]
      · simp [isEmpty_false_of_ne_nil h]
    exact ⟨⟨⟨hf.1, hne⟩, hst.2.1⟩, ih I (A ++ (Pc ++ Ps)) hf.2 hs hd hst.2.2 hok⟩
  | flow n R P I' B k ihB ih =>
    intro I A hf hs hd hst hok
    simp only [Fed] at hf
    simp only [Sound] at hs
    simp only [Distinct] at hd
    simp only [Stated] at hst
    simp only [NestedOk] at hok
    have hrep : repeated [] (stepNames B) = [] :=
      repeated_of_nodup (stepNames B) [] hd.1 (fun _ _ hc => by cases hc)
    have hbp : bodyProbs B I' R = [] := ihB I' R hf.2.1 hs.2.1 hd.2.1 hst.1 hok.2.2.1
    have hPne : P.isEmpty = false := isEmpty_false_of_ne_nil hok.1
    have hPout : missing P (out B) = [] := missing_nil.mpr hs.1
    have hRreq : missing R (req B) = [] := missing_nil.mpr hok.2.1
    have hk : bodyProbs k I (A ++ P) = [] := ih I (A ++ P) hf.2.2 hs.2.2 hd.2.2 hst.2 hok.2.2.2
    simp only [bodyProbs, List.append_eq_nil_iff, report_nil, reportIf_nil, missing_nil]
    exact ⟨⟨hf.1, by simp [hrep, hbp, hPne, hPout, hRreq]⟩, hk⟩
  | loop n K B k ihB ih =>
    intro I A hf hs hd hst hok
    simp only [Fed] at hf
    simp only [Sound] at hs
    simp only [Distinct] at hd
    simp only [Stated] at hst
    simp only [NestedOk] at hok
    have hK : (K == 0) = false := by
      cases K with
      | zero => have := hs.1; omega
      | succ _ => rfl
    simp only [bodyProbs, List.append_eq_nil_iff, reportIf_nil]
    exact ⟨⟨hK, ihB I A hf.1 hs.2.1 hd.1 hst.1 hok.1⟩,
      ih I (A ++ out B) hf.2 hs.2.2 hd.2 hst.2 hok.2⟩
  | par ns l r k ihl ihr ih =>
    intro I A hf hs hd hst hok
    simp only [Fed] at hf
    simp only [Sound] at hs
    simp only [Distinct] at hd
    simp only [Stated] at hst
    simp only [NestedOk] at hok
    simp only [bodyProbs, List.append_eq_nil_iff]
    exact ⟨⟨ihl I A hf.1 hs.1 hd.1 hst.1 hok.1, ihr I A hf.2.1 hs.2.1 hd.2.1 hst.2.1 hok.2.1⟩,
      ih I (A ++ (out l ++ out r)) hf.2.2 hs.2.2 hd.2.2 hst.2.2 hok.2.2⟩

private theorem lookup_mem {α β : Type} [BEq α] [LawfulBEq α] {l : List (α × β)} {k : α} {v : β} :
    l.lookup k = some v → (k, v) ∈ l := by
  induction l with
  | nil => intro h; simp [List.lookup] at h
  | cons p l ih =>
    rcases p with ⟨a, b⟩
    intro h
    by_cases hka : k = a
    · subst hka
      have hself : (k == k) = true := by simp
      simp only [List.lookup, hself, ite_true, Option.some.injEq] at h
      subst h
      exact List.mem_cons_self ..
    · have h1 : (k == a) = false := by
        cases hc : (k == a) with
        | false => rfl
        | true => exact absurd (by simpa using hc : k = a) hka
      have h2 : (a == k) = false := by
        cases hc : (a == k) with
        | false => rfl
        | true => exact absurd (by simpa using hc : a = k).symm hka
      simp only [List.lookup, h1, h2, Bool.false_eq_true, ite_false] at h
      exact List.mem_cons_of_mem (a, b) (ih h)

private def removeOne (x : Name) : List Name → List Name
  | [] => []
  | y :: l => if y = x then l else y :: removeOne x l

private theorem removeOne_length_lt {x : Name} :
    ∀ {l : List Name}, x ∈ l → (removeOne x l).length < l.length
  | [], h => by cases h
  | y :: l, h => by
    simp only [removeOne, List.length_cons]
    by_cases e : y = x
    · simp only [e, ite_true]; omega
    · simp only [e, ite_false, List.length_cons]
      have hl : x ∈ l := (List.mem_cons.mp h).resolve_left (fun he => e he.symm)
      have := removeOne_length_lt hl
      omega

private theorem mem_removeOne {x z : Name} (hne : z ≠ x) :
    ∀ {l : List Name}, z ∈ l → z ∈ removeOne x l
  | [], h => by cases h
  | y :: l, h => by
    simp only [removeOne]
    by_cases e : y = x
    · simp only [e, ite_true]
      rcases List.mem_cons.mp h with rfl | hl
      · exact absurd e hne
      · exact hl
    · simp only [e, ite_false, List.mem_cons]
      rcases List.mem_cons.mp h with rfl | hl
      · exact Or.inl rfl
      · exact Or.inr (mem_removeOne hne hl)

private theorem nodup_length_le :
    ∀ (l₁ l₂ : List Name), l₁.Nodup → l₁ ⊆ l₂ → l₁.length ≤ l₂.length
  | [], _, _, _ => Nat.zero_le _
  | x :: l₁, l₂, hn, hsub => by
    simp only [List.nodup_cons] at hn
    have hx : x ∈ l₂ := hsub (List.mem_cons_self ..)
    have hsub' : l₁ ⊆ removeOne x l₂ := fun z hz =>
      mem_removeOne (fun e => by subst e; exact hn.1 hz) (hsub (List.mem_cons_of_mem x hz))
    have hle := nodup_length_le l₁ (removeOne x l₂) hn.2 hsub'
    have hlt := removeOne_length_lt hx
    simp only [List.length_cons]
    omega

private theorem stepNames_parOf (ns : List Name) :
    ∀ (bs : List Body) (k : Body),
      stepNames (parOf ns bs k) = ns ++ bs.flatMap stepNames ++ stepNames k
  | [], k => by simp [parOf, stepNames]
  | [b], k => by simp [parOf, stepNames]
  | [a, b], k => by simp [parOf, stepNames, List.append_assoc]
  | a :: b :: c :: l, k => by
    simp only [parOf, stepNames, stepNames_parOf [] (b :: c :: l) .nil, List.flatMap_cons,
      List.nil_append, List.append_nil, List.append_assoc]

private theorem out_parOf (ns : List Name) :
    ∀ (bs : List Body) (k : Body), out (parOf ns bs k) = bs.flatMap out ++ out k
  | [], k => by simp [parOf, out]
  | [b], k => by simp [parOf, out]
  | [a, b], k => by simp [parOf, out, List.append_assoc]
  | a :: b :: c :: l, k => by
    simp only [parOf, out, out_parOf [] (b :: c :: l) .nil, List.flatMap_cons,
      List.append_nil, List.append_assoc]

private theorem req_parOf (ns : List Name) :
    ∀ (bs : List Body) (k : Body), req (parOf ns bs k) = bs.flatMap req ++ req k
  | [], k => by simp [parOf, req]
  | [b], k => by simp [parOf, req]
  | [a, b], k => by simp [parOf, req, List.append_assoc]
  | a :: b :: c :: l, k => by
    simp only [parOf, req, req_parOf [] (b :: c :: l) .nil, List.flatMap_cons,
      List.append_nil, List.append_assoc]

private theorem bodyProbs_parOf (ns : List Name) (I A : List Name) :
    ∀ (bs : List Body) (k : Body),
      bodyProbs (parOf ns bs k) I A = [] ↔
        (∀ b ∈ bs, bodyProbs b I A = []) ∧ bodyProbs k I (A ++ bs.flatMap out) = []
  | [], k => by simp [parOf, bodyProbs, out]
  | [b], k => by simp [parOf, bodyProbs, out]
  | [a, b], k => by
    have hfm : ([a, b]).flatMap out = out a ++ out b := by simp [List.flatMap]
    simp only [parOf, bodyProbs, List.append_eq_nil_iff, hfm]
    constructor
    · rintro ⟨⟨ha, hb⟩, hk⟩
      refine ⟨fun x hx => ?_, hk⟩
      rcases List.mem_cons.mp hx with rfl | hx
      · exact ha
      · rcases List.mem_cons.mp hx with rfl | hx
        · exact hb
        · cases hx
    · rintro ⟨hab, hk⟩
      exact ⟨⟨hab a (List.mem_cons_self ..),
        hab b (List.mem_cons_of_mem a (List.mem_cons_self ..))⟩, hk⟩
  | a :: b :: c :: l, k => by
    have ih := bodyProbs_parOf [] I A (b :: c :: l) .nil
    have hout : out (parOf [] (b :: c :: l) .nil) = (b :: c :: l).flatMap out := by
      rw [out_parOf]; simp [out]
    simp only [parOf, bodyProbs, List.append_eq_nil_iff, hout, List.flatMap_cons]
    constructor
    · rintro ⟨⟨ha, hrest⟩, hk⟩
      have hbc := (ih.mp hrest).1
      refine ⟨fun x hx => ?_, hk⟩
      rcases List.mem_cons.mp hx with rfl | hx
      · exact ha
      · exact hbc x hx
    · rintro ⟨hall, hk⟩
      exact ⟨⟨hall a (List.mem_cons_self ..),
        ih.mpr ⟨fun x hx => hall x (List.mem_cons_of_mem a hx), rfl⟩⟩, hk⟩

private theorem distinct_parOf (ns : List Name) :
    ∀ (bs : List Body) (k : Body),
      Distinct (parOf ns bs k) ↔ (∀ b ∈ bs, Distinct b) ∧ Distinct k
  | [], k => by simp [parOf, Distinct]
  | [b], k => by simp [parOf, Distinct]
  | [a, b], k => by
    simp only [parOf, Distinct]
    constructor
    · rintro ⟨ha, hb, hk⟩
      refine ⟨fun x hx => ?_, hk⟩
      rcases List.mem_cons.mp hx with rfl | hx
      · exact ha
      · rcases List.mem_cons.mp hx with rfl | hx
        · exact hb
        · cases hx
    · rintro ⟨hab, hk⟩
      exact ⟨hab a (List.mem_cons_self ..),
        hab b (List.mem_cons_of_mem a (List.mem_cons_self ..)), hk⟩
  | a :: b :: c :: l, k => by
    have ih := distinct_parOf [] (b :: c :: l) .nil
    simp only [parOf, Distinct]
    constructor
    · rintro ⟨ha, hrest, hk⟩
      have hbc := (ih.mp hrest).1
      refine ⟨fun x hx => ?_, hk⟩
      rcases List.mem_cons.mp hx with rfl | hx
      · exact ha
      · exact hbc x hx
    · rintro ⟨hall, hk⟩
      exact ⟨hall a (List.mem_cons_self ..),
        ih.mpr ⟨fun x hx => hall x (List.mem_cons_of_mem a hx), trivial⟩, hk⟩

private theorem stated_parOf (ns : List Name) (I : List Name) :
    ∀ (bs : List Body) (k : Body),
      Stated (parOf ns bs k) I ↔ (∀ b ∈ bs, Stated b I) ∧ Stated k I
  | [], k => by simp [parOf, Stated]
  | [b], k => by simp [parOf, Stated]
  | [a, b], k => by
    simp only [parOf, Stated]
    constructor
    · rintro ⟨ha, hb, hk⟩
      refine ⟨fun x hx => ?_, hk⟩
      rcases List.mem_cons.mp hx with rfl | hx
      · exact ha
      · rcases List.mem_cons.mp hx with rfl | hx
        · exact hb
        · cases hx
    · rintro ⟨hab, hk⟩
      exact ⟨hab a (List.mem_cons_self ..),
        hab b (List.mem_cons_of_mem a (List.mem_cons_self ..)), hk⟩
  | a :: b :: c :: l, k => by
    have ih := stated_parOf [] I (b :: c :: l) .nil
    simp only [parOf, Stated]
    constructor
    · rintro ⟨ha, hrest, hk⟩
      have hbc := (ih.mp hrest).1
      refine ⟨fun x hx => ?_, hk⟩
      rcases List.mem_cons.mp hx with rfl | hx
      · exact ha
      · exact hbc x hx
    · rintro ⟨hall, hk⟩
      exact ⟨hall a (List.mem_cons_self ..),
        ih.mpr ⟨fun x hx => hall x (List.mem_cons_of_mem a hx), trivial⟩, hk⟩

mutual
private def UsesStep (Γ : Catalog) (g : Flow) : Steps → Prop
  | .nil => False
  | .use _ T _ _ k => (Γ.command T = none ∧ Γ.flow T = some g) ∨ UsesStep Γ g k
  | .integrate _ _ _ _ k => UsesStep Γ g k
  | .loop _ _ b k => UsesStep Γ g b ∨ UsesStep Γ g k
  | .parallel _ bs k => UsesBr Γ g bs ∨ UsesStep Γ g k
private def UsesBr (Γ : Catalog) (g : Flow) : Branches → Prop
  | .nil => False
  | .more b bs => UsesStep Γ g b ∨ UsesBr Γ g bs
end

private def Calls (Γ : Catalog) (g f : Flow) : Prop := UsesStep Γ g f.steps

private inductive ReachesEq (Γ : Catalog) (a : Flow) : Flow → Prop where
  | refl : ReachesEq Γ a a
  | snoc {b c : Flow} : ReachesEq Γ a b → Calls Γ b c → ReachesEq Γ a c

private theorem reachesEq_cons {Γ : Catalog} {a b c : Flow}
    (h1 : Calls Γ a b) (h2 : ReachesEq Γ b c) : ReachesEq Γ a c := by
  induction h2 with
  | refl => exact .snoc .refl h1
  | snoc _ hbc ih => exact .snoc ih hbc

private theorem flowOk_acc {Γ : Catalog} {f : Flow} (h : FlowOk Γ f) : Acc (Calls Γ) f := by
  refine FlowOk.rec
    (motive_1 := fun _ _ s _ _ _ => ∀ g, UsesStep Γ g s → Acc (Calls Γ) g)
    (motive_2 := fun _ _ bs _ _ _ => ∀ g, UsesBr Γ g bs → Acc (Calls Γ) g)
    (motive_3 := fun f _ => Acc (Calls Γ) f)
    ?_ ?_ ?_ ?_ ?_ ?_ ?_ ?_ ?_ ?_ h
  · intros; rename_i hu; cases hu
  · intros; rename_i hc _ _ _ _ ihk g hu
    rcases hu with ⟨hnone, _⟩ | hu
    · rw [hc] at hnone; cases hnone
    · exact ihk g hu
  · intros; rename_i hfl _ _ _ ihf ihk g hu
    rcases hu with ⟨_, hfl'⟩ | hu
    · rw [hfl] at hfl'; cases hfl'; exact ihf
    · exact ihk g hu
  · intros; rename_i ihk g hu; exact ihk g hu
  · intros; rename_i ihk g hu; exact ihk g hu
  · intros; rename_i ihb ihk g hu
    exact hu.elim (ihb g) (ihk g)
  · intros; rename_i ihb ihk g hu
    exact hu.elim (ihb g) (ihk g)
  · intros; rename_i hu; cases hu
  · intros; rename_i ihb ihk g hu
    exact hu.elim (ihb g) (ihk g)
  · intros; rename_i ihfits
    exact Acc.intro _ ihfits

private theorem acc_no_cycle {Γ : Catalog} {x : Flow} (h : Acc (Calls Γ) x) :
    ∀ y, ReachesEq Γ x y → ¬ Calls Γ y x := by
  induction h with
  | intro x _ ih =>
    intro y hr hc
    cases hr with
    | refl => exact ih x hc x .refl hc
    | snoc hxz hzy => exact ih y hc _ (reachesEq_cons hc hxz) hzy

private def ValidInside (Γ : Catalog) (f : Flow) (d : Nat) (inside : List Name) : Prop :=
  inside.Nodup ∧ Γ.flows.length ≤ d + inside.length ∧
    ∀ T ∈ inside, ∃ g, Γ.flow T = some g ∧ ReachesEq Γ f g

private theorem flowOk_accepts {Γ : Catalog} {f : Flow} (h : FlowOk Γ f) :
    ∀ (d : Nat) (inside pre : List Name), ValidInside Γ f d inside →
      let c := readSteps Γ (readFlow Γ d inside) pre f.steps
      c.problems = [] ∧ check f.requires f.provides f.conditions c.body = [] := by
  refine FlowOk.rec
    (motive_1 := fun I A s N G _ =>
      ∀ (f : Flow), Acc (Calls Γ) f → (∀ g, UsesStep Γ g s → Calls Γ g f) →
        ∀ (d : Nat) (inside pre : List Name), ValidInside Γ f d inside →
          let c := readSteps Γ (readFlow Γ d inside) pre s
          c.problems = [] ∧ stepNames c.body = s.named ∧ req c.body = N ∧ out c.body = G ∧
            bodyProbs c.body I A = [])
    (motive_2 := fun I A bs N G _ =>
      ∀ (f : Flow), Acc (Calls Γ) f → (∀ g, UsesBr Γ g bs → Calls Γ g f) →
        ∀ (d : Nat) (inside pre : List Name), ValidInside Γ f d inside →
          let cs := readAll Γ (readFlow Γ d inside) pre bs
          cs.flatMap (·.problems) = [] ∧ (cs.map (·.body)).flatMap stepNames = bs.named ∧
            (cs.map (·.body)).flatMap req = N ∧ (cs.map (·.body)).flatMap out = G ∧
            ∀ c ∈ cs, bodyProbs c.body I A = [])
    (motive_3 := fun f _ =>
      ∀ (d : Nat) (inside pre : List Name), ValidInside Γ f d inside →
        let c := readSteps Γ (readFlow Γ d inside) pre f.steps
        c.problems = [] ∧ check f.requires f.provides f.conditions c.body = [])
    ?_ ?_ ?_ ?_ ?_ ?_ ?_ ?_ ?_ ?_ h
  · intro _ _ _ _ _ _ _ _ _
    exact ⟨rfl, rfl, rfl, rfl, rfl⟩
  · exact fun {I A n T Rs Ps k cmd N G} hc hreq hprov hPs _ ihk => by
      intro f hfacc hsub d inside pre hval
      obtain ⟨hp, hn, hr, ho, hbp⟩ := ihk f hfacc (fun g hu => hsub g (Or.inr hu)) d inside pre hval
      dsimp only [readSteps]
      simp only [hc]
      have hne : (cmd.provides.isEmpty && Ps.isEmpty) = false := by
        cases h1 : cmd.provides with
        | nil =>
          cases h2 : Ps with
          | nil => simp [h1, h2] at hprov
          | cons _ _ => rfl
        | cons _ _ => rfl
      refine ⟨hp, by simp [stepNames, Steps.named, hn], by simp [req, hr], by simp [out, ho], ?_⟩
      simp only [bodyProbs, List.append_eq_nil_iff, report_nil, reportIf_nil, missing_nil]
      exact ⟨⟨⟨hreq, hne⟩, hPs⟩, hbp⟩
  · exact fun {I A n T k f' N G} hnc hfl _ hreq _ ihf ihk => by
      intro f hfacc hsub d inside pre hval
      have hcalls : Calls Γ f' f := hsub f' (Or.inl ⟨hnc, hfl⟩)
      obtain ⟨hind_nd, hlen, hind_mem⟩ := hval
      have hnotmem : T ∉ inside := by
        intro hmem
        obtain ⟨g, hg, hre⟩ := hind_mem T hmem
        rw [hfl] at hg
        cases hg
        exact acc_no_cycle hfacc f' hre hcalls
      have hcnt : inside.contains T = false := by
        cases hc : inside.contains T with
        | false => rfl
        | true => exact absurd (List.contains_iff_mem.mp hc) hnotmem
      have hnd' : (T :: inside).Nodup := List.nodup_cons.mpr ⟨hnotmem, hind_nd⟩
      have hsub_keys : T :: inside ⊆ Γ.flows.map Prod.fst := by
        intro U hU
        rcases List.mem_cons.mp hU with rfl | hU
        · exact List.mem_map.mpr ⟨(_, f'), lookup_mem hfl, rfl⟩
        · obtain ⟨g, hg, _⟩ := hind_mem U hU
          exact List.mem_map.mpr ⟨(U, g), lookup_mem hg, rfl⟩
      have hle : (T :: inside).length ≤ Γ.flows.length := by
        have h1 := nodup_length_le (T :: inside) (Γ.flows.map Prod.fst) hnd' hsub_keys
        have h2 : (Γ.flows.map Prod.fst).length = Γ.flows.length := by simp
        omega
      cases d with
      | zero => simp only [List.length_cons] at hle; omega
      | succ d' =>
        have hval' : ValidInside Γ f' d' (T :: inside) := by
          refine ⟨hnd', ?_, fun U hU => ?_⟩
          · simp only [List.length_cons] at hlen ⊢; omega
          · rcases List.mem_cons.mp hU with rfl | hU
            · exact ⟨f', hfl, .refl⟩
            · obtain ⟨g, hg, hre⟩ := hind_mem U hU
              exact ⟨g, hg, reachesEq_cons hcalls hre⟩
        obtain ⟨hip, hichk⟩ := ihf d' (T :: inside) (pre ++ [n]) hval'
        obtain ⟨htp, htn, htr, hto, htbp⟩ :=
          ihk f hfacc (fun g hu => hsub g (Or.inr hu)) (d' + 1) inside pre ⟨hind_nd, hlen, hind_mem⟩
        have hrf : readFlow Γ (d' + 1) inside T (pre ++ [n]) =
            some (f', readSteps Γ (readFlow Γ d' (T :: inside)) (pre ++ [n]) f'.steps) := by
          simp only [readFlow, hcnt, Bool.false_eq_true, ite_false, hfl]
          rfl
        dsimp only [readSteps]
        simp only [hnc, hfl, hrf]
        refine ⟨by simp [hip, htp], by simp [stepNames, Steps.named, htn],
          by simp [req, htr], by simp [out, hto], ?_⟩
        simp only [check, List.append_eq_nil_iff, List.map_eq_nil_iff, report_nil, reportIf_nil] at hichk
        obtain ⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩ := hichk
        simp only [bodyProbs, List.append_eq_nil_iff, report_nil, reportIf_nil, missing_nil]
        exact ⟨⟨hreq, by simp [h1, h2, h3, h4, h5]⟩, htbp⟩
  · exact fun {I A n w r Ps k N G} hw hr hPsne hPsI _ ihk => by
      intro f hfacc hsub d inside pre hval
      obtain ⟨hp, hn, hrk, hok, hbp⟩ := ihk f hfacc hsub d inside pre hval
      have hPs_emp : Ps.isEmpty = false := isEmpty_false_of_ne_nil hPsne
      have hr_sub : [r] ⊆ A := fun x hx => by
        simp only [List.mem_singleton] at hx
        exact hx ▸ hr
      rcases hw with rfl | rfl
      · dsimp only [readSteps]
        refine ⟨hp, by simp [stepNames, Steps.named, hn], by simp [req, hrk], by simp [out, hok], ?_⟩
        simp only [bodyProbs, List.append_eq_nil_iff, report_nil, reportIf_nil, missing_nil,
          List.nil_append]
        exact ⟨⟨⟨hr_sub, by simp [hPs_emp]⟩, hPsI⟩, hbp⟩
      · dsimp only [readSteps]
        refine ⟨hp, by simp [stepNames, Steps.named, hn], by simp [req, hrk], by simp [out, hok], ?_⟩
        simp only [bodyProbs, List.append_eq_nil_iff, report_nil, reportIf_nil, missing_nil,
          List.nil_append]
        exact ⟨⟨⟨hr_sub, by simp [hPs_emp]⟩, hPsI⟩, hbp⟩
  · exact fun {I A n T Rs Ps k cmd N G} hc hreqne hreq hprov hPs _ ihk => by
      intro f hfacc hsub d inside pre hval
      obtain ⟨hp, hn, hr, ho, hbp⟩ := ihk f hfacc hsub d inside pre hval
      dsimp only [readSteps]
      simp only [hc]
      have hreq_emp : (cmd.requires ++ Rs).isEmpty = false := isEmpty_false_of_ne_nil hreqne
      have hne : (cmd.provides.isEmpty && Ps.isEmpty) = false := by
        cases h1 : cmd.provides with
        | nil =>
          cases h2 : Ps with
          | nil => simp [h1, h2] at hprov
          | cons _ _ => rfl
        | cons _ _ => rfl
      refine ⟨by simp [hreq_emp, hp], by simp [stepNames, Steps.named, hn],
        by simp [req, hr], by simp [out, ho], ?_⟩
      simp only [bodyProbs, List.append_eq_nil_iff, report_nil, reportIf_nil, missing_nil]
      exact ⟨⟨⟨hreq, hne⟩, hPs⟩, hbp⟩
  · exact fun {I A n K b k N G N' G'} hK _ _ ihb ihk => by
      intro f hfacc hsub d inside pre hval
      obtain ⟨hpb, hnb, hrb, hob, hbpb⟩ :=
        ihb f hfacc (fun g hu => hsub g (Or.inl hu)) d inside pre hval
      obtain ⟨hpk, hnk, hrk, hok, hbpk⟩ :=
        ihk f hfacc (fun g hu => hsub g (Or.inr hu)) d inside pre hval
      dsimp only [readSteps]
      have hK0 : (K == 0) = false := by
        cases K with
        | zero => omega
        | succ _ => rfl
      refine ⟨by simp [hpb, hpk], by simp [stepNames, Steps.named, hnb, hnk],
        by simp [req, hrb, hrk], by simp [out, hob, hok], ?_⟩
      simp only [bodyProbs, List.append_eq_nil_iff, reportIf_nil, hob]
      exact ⟨⟨hK0, hbpb⟩, hbpk⟩
  · exact fun {I A n bs k N G N' G'} _ _ ihbs ihk => by
      intro f hfacc hsub d inside pre hval
      obtain ⟨hpbs, hnbs, hrbs, hobs, hbpbs⟩ :=
        ihbs f hfacc (fun g hu => hsub g (Or.inl hu)) d inside pre hval
      obtain ⟨hpk, hnk, hrk, hok, hbpk⟩ :=
        ihk f hfacc (fun g hu => hsub g (Or.inr hu)) d inside pre hval
      dsimp only [readSteps]
      refine ⟨by simp [hpbs, hpk], by rw [stepNames_parOf]; simp [Steps.named, hnbs, hnk],
        by rw [req_parOf]; simp [hrbs, hrk], by rw [out_parOf]; simp [hobs, hok], ?_⟩
      rw [bodyProbs_parOf]
      refine ⟨fun x hx => ?_, ?_⟩
      · obtain ⟨c, hc, rfl⟩ := List.mem_map.mp hx
        exact hbpbs c hc
      · rw [hobs]; exact hbpk
  · intro _ _ _ _ _ _ _ _ _
    exact ⟨rfl, rfl, rfl, rfl, fun _ hc => (by cases hc)⟩
  · exact fun {I A b bs N G N' G'} _ _ ihb ihbs => by
      intro f hfacc hsub d inside pre hval
      obtain ⟨hpb, hnb, hrb, hob, hbpb⟩ :=
        ihb f hfacc (fun g hu => hsub g (Or.inl hu)) d inside pre hval
      obtain ⟨hpbs, hnbs, hrbs, hobs, hbpbs⟩ :=
        ihbs f hfacc (fun g hu => hsub g (Or.inr hu)) d inside pre hval
      dsimp only [readAll]
      refine ⟨by simp [hpb, hpbs], by simp [Branches.named, hnb, hnbs],
        by simp [hrb, hrbs], by simp [hob, hobs], fun c hc => ?_⟩
      rcases List.mem_cons.mp hc with rfl | hc
      · exact hbpb
      · exact hbpbs c hc
  · exact fun {f N G} hnd hfits hprov hexp huse ihfits => by
      intro d inside pre hval
      have hfacc : Acc (Calls Γ) f := flowOk_acc (.intro hnd hfits hprov hexp huse)
      obtain ⟨hp, hn, hr, ho, hbp⟩ := ihfits f hfacc (fun _ hu => hu) d inside pre hval
      have hnd' : (stepNames (readSteps Γ (readFlow Γ d inside) pre f.steps).body).Nodup := by
        rw [hn]; exact hnd
      have hrep : repeated [] (stepNames (readSteps Γ (readFlow Γ d inside) pre f.steps).body) = [] :=
        repeated_of_nodup _ [] hnd' (fun _ _ hc => by cases hc)
      have hexp' : f.provides ⊆ out (readSteps Γ (readFlow Γ d inside) pre f.steps).body := by
        rw [ho]; exact hexp
      have huse' : f.requires ⊆ req (readSteps Γ (readFlow Γ d inside) pre f.steps).body := by
        rw [hr]; exact huse
      refine ⟨hp, ?_⟩
      simp only [check, List.append_eq_nil_iff, List.map_eq_nil_iff, report_nil, reportIf_nil,
        missing_nil]
      exact ⟨⟨⟨⟨hrep, hbp⟩, isEmpty_false_of_ne_nil hprov⟩, hexp'⟩, huse'⟩

private def InnerOk (Γ : Catalog) (inner : Name → List Name → Option (Flow × Core)) : Prop :=
  ∀ T pre f c, inner T pre = some (f, c) →
    Γ.flow T = some f ∧
    (c.problems = [] → check f.requires f.provides f.conditions c.body = [] → FlowOk Γ f)

mutual
private theorem fits_of_readSteps (Γ : Catalog)
    (inner : Name → List Name → Option (Flow × Core)) (hinner : InnerOk Γ inner) :
    ∀ (s : Steps) (I A pre : List Name),
      let c := readSteps Γ inner pre s
      c.problems = [] → bodyProbs c.body I A = [] →
      Fits Γ I A s (req c.body) (out c.body) ∧ stepNames c.body = s.named
  | .nil, _, _, _, _, _ => ⟨.nil, rfl⟩
  | .use n T Rs Ps k, I, A, pre, hprob, hbp => by
    dsimp only [readSteps] at hprob hbp ⊢
    cases hc : Γ.command T with
    | some c =>
      simp only [hc] at hprob hbp ⊢
      simp only [bodyProbs, List.append_eq_nil_iff, report_nil, reportIf_nil, missing_nil] at hbp
      obtain ⟨⟨⟨hreq, hprov⟩, hPs⟩, htk⟩ := hbp
      have hprov' : c.provides ++ Ps ≠ [] := by
        intro e
        cases hp1 : c.provides with
        | nil =>
          cases hp2 : Ps with
          | nil => rw [hp1, hp2] at hprov; simp at hprov
          | cons _ _ => rw [hp1, hp2] at e; cases e
        | cons _ _ => rw [hp1] at e; cases e
      obtain ⟨hfk, hnk⟩ := fits_of_readSteps Γ inner hinner k I (A ++ (c.provides ++ Ps)) pre hprob htk
      exact ⟨Fits.command hc hreq hprov' hPs hfk, by simp [stepNames, Steps.named, hnk]⟩
    | none =>
      simp only [hc] at hprob hbp ⊢
      cases hfl : Γ.flow T with
      | none => simp only [hfl, problem] at hprob; cases hprob
      | some _ =>
        simp only [hfl] at hprob hbp ⊢
        cases hin : inner T (pre ++ [n]) with
        | none =>
          simp only [hin, List.append_eq_nil_iff, problem] at hprob
          cases hprob.1.2
        | some pair =>
          rcases pair with ⟨f, i⟩
          simp only [hin, List.append_eq_nil_iff] at hprob
          simp only [hin] at hbp ⊢
          obtain ⟨⟨hstated, hip⟩, htp⟩ := hprob
          have hRP : Rs = [] ∧ Ps = [] := by
            cases hRs : Rs with
            | nil =>
              cases hPs : Ps with
              | nil => exact ⟨rfl, rfl⟩
              | cons _ _ => simp [hRs, hPs, problem] at hstated
            | cons _ _ => simp [hRs, problem] at hstated
          obtain ⟨rfl, rfl⟩ := hRP
          have hip' : i.problems = [] := by
            cases hq : i.problems with
            | nil => rfl
            | cons _ _ => simp [hq, problem] at hip
          simp only [bodyProbs, List.append_eq_nil_iff, report_nil, reportIf_nil, missing_nil,
            Bool.not_eq_false', Bool.and_eq_true, List.isEmpty_iff] at hbp
          obtain ⟨⟨hreq, ⟨⟨⟨hrep, hbp'⟩, hprov⟩, hexp⟩, huse⟩, htk⟩ := hbp
          have hprov_false : f.provides.isEmpty = false := by
            cases hq : f.provides.isEmpty with
            | false => rfl
            | true => simp [hq] at hprov
          have hchk : check f.requires f.provides f.conditions i.body = [] := by
            simp only [check, List.append_eq_nil_iff, List.map_eq_nil_iff, report_nil,
              reportIf_nil, missing_nil]
            exact ⟨⟨⟨⟨hrep, hbp'⟩, hprov_false⟩, hexp⟩, huse⟩
          obtain ⟨hfl_f, hfok⟩ := hinner T (pre ++ [n]) f i hin
          obtain ⟨hfk, hnk⟩ := fits_of_readSteps Γ inner hinner k I (A ++ f.provides) pre htp htk
          exact ⟨Fits.flow hc hfl_f (hfok hip' hchk) hreq hfk,
            by simp [stepNames, Steps.named, hnk]⟩
  | .integrate n w Rs Ps k, I, A, pre, hprob, hbp => by
    dsimp only [readSteps] at hprob hbp ⊢
    cases w with
    | last =>
      cases Rs with
      | nil => cases hprob
      | cons r rs =>
        cases rs with
        | cons _ _ => cases hprob
        | nil =>
          simp only [bodyProbs, List.append_eq_nil_iff, report_nil, reportIf_nil, missing_nil,
            List.nil_append] at hbp
          obtain ⟨⟨⟨hreq, hPs_emp⟩, hPsI⟩, htk⟩ := hbp
          have hr : r ∈ A := hreq (List.mem_cons_self ..)
          have hPsne : Ps ≠ [] := by
            intro e; rw [e] at hPs_emp; simp at hPs_emp
          obtain ⟨hfk, hnk⟩ := fits_of_readSteps Γ inner hinner k I (A ++ Ps) pre hprob htk
          refine ⟨?_, by simp [stepNames, Steps.named, hnk]⟩
          simpa [req, out] using Fits.integrate (Or.inl rfl) hr hPsne hPsI hfk
    | all =>
      cases Rs with
      | nil => cases hprob
      | cons r rs =>
        cases rs with
        | cons _ _ => cases hprob
        | nil =>
          simp only [bodyProbs, List.append_eq_nil_iff, report_nil, reportIf_nil, missing_nil,
            List.nil_append] at hbp
          obtain ⟨⟨⟨hreq, hPs_emp⟩, hPsI⟩, htk⟩ := hbp
          have hr : r ∈ A := hreq (List.mem_cons_self ..)
          have hPsne : Ps ≠ [] := by
            intro e; rw [e] at hPs_emp; simp at hPs_emp
          obtain ⟨hfk, hnk⟩ := fits_of_readSteps Γ inner hinner k I (A ++ Ps) pre hprob htk
          refine ⟨?_, by simp [stepNames, Steps.named, hnk]⟩
          simpa [req, out] using Fits.integrate (Or.inr rfl) hr hPsne hPsI hfk
    | command T =>
      cases hc : Γ.command T with
      | none => simp only [hc, problem] at hprob; cases hprob
      | some c =>
        simp only [hc, List.append_eq_nil_iff] at hprob
        simp only [hc] at hbp ⊢
        obtain ⟨hne, htp⟩ := hprob
        have hreqne : c.requires ++ Rs ≠ [] := by
          intro e; simp [e, problem] at hne
        simp only [bodyProbs, List.append_eq_nil_iff, report_nil, reportIf_nil, missing_nil] at hbp
        obtain ⟨⟨⟨hreq, hprov⟩, hPs⟩, htk⟩ := hbp
        have hprov' : c.provides ++ Ps ≠ [] := by
          intro e
          cases hp1 : c.provides with
          | nil =>
            cases hp2 : Ps with
            | nil => rw [hp1, hp2] at hprov; simp at hprov
            | cons _ _ => rw [hp1, hp2] at e; cases e
          | cons _ _ => rw [hp1] at e; cases e
        obtain ⟨hfk, hnk⟩ := fits_of_readSteps Γ inner hinner k I (A ++ (c.provides ++ Ps)) pre htp htk
        exact ⟨Fits.integrateBy hc hreqne hreq hprov' hPs hfk,
          by simp [stepNames, Steps.named, hnk]⟩
  | .loop n K b k, I, A, pre, hprob, hbp => by
    dsimp only [readSteps] at hprob hbp ⊢
    simp only [List.append_eq_nil_iff] at hprob
    simp only [bodyProbs, List.append_eq_nil_iff, reportIf_nil] at hbp
    obtain ⟨hpb, hpk⟩ := hprob
    obtain ⟨⟨hK, hbb⟩, hbk⟩ := hbp
    have hKpos : 0 < K := by
      cases K with
      | zero => simp at hK
      | succ _ => omega
    obtain ⟨hfb, hnb⟩ := fits_of_readSteps Γ inner hinner b I A pre hpb hbb
    obtain ⟨hfk, hnk⟩ :=
      fits_of_readSteps Γ inner hinner k I (A ++ out (readSteps Γ inner pre b).body) pre hpk hbk
    exact ⟨Fits.loop hKpos hfb hfk, by simp [stepNames, Steps.named, hnb, hnk]⟩
  | .parallel n bs k, I, A, pre, hprob, hbp => by
    dsimp only [readSteps] at hprob hbp ⊢
    simp only [List.append_eq_nil_iff] at hprob
    obtain ⟨hpbs, hpk⟩ := hprob
    rw [bodyProbs_parOf] at hbp
    obtain ⟨hbpbs, hbpk⟩ := hbp
    have hbpbs' : ∀ c ∈ readAll Γ inner pre bs, bodyProbs c.body I A = [] :=
      fun c hc => hbpbs c.body (List.mem_map.mpr ⟨c, hc, rfl⟩)
    obtain ⟨hfbs, hnbs⟩ := fitAll_of_readAll Γ inner hinner bs I A pre hpbs hbpbs'
    obtain ⟨hfk, hnk⟩ := fits_of_readSteps Γ inner hinner k I
      (A ++ ((readAll Γ inner pre bs).map (·.body)).flatMap out) pre hpk hbpk
    refine ⟨?_, ?_⟩
    · rw [req_parOf, out_parOf]; exact Fits.parallel hfbs hfk
    · rw [stepNames_parOf]; simp [Steps.named, hnbs, hnk]
private theorem fitAll_of_readAll (Γ : Catalog)
    (inner : Name → List Name → Option (Flow × Core)) (hinner : InnerOk Γ inner) :
    ∀ (bs : Branches) (I A pre : List Name),
      let cs := readAll Γ inner pre bs
      cs.flatMap (·.problems) = [] → (∀ c ∈ cs, bodyProbs c.body I A = []) →
      FitAll Γ I A bs ((cs.map (·.body)).flatMap req) ((cs.map (·.body)).flatMap out) ∧
        (cs.map (·.body)).flatMap stepNames = bs.named
  | .nil, _, _, _, _, _ => ⟨.nil, rfl⟩
  | .more b bs, I, A, pre, hprob, hbp => by
    dsimp only [readAll] at hprob hbp ⊢
    simp only [List.flatMap_cons, List.append_eq_nil_iff] at hprob
    obtain ⟨hpb, hpbs⟩ := hprob
    obtain ⟨hfb, hnb⟩ := fits_of_readSteps Γ inner hinner b I A pre hpb (hbp _ (List.mem_cons_self ..))
    obtain ⟨hfbs, hnbs⟩ :=
      fitAll_of_readAll Γ inner hinner bs I A pre hpbs (fun c hc => hbp c (List.mem_cons_of_mem _ hc))
    simp only [List.map_cons, List.flatMap_cons, Branches.named]
    exact ⟨FitAll.more hfb hfbs, by rw [hnb, hnbs]⟩
end

private theorem flowOk_of_innerOk {Γ : Catalog} {inner : Name → List Name → Option (Flow × Core)}
    (hinner : InnerOk Γ inner) {f : Flow} {pre : List Name}
    (hp : (readSteps Γ inner pre f.steps).problems = [])
    (hc : check f.requires f.provides f.conditions (readSteps Γ inner pre f.steps).body = []) :
    FlowOk Γ f := by
  simp only [check, List.append_eq_nil_iff, List.map_eq_nil_iff, report_nil, reportIf_nil,
    missing_nil] at hc
  obtain ⟨⟨⟨⟨hrep, hbp⟩, hprov⟩, hexp⟩, huse⟩ := hc
  obtain ⟨hfits, hnames⟩ :=
    fits_of_readSteps Γ inner hinner f.steps f.conditions f.requires pre hp hbp
  have hnd : f.steps.named.Nodup := by
    rw [← hnames]; exact (repeated_nil _ _ hrep).1
  have hne : f.provides ≠ [] := by
    intro e; rw [e] at hprov; simp at hprov
  exact FlowOk.intro hnd hfits hne hexp huse

private theorem innerOk_readFlow (Γ : Catalog) :
    ∀ (d : Nat) (inside : List Name), InnerOk Γ (readFlow Γ d inside)
  | 0, _, _, _, _, _, h => by simp [readFlow] at h
  | d + 1, inside, T, pre, f, c, h => by
    simp only [readFlow] at h
    cases hcnt : inside.contains T with
    | true => simp only [hcnt, ite_true] at h; cases h
    | false =>
      cases hfl : Γ.flow T with
      | none => simp [hcnt, hfl] at h
      | some f' =>
        simp only [hcnt, Bool.false_eq_true, ite_false, hfl, Option.map, Option.some.injEq,
          Prod.mk.injEq] at h
        obtain ⟨rfl, rfl⟩ := h
        exact ⟨rfl, fun hp hc => flowOk_of_innerOk (innerOk_readFlow Γ d (T :: inside)) hp hc⟩

private def PicksPath (pre : List Name) (c : Core) : Prop :=
  ∀ path p, (path, p) ∈ c.picks → ∃ n ∈ stepNames c.body, ∃ tl, path = pre ++ n :: tl

mutual
private theorem picksPath_readSteps (Γ : Catalog)
    (inner : Name → List Name → Option (Flow × Core))
    (hinner : ∀ T pre f c, inner T pre = some (f, c) → PicksPath pre c) :
    ∀ (s : Steps) (pre : List Name), PicksPath pre (readSteps Γ inner pre s)
  | .nil, _, _, _, hc => by simp [readSteps] at hc
  | .use n T Rs Ps k, pre, path, p, hc => by
    dsimp only [readSteps] at hc ⊢
    cases hcmd : Γ.command T with
    | some c =>
      simp only [hcmd] at hc ⊢
      obtain ⟨m, hm, tl, e⟩ := picksPath_readSteps Γ inner hinner k pre path p hc
      exact ⟨m, List.mem_cons_of_mem n hm, tl, e⟩
    | none =>
      simp only [hcmd] at hc ⊢
      cases hfl : Γ.flow T with
      | none =>
        simp only [hfl] at hc ⊢
        obtain ⟨m, hm, tl, e⟩ := picksPath_readSteps Γ inner hinner k pre path p hc
        exact ⟨m, by simp [stepNames, hm], tl, e⟩
      | some _ =>
        simp only [hfl] at hc ⊢
        cases hin : inner T (pre ++ [n]) with
        | none =>
          simp only [hin] at hc ⊢
          obtain ⟨m, hm, tl, e⟩ := picksPath_readSteps Γ inner hinner k pre path p hc
          exact ⟨m, by simp [stepNames, hm], tl, e⟩
        | some pair =>
          rcases pair with ⟨f, i⟩
          simp only [hin] at hc ⊢
          rcases List.mem_append.mp hc with hi | ht
          · obtain ⟨m, _, tl, e⟩ := hinner T (pre ++ [n]) f i hin path p hi
            exact ⟨n, List.mem_cons_self .., m :: tl, by simp [e]⟩
          · obtain ⟨m, hm, tl, e⟩ := picksPath_readSteps Γ inner hinner k pre path p ht
            exact ⟨m, List.mem_cons_of_mem n hm, tl, e⟩
  | .integrate n w Rs Ps k, pre, path, p, hc => by
    dsimp only [readSteps] at hc ⊢
    cases w with
    | last =>
      rcases List.mem_cons.mp hc with heq | ht
      · simp only [Prod.mk.injEq] at heq
        exact ⟨n, List.mem_cons_self .., [], heq.1⟩
      · obtain ⟨m, hm, tl, e⟩ := picksPath_readSteps Γ inner hinner k pre path p ht
        exact ⟨m, List.mem_cons_of_mem n hm, tl, e⟩
    | all =>
      rcases List.mem_cons.mp hc with heq | ht
      · simp only [Prod.mk.injEq] at heq
        exact ⟨n, List.mem_cons_self .., [], heq.1⟩
      · obtain ⟨m, hm, tl, e⟩ := picksPath_readSteps Γ inner hinner k pre path p ht
        exact ⟨m, List.mem_cons_of_mem n hm, tl, e⟩
    | command T =>
      cases hcmd : Γ.command T with
      | none =>
        simp only [hcmd] at hc ⊢
        obtain ⟨m, hm, tl, e⟩ := picksPath_readSteps Γ inner hinner k pre path p hc
        exact ⟨m, List.mem_cons_of_mem n hm, tl, e⟩
      | some c =>
        simp only [hcmd] at hc ⊢
        obtain ⟨m, hm, tl, e⟩ := picksPath_readSteps Γ inner hinner k pre path p hc
        exact ⟨m, List.mem_cons_of_mem n hm, tl, e⟩
  | .loop n K b k, pre, path, p, hc => by
    dsimp only [readSteps] at hc ⊢
    rcases List.mem_append.mp hc with hb | hk
    · obtain ⟨m, hm, tl, e⟩ := picksPath_readSteps Γ inner hinner b pre path p hb
      exact ⟨m, by simp [stepNames, hm], tl, e⟩
    · obtain ⟨m, hm, tl, e⟩ := picksPath_readSteps Γ inner hinner k pre path p hk
      exact ⟨m, by simp [stepNames, hm], tl, e⟩
  | .parallel n bs k, pre, path, p, hc => by
    dsimp only [readSteps] at hc ⊢
    rcases List.mem_append.mp hc with hbs | hk
    · obtain ⟨c, hcmem, hcp⟩ := List.mem_flatMap.mp hbs
      obtain ⟨m, hm, tl, e⟩ := picksPath_readAll Γ inner hinner bs pre c hcmem path p hcp
      refine ⟨m, ?_, tl, e⟩
      rw [stepNames_parOf]
      simp only [List.mem_append, List.mem_flatMap]
      exact Or.inl (Or.inr ⟨c.body, List.mem_map.mpr ⟨c, hcmem, rfl⟩, hm⟩)
    · obtain ⟨m, hm, tl, e⟩ := picksPath_readSteps Γ inner hinner k pre path p hk
      refine ⟨m, ?_, tl, e⟩
      rw [stepNames_parOf]
      simp only [List.mem_append]
      exact Or.inr hm
private theorem picksPath_readAll (Γ : Catalog)
    (inner : Name → List Name → Option (Flow × Core))
    (hinner : ∀ T pre f c, inner T pre = some (f, c) → PicksPath pre c) :
    ∀ (bs : Branches) (pre : List Name) (c : Core), c ∈ readAll Γ inner pre bs → PicksPath pre c
  | .nil, _, _, hc => by cases hc
  | .more b bs, pre, c, hc => by
    dsimp only [readAll] at hc
    rcases List.mem_cons.mp hc with rfl | hc
    · exact picksPath_readSteps Γ inner hinner b pre
    · exact picksPath_readAll Γ inner hinner bs pre c hc
end

private theorem due_andThen {a : Out V} {f : Board V → Out V} {d : Due V}
    (h : d ∈ (a.andThen f).due) : d ∈ a.due ∨ d ∈ (f a.adds).due := by
  unfold Out.andThen at h
  split at h
  · exact List.mem_append.mp h
  · exact Or.inl h

private theorem due_rounds {f : Nat → Board V → Out V} {d : Due V} :
    ∀ (m j : Nat) (C : Board V), d ∈ (rounds f m j C).due → ∃ i C', d ∈ (f i C').due
  | 0, _, _, h => by simp [rounds, Out.empty] at h
  | m + 1, j, C, h => by
    rcases due_andThen h with h | h
    · exact ⟨j, C, h⟩
    · exact due_rounds m (j + 1) _ h

private theorem due_parOf {E : Ended V} (ns : List Name) (pre : Sid) (rs : List Nat) (C : Board V)
    {d : Due V} :
    ∀ (bs : List Body) (k : Body),
      d ∈ (walk E (parOf ns bs k) pre rs C).due →
      (∃ b ∈ bs, d ∈ (walk E b pre rs C).due) ∨ (∃ C', d ∈ (walk E k pre rs C').due)
  | [], k, h => by
    simp only [parOf, walk] at h
    rcases due_andThen h with h | h
    · unfold parOut at h; split at h <;> simp [walk, Out.empty] at h
    · exact Or.inr ⟨_, h⟩
  | [b], k, h => by
    simp only [parOf, walk] at h
    rcases due_andThen h with h | h
    · unfold parOut at h; split at h
      · simp at h
      · simp [walk, Out.empty] at h
        exact Or.inl ⟨b, List.mem_cons_self .., h⟩
    · exact Or.inr ⟨_, h⟩
  | [a, b], k, h => by
    simp only [parOf, walk] at h
    rcases due_andThen h with h | h
    · unfold parOut at h; split at h
      · simp at h
      · rcases List.mem_append.mp h with ha | hb
        · exact Or.inl ⟨a, List.mem_cons_self .., ha⟩
        · exact Or.inl ⟨b, List.mem_cons_of_mem a (List.mem_cons_self ..), hb⟩
    · exact Or.inr ⟨_, h⟩
  | a :: b :: c :: l, k, h => by
    simp only [parOf, walk] at h
    rcases due_andThen h with h | h
    · unfold parOut at h; split at h
      · simp at h
      · rcases List.mem_append.mp h with ha | hrest
        · exact Or.inl ⟨a, List.mem_cons_self .., ha⟩
        · rcases due_parOf [] pre rs C (b :: c :: l) .nil hrest with ⟨x, hx, hdx⟩ | ⟨_, hnil⟩
          · exact Or.inl ⟨x, List.mem_cons_of_mem a hx, hdx⟩
          · simp [walk, Out.empty] at hnil
    · exact Or.inr ⟨_, h⟩

private theorem due_path {E : Ended V} {B : Body} {pre : Sid} {rs : List Nat} {C : Board V}
    {d : Due V} (h : d ∈ (walk E B pre rs C).due) :
    ∃ n ∈ stepNames B, ∃ tl, d.id.map (·.1) = pre.map (·.1) ++ n :: tl := by
  obtain ⟨_, hsite⟩ := due_site B pre rs C d h
  obtain ⟨n, hn, _, tl, hid⟩ := site_id B pre rs _ hsite
  have hid' : d.id = pre ++ _ :: tl := hid
  exact ⟨n, hn, tl.map (·.1), by rw [hid']; simp⟩

private theorem path_head_eq {pre tl tl' : List Name} {n m : Name}
    (h : pre ++ n :: tl = pre ++ m :: tl') : n = m := by
  have := List.append_cancel_left h
  simp only [List.cons.injEq] at this
  exact this.1

private def PickDueOk (pre : List Name) (c : Core) : Prop :=
  ∀ (E : Ended V) (pre_sid : Sid) (rs : List Nat) (C : Board V) (d : Due V) (p : Pick),
    pre_sid.map (·.1) = pre →
    d ∈ (walk E c.body pre_sid rs C).due →
    (d.id.map (·.1), p) ∈ c.picks →
    d.Ps ≠ [] ∧ d.handed ≠ []

private def InnerPickOk (inner : Name → List Name → Option (Flow × Core)) : Prop :=
  ∀ T pre f c, inner T pre = some (f, c) →
    PicksPath pre c ∧
    (c.problems = [] → (stepNames c.body).Nodup → Distinct c.body → Stated c.body f.conditions →
      PickDueOk (V := V) pre c)

mutual
private theorem pickDueOk_readSteps (Γ : Catalog)
    (inner : Name → List Name → Option (Flow × Core)) (hinner : InnerPickOk (V := V) inner) :
    ∀ (s : Steps) (pre I : List Name),
      let c := readSteps Γ inner pre s
      c.problems = [] → (stepNames c.body).Nodup → Distinct c.body → Stated c.body I →
      PickDueOk (V := V) pre c
  | .nil, _, _, _, _, _, _, _, _, _, _, _, _, _, hd, _ => by
    simp [readSteps, walk, Out.empty] at hd
  | .use n T Rs Ps k, pre, I, hprob, hnd, hdist, hstat, E, pre_sid, rs, C, d, p, hpre, hd, hpmem => by
    dsimp only [readSteps] at hprob hnd hdist hstat hd hpmem
    cases hcmd : Γ.command T with
    | some c' =>
      simp only [hcmd] at hprob hnd hdist hstat hd hpmem
      simp only [stepNames, List.nodup_cons] at hnd
      rcases due_andThen hd with hd1 | hd2
      · unfold stepOut at hd1
        split at hd1
        · split at hd1
          · simp at hd1
          · simp only [List.mem_singleton] at hd1
            subst hd1
            obtain ⟨m, hm, tl, hpp⟩ :=
              picksPath_readSteps Γ inner (fun T pre f c h => (hinner T pre f c h).1) k pre _ _ hpmem
            have heq : pre ++ n :: [] = pre ++ m :: tl := by simpa [hpre] using hpp
            have hnm := path_head_eq heq
            rw [← hnm] at hm
            exact absurd hm hnd.1
        · simp at hd1
      · exact pickDueOk_readSteps Γ inner hinner k pre I hprob hnd.2 hdist hstat.2.2
          E pre_sid rs _ d p hpre hd2 hpmem
    | none =>
      simp only [hcmd] at hprob hnd hdist hstat hd hpmem
      cases hfl : Γ.flow T with
      | none => simp only [hfl, problem] at hprob; cases hprob
      | some _ =>
        simp only [hfl] at hprob hnd hdist hstat hd hpmem
        cases hin : inner T (pre ++ [n]) with
        | none =>
          simp only [hin, List.append_eq_nil_iff, problem] at hprob
          cases hprob.1.2
        | some pair =>
          rcases pair with ⟨f, i⟩
          simp only [hin, List.append_eq_nil_iff] at hprob
          simp only [hin] at hnd hdist hstat hd hpmem
          obtain ⟨⟨_, hip⟩, htp⟩ := hprob
          have hip' : i.problems = [] := by
            cases hq : i.problems with
            | nil => rfl
            | cons _ _ => simp [hq, problem] at hip
          simp only [stepNames, List.nodup_cons] at hnd
          obtain ⟨hi_path, hi_ok⟩ := hinner T (pre ++ [n]) f i hin
          rcases due_andThen hd with hd1 | hd2
          · unfold flowOut at hd1
            split at hd1
            · dsimp only at hd1
              split at hd1
              · simp at hd1
              · have hpre' : (pre_sid ++ [(n, rs)]).map (·.1) = pre ++ [n] := by simp [hpre]
                obtain ⟨m, _, tl, hdp⟩ := due_path hd1
                rw [hpre'] at hdp
                rcases List.mem_append.mp hpmem with hpi | hpt
                · exact hi_ok hip' hdist.1 hdist.2.1 hstat.1
                    E (pre_sid ++ [(n, rs)]) [] (restrict f.requires C) d p hpre' hd1 hpi
                · obtain ⟨m', hm', tl', hpp⟩ :=
                    picksPath_readSteps Γ inner (fun T pre f c h => (hinner T pre f c h).1) k pre _ _ hpt
                  have heq : pre ++ n :: m :: tl = pre ++ m' :: tl' := by
                    simpa [List.append_assoc] using hdp.symm.trans hpp
                  have hnm := path_head_eq heq
                  rw [← hnm] at hm'
                  exact absurd hm' hnd.1
            · simp at hd1
          · obtain ⟨m, hm, tl, hdp⟩ := due_path hd2
            rw [hpre] at hdp
            rcases List.mem_append.mp hpmem with hpi | hpt
            · obtain ⟨m', _, tl', hpp⟩ := hi_path _ _ hpi
              have heq : pre ++ n :: m' :: tl' = pre ++ m :: tl := by
                simpa [List.append_assoc] using hpp.symm.trans hdp
              have hnm := path_head_eq heq
              rw [← hnm] at hm
              exact absurd hm hnd.1
            · exact pickDueOk_readSteps Γ inner hinner k pre I htp hnd.2 hdist.2.2 hstat.2
                E pre_sid rs _ d p hpre hd2 hpt
  | .integrate n w Rs Ps k, pre, I, hprob, hnd, hdist, hstat, E, pre_sid, rs, C, d, p, hpre, hd, hpmem => by
    dsimp only [readSteps] at hprob hnd hdist hstat hd hpmem
    cases w with
    | last =>
      cases Rs with
      | nil => cases hprob
      | cons r rs' =>
        cases rs' with
        | cons _ _ => cases hprob
        | nil =>
          simp only [stepNames, List.nodup_cons] at hnd
          have hPsne : Ps ≠ [] := by
            rcases hstat.1 with h | h
            · exact absurd rfl h
            · exact h
          rcases due_andThen hd with hd1 | hd2
          · unfold stepOut at hd1
            split at hd1
            · rename_i hready
              split at hd1
              · simp at hd1
              · simp only [List.mem_singleton] at hd1
                subst hd1
                have hr_mem : r ∈ names C := ready_iff.mp hready (List.mem_cons_self ..)
                obtain ⟨fr, hfr, hfrn⟩ := List.mem_map.mp hr_mem
                have hfr_hand : fr ∈ restrict ([] ++ [r]) C :=
                  List.mem_filter.mpr ⟨hfr, List.contains_iff_mem.mpr (by simp [hfrn])⟩
                refine ⟨hPsne, fun hemp => ?_⟩
                rw [show restrict ([] ++ [r]) C = [] from hemp] at hfr_hand
                cases hfr_hand
            · simp at hd1
          · obtain ⟨m, hm, tl, hdp⟩ := due_path hd2
            rw [hpre] at hdp
            rcases List.mem_cons.mp hpmem with heq | hpt
            · simp only [Prod.mk.injEq] at heq
              have heq' : pre ++ n :: [] = pre ++ m :: tl := heq.1.symm.trans hdp
              have hnm := path_head_eq heq'
              rw [← hnm] at hm
              exact absurd hm hnd.1
            · exact pickDueOk_readSteps Γ inner hinner k pre I hprob hnd.2 hdist hstat.2.2
                E pre_sid rs _ d p hpre hd2 hpt
    | all =>
      cases Rs with
      | nil => cases hprob
      | cons r rs' =>
        cases rs' with
        | cons _ _ => cases hprob
        | nil =>
          simp only [stepNames, List.nodup_cons] at hnd
          have hPsne : Ps ≠ [] := by
            rcases hstat.1 with h | h
            · exact absurd rfl h
            · exact h
          rcases due_andThen hd with hd1 | hd2
          · unfold stepOut at hd1
            split at hd1
            · rename_i hready
              split at hd1
              · simp at hd1
              · simp only [List.mem_singleton] at hd1
                subst hd1
                have hr_mem : r ∈ names C := ready_iff.mp hready (List.mem_cons_self ..)
                obtain ⟨fr, hfr, hfrn⟩ := List.mem_map.mp hr_mem
                have hfr_hand : fr ∈ restrict ([] ++ [r]) C :=
                  List.mem_filter.mpr ⟨hfr, List.contains_iff_mem.mpr (by simp [hfrn])⟩
                refine ⟨hPsne, fun hemp => ?_⟩
                rw [show restrict ([] ++ [r]) C = [] from hemp] at hfr_hand
                cases hfr_hand
            · simp at hd1
          · obtain ⟨m, hm, tl, hdp⟩ := due_path hd2
            rw [hpre] at hdp
            rcases List.mem_cons.mp hpmem with heq | hpt
            · simp only [Prod.mk.injEq] at heq
              have heq' : pre ++ n :: [] = pre ++ m :: tl := heq.1.symm.trans hdp
              have hnm := path_head_eq heq'
              rw [← hnm] at hm
              exact absurd hm hnd.1
            · exact pickDueOk_readSteps Γ inner hinner k pre I hprob hnd.2 hdist hstat.2.2
                E pre_sid rs _ d p hpre hd2 hpt
    | command T =>
      cases hcmd : Γ.command T with
      | none => simp only [hcmd, problem] at hprob; cases hprob
      | some c' =>
        simp only [hcmd, List.append_eq_nil_iff] at hprob
        simp only [hcmd] at hnd hdist hstat hd hpmem
        obtain ⟨_, htp⟩ := hprob
        simp only [stepNames, List.nodup_cons] at hnd
        rcases due_andThen hd with hd1 | hd2
        · unfold stepOut at hd1
          split at hd1
          · split at hd1
            · simp at hd1
            · simp only [List.mem_singleton] at hd1
              subst hd1
              obtain ⟨m, hm, tl, hpp⟩ :=
                picksPath_readSteps Γ inner (fun T pre f c h => (hinner T pre f c h).1) k pre _ _ hpmem
              have heq : pre ++ n :: [] = pre ++ m :: tl := by simpa [hpre] using hpp
              have hnm := path_head_eq heq
              rw [← hnm] at hm
              exact absurd hm hnd.1
          · simp at hd1
        · exact pickDueOk_readSteps Γ inner hinner k pre I htp hnd.2 hdist hstat.2.2
            E pre_sid rs _ d p hpre hd2 hpmem
  | .loop n K b k, pre, I, hprob, hnd, hdist, hstat, E, pre_sid, rs, C, d, p, hpre, hd, hpmem => by
    dsimp only [readSteps] at hprob hnd hdist hstat hd hpmem
    simp only [List.append_eq_nil_iff] at hprob
    simp only [stepNames, List.nodup_cons, List.nodup_append] at hnd
    obtain ⟨_, hndb, hndk, hdisj⟩ := hnd
    rcases due_andThen hd with hd1 | hd2
    · obtain ⟨j, C', hdj⟩ := due_rounds K 1 C hd1
      obtain ⟨m, hm, tl, hdp⟩ := due_path hdj
      rw [hpre] at hdp
      rcases List.mem_append.mp hpmem with hpb | hpk
      · exact pickDueOk_readSteps Γ inner hinner b pre I hprob.1 hndb hdist.1 hstat.1
          E pre_sid (rs ++ [j]) C' d p hpre hdj hpb
      · obtain ⟨m', hm', tl', hpp⟩ :=
          picksPath_readSteps Γ inner (fun T pre f c h => (hinner T pre f c h).1) k pre _ _ hpk
        exact absurd (path_head_eq (hdp.symm.trans hpp)) (hdisj m hm m' hm')
    · obtain ⟨m, hm, tl, hdp⟩ := due_path hd2
      rw [hpre] at hdp
      rcases List.mem_append.mp hpmem with hpb | hpk
      · obtain ⟨m', hm', tl', hpp⟩ :=
          picksPath_readSteps Γ inner (fun T pre f c h => (hinner T pre f c h).1) b pre _ _ hpb
        exact absurd (path_head_eq (hpp.symm.trans hdp)) (hdisj m' hm' m hm)
      · exact pickDueOk_readSteps Γ inner hinner k pre I hprob.2 hndk hdist.2 hstat.2
          E pre_sid rs _ d p hpre hd2 hpk
  | .parallel n bs k, pre, I, hprob, hnd, hdist, hstat, E, pre_sid, rs, C, d, p, hpre, hd, hpmem => by
    dsimp only [readSteps] at hprob hnd hdist hstat hd hpmem
    simp only [List.append_eq_nil_iff] at hprob
    obtain ⟨hpbs, hpk⟩ := hprob
    rw [stepNames_parOf] at hnd
    simp only [List.append_assoc, List.singleton_append, List.nodup_cons, List.nodup_append] at hnd
    obtain ⟨⟨_, hndbs⟩, hndk, hdisj'⟩ := hnd
    have hdisj := fun m hm => hdisj' m (List.mem_cons_of_mem n hm)
    rw [distinct_parOf] at hdist
    rw [stated_parOf] at hstat
    have hdistbs : ∀ c ∈ readAll Γ inner pre bs, Distinct c.body :=
      fun c hc => hdist.1 c.body (List.mem_map.mpr ⟨c, hc, rfl⟩)
    have hstatbs : ∀ c ∈ readAll Γ inner pre bs, Stated c.body I :=
      fun c hc => hstat.1 c.body (List.mem_map.mpr ⟨c, hc, rfl⟩)
    rcases due_parOf [n] pre_sid rs C ((readAll Γ inner pre bs).map (·.body))
        (readSteps Γ inner pre k).body hd with ⟨b, hb, hdb⟩ | ⟨C', hdk⟩
    · obtain ⟨c, hc, rfl⟩ := List.mem_map.mp hb
      obtain ⟨m, hm, tl, hdp⟩ := due_path hdb
      rw [hpre] at hdp
      have hm_in : m ∈ ((readAll Γ inner pre bs).map (·.body)).flatMap stepNames :=
        List.mem_flatMap.mpr ⟨c.body, List.mem_map.mpr ⟨c, hc, rfl⟩, hm⟩
      rcases List.mem_append.mp hpmem with hpbs_m | hpk_m
      · exact pickDueOk_readAll Γ inner hinner bs pre I hpbs hndbs hdistbs hstatbs
          c hc E pre_sid rs C d p hpre hdb hpbs_m
      · obtain ⟨m', hm', tl', hpp⟩ :=
          picksPath_readSteps Γ inner (fun T pre f c h => (hinner T pre f c h).1) k pre _ _ hpk_m
        exact absurd (path_head_eq (hdp.symm.trans hpp)) (hdisj m hm_in m' hm')
    · obtain ⟨m, hm, tl, hdp⟩ := due_path hdk
      rw [hpre] at hdp
      rcases List.mem_append.mp hpmem with hpbs_m | hpk_m
      · obtain ⟨c, hc, hpc⟩ := List.mem_flatMap.mp hpbs_m
        obtain ⟨m', hm', tl', hpp⟩ :=
          picksPath_readAll Γ inner (fun T pre f c h => (hinner T pre f c h).1) bs pre c hc _ _ hpc
        have hm'_in : m' ∈ ((readAll Γ inner pre bs).map (·.body)).flatMap stepNames :=
          List.mem_flatMap.mpr ⟨c.body, List.mem_map.mpr ⟨c, hc, rfl⟩, hm'⟩
        exact absurd (path_head_eq (hpp.symm.trans hdp)) (hdisj m' hm'_in m hm)
      · exact pickDueOk_readSteps Γ inner hinner k pre I hpk hndk hdist.2 hstat.2
          E pre_sid rs C' d p hpre hdk hpk_m
private theorem pickDueOk_readAll (Γ : Catalog)
    (inner : Name → List Name → Option (Flow × Core)) (hinner : InnerPickOk (V := V) inner) :
    ∀ (bs : Branches) (pre I : List Name),
      let cs := readAll Γ inner pre bs
      cs.flatMap (·.problems) = [] →
      ((cs.map (·.body)).flatMap stepNames).Nodup →
      (∀ c ∈ cs, Distinct c.body) →
      (∀ c ∈ cs, Stated c.body I) →
      ∀ c ∈ cs, ∀ (E : Ended V) (pre_sid : Sid) (rs : List Nat) (C : Board V) (d : Due V) (p : Pick),
        pre_sid.map (·.1) = pre →
        d ∈ (walk E c.body pre_sid rs C).due →
        (d.id.map (·.1), p) ∈ cs.flatMap (·.picks) →
        d.Ps ≠ [] ∧ d.handed ≠ []
  | .nil, _, _, _, _, _, _, _, hc, _, _, _, _, _, _, _, _, _ => by cases hc
  | .more b bs, pre, I, hprob, hnd, hdist, hstat, c, hcmem, E, pre_sid, rs, C, d, p, hpre, hd, hpmem => by
    dsimp only [readAll] at hprob hnd hdist hstat hcmem hpmem
    simp only [List.flatMap_cons, List.append_eq_nil_iff] at hprob
    simp only [List.map_cons, List.flatMap_cons, List.nodup_append] at hnd
    simp only [List.flatMap_cons] at hpmem
    obtain ⟨hpb, hpbs⟩ := hprob
    obtain ⟨hnd0, hnds, hdisj⟩ := hnd
    have hdist0 := hdist _ (List.mem_cons_self ..)
    have hdists : ∀ x ∈ readAll Γ inner pre bs, Distinct x.body :=
      fun x hx => hdist x (List.mem_cons_of_mem _ hx)
    have hstat0 := hstat _ (List.mem_cons_self ..)
    have hstats : ∀ x ∈ readAll Γ inner pre bs, Stated x.body I :=
      fun x hx => hstat x (List.mem_cons_of_mem _ hx)
    rcases List.mem_cons.mp hcmem with rfl | hc'
    · obtain ⟨m, hm, tl, hdp⟩ := due_path hd
      rw [hpre] at hdp
      rcases List.mem_append.mp hpmem with hp0 | hps
      · exact pickDueOk_readSteps Γ inner hinner b pre I hpb hnd0 hdist0 hstat0
          E pre_sid rs C d p hpre hd hp0
      · obtain ⟨c₁, hc₁, hpc₁⟩ := List.mem_flatMap.mp hps
        obtain ⟨m', hm', tl', hpp⟩ :=
          picksPath_readAll Γ inner (fun T pre f c h => (hinner T pre f c h).1) bs pre c₁ hc₁ _ _ hpc₁
        have hm'_in : m' ∈ ((readAll Γ inner pre bs).map (·.body)).flatMap stepNames :=
          List.mem_flatMap.mpr ⟨c₁.body, List.mem_map.mpr ⟨c₁, hc₁, rfl⟩, hm'⟩
        exact absurd (path_head_eq (hdp.symm.trans hpp)) (hdisj m hm m' hm'_in)
    · obtain ⟨m, hm, tl, hdp⟩ := due_path hd
      rw [hpre] at hdp
      have hm_in : m ∈ ((readAll Γ inner pre bs).map (·.body)).flatMap stepNames :=
        List.mem_flatMap.mpr ⟨c.body, List.mem_map.mpr ⟨c, hc', rfl⟩, hm⟩
      rcases List.mem_append.mp hpmem with hp0 | hps
      · obtain ⟨m', hm', tl', hpp⟩ :=
          picksPath_readSteps Γ inner (fun T pre f c h => (hinner T pre f c h).1) b pre _ _ hp0
        exact absurd (path_head_eq (hpp.symm.trans hdp)) (hdisj m' hm' m hm_in)
      · exact pickDueOk_readAll Γ inner hinner bs pre I hpbs hnds hdists hstats
          c hc' E pre_sid rs C d p hpre hd hps
end

private theorem innerPickOk_readFlow (Γ : Catalog) :
    ∀ (d : Nat) (inside : List Name), InnerPickOk (V := V) (readFlow Γ d inside)
  | 0, _, _, _, _, _, h => by simp [readFlow] at h
  | d + 1, inside, T, pre, f, c, h => by
    simp only [readFlow] at h
    cases hcnt : inside.contains T with
    | true => simp only [hcnt, ite_true] at h; cases h
    | false =>
      cases hfl : Γ.flow T with
      | none => simp [hcnt, hfl] at h
      | some f' =>
        simp only [hcnt, Bool.false_eq_true, ite_false, hfl, Option.map, Option.some.injEq,
          Prod.mk.injEq] at h
        obtain ⟨rfl, rfl⟩ := h
        have ih := innerPickOk_readFlow Γ d (T :: inside)
        exact ⟨picksPath_readSteps Γ _ (fun T pre f c h => (ih T pre f c h).1) f'.steps pre,
          fun hp hnd hdist hstat =>
            pickDueOk_readSteps Γ _ ih f'.steps pre f'.conditions hp hnd hdist hstat⟩

/-! ## What is proved -/

/-- The converse of `check_nil`: the check of what runs refuses nothing else. `Passes` does not say that nested
flows are `NestedOk`, which the check also asks. -/
theorem check_of_passes {R P I : List Name} {B : Body} (h : Passes R P I B) (hn : NestedOk B) :
    check R P I B = [] := by
  have hrep : repeated [] (stepNames B) = [] :=
    repeated_of_nodup (stepNames B) [] h.names (fun _ _ hc => by cases hc)
  have hbp : bodyProbs B I R = [] :=
    bodyProbs_of_passes B I R h.fed h.sound h.distinct h.stated hn
  simp only [check, List.append_eq_nil_iff, List.map_eq_nil_iff, report_nil, reportIf_nil,
    missing_nil]
  exact ⟨⟨⟨⟨hrep, hbp⟩, isEmpty_false_of_ne_nil h.provides⟩, h.exports⟩, h.uses⟩

/-- **The rules and the program agree.** -/
theorem valid_iff {Γ : Catalog} {f : Flow} : FlowOk Γ f ↔ accepts Γ f = [] := by
  constructor
  · intro h
    simp only [accepts, List.append_eq_nil_iff, read]
    exact flowOk_accepts h Γ.flows.length [] [] ⟨by simp, by simp, fun _ hc => (by cases hc)⟩
  · intro h
    simp only [accepts, List.append_eq_nil_iff, read] at h
    exact flowOk_of_innerOk (innerOk_readFlow Γ Γ.flows.length []) h.1 h.2

/-- **A valid flow never waits for slick.** After slick has settled, every integrator of its own that is due has
ended or is held. -/
theorem integrated [DecidableEq V] {Γ : Catalog} {f : Flow} (h : FlowOk Γ f) {C : Board V} {σ : State V}
    (i : Inv (read Γ f).body C σ) {d : Due V}
    (hd : d ∈ (walk (settle (read Γ f).pick (read Γ f).body C σ).ended (read Γ f).body [] [] C).due)
    (hp : (read Γ f).pick d.id ≠ none) :
    (settle (read Γ f).pick (read Γ f).body C σ).held d.id = true := by
  have hacc : accepts Γ f = [] := valid_iff.mp h
  simp only [accepts, List.append_eq_nil_iff] at hacc
  obtain ⟨hprob, hchk⟩ := hacc
  have hpass : Passes f.requires f.provides f.conditions (read Γ f).body := check_nil hchk
  have hu : (ids (sites (read Γ f).body [] [])).Nodup :=
    ids_nodup _ [] [] hpass.names hpass.distinct
  have hmem : ∃ p, (d.id.map (·.1), p) ∈ (read Γ f).picks := by
    cases hlk : (read Γ f).picks.lookup (d.id.map (·.1)) with
    | none => exact absurd hlk hp
    | some p => exact ⟨p, lookup_mem hlk⟩
  obtain ⟨p, hpmem⟩ := hmem
  have hok : PickDueOk (V := V) [] (read Γ f) :=
    pickDueOk_readSteps Γ (readFlow Γ Γ.flows.length [])
      (innerPickOk_readFlow Γ Γ.flows.length [])
      f.steps [] f.conditions hprob hpass.names hpass.distinct hpass.stated
  obtain ⟨hPs, hhand⟩ := hok _ [] [] C d p rfl hd hpmem
  exact settle_all hu i hd hp hPs hhand

end Slick
