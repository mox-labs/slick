import Coordination.Quiet
/-!
# Work gets through a chain of flows, or a step is why
-/
set_option autoImplicit false
namespace Slick
variable {V : Type}

/-- Flows in a row, after the names `seen`, the last of them written by `prev`: each requires some of what was
seen, in that order, the latest among them, and provides the next name. -/
def Chain (K : List Live) : Name → List Name → List (Nat × Name) → Prop
  | _, _, [] => True
  | prev, seen, (i, t) :: rest =>
    ∃ u, K[i]? = some u ∧ u.name ≠ prev ∧ check u.R u.P u.index u.body = [] ∧
      u.R.Sublist seen ∧ u.R.getLast? = seen.getLast? ∧ t ∈ u.P ∧ t ∉ seen ∧
      Chain K u.name (seen ++ [t]) rest

private theorem back_le {L : Log V} {m a : Nat} (h : Back L m a) : a ≤ m := by
  induction h with
  | self _ => exact Nat.le_refl _
  | step _ _ hm _ ih => omega

private theorem back_trans {L : Log V} {a b c : Nat} (hab : Back L a b) (hbc : Back L b c) :
    Back L a c :=
  match hab with
  | .self _ => hbc
  | .step he hk hm hb => .step he hk hm (back_trans hb hbc)

private theorem named_iff {L : Log V} {r : Name} {m : Nat} :
    named L r m = true ↔ ∃ e, L[m]? = some e ∧ e.name = r := by
  unfold named
  cases L[m]? with
  | none =>
    constructor
    · intro h; simp at h
    · rintro ⟨_, h, _⟩; cases h
  | some e =>
    constructor
    · intro h; exact ⟨e, rfl, by simpa using h⟩
    · rintro ⟨_, h, hn⟩; cases h; simp [hn]

private theorem named_eq {L : Log V} {r s : Name} {m : Nat}
    (hr : named L r m = true) (hs : named L s m = true) : r = s := by
  obtain ⟨e₁, h1, rfl⟩ := named_iff.mp hr
  obtain ⟨e₂, h2, rfl⟩ := named_iff.mp hs
  rw [h1] at h2
  cases h2
  rfl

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

private theorem getElem?_some_of_lt {α : Type} : ∀ {l : List α} {i : Nat},
    i < l.length → ∃ x, l[i]? = some x
  | [], _, h => by simp at h
  | x :: _, 0, _ => ⟨x, by simp⟩
  | _ :: l, i + 1, h => by
    obtain ⟨x, hx⟩ := getElem?_some_of_lt (l := l) (i := i) (by simp at h; omega)
    exact ⟨x, by simpa using hx⟩

private theorem exists_getElem?_of_mem {α : Type} : ∀ {l : List α} {x : α},
    x ∈ l → ∃ i : Nat, l[i]? = some x
  | [], _, h => by simp at h
  | a :: l, x, h => by
    rcases List.mem_cons.mp h with rfl | h
    · exact ⟨0, by simp⟩
    · obtain ⟨i, hi⟩ := exists_getElem?_of_mem h
      exact ⟨i + 1, by simpa using hi⟩

private theorem lt_of_getElem?_some {α : Type} {l : List α} {i : Nat} {x : α}
    (h : l[i]? = some x) : i < l.length :=
  (List.getElem?_eq_some_iff.mp h).1

private theorem getLast?_eq_getElem? {α : Type} : ∀ {l : List α},
    l ≠ [] → l.getLast? = l[l.length - 1]?
  | [], h => absurd rfl h
  | [_], _ => by simp
  | x :: y :: l, _ => by
    have ih := getLast?_eq_getElem? (l := y :: l) (fun h => by cases h)
    have hlen : (x :: y :: l).length - 1 = (y :: l).length - 1 + 1 := by simp
    rw [hlen]
    simpa using ih

private theorem getLast?_some_of_ne_nil {α : Type} {l : List α} (h : l ≠ []) :
    ∃ x, l.getLast? = some x := by
  rw [getLast?_eq_getElem? h]
  exact getElem?_some_of_lt (by cases l with | nil => exact absurd rfl h | cons _ _ => simp)

private theorem getLast?_append_singleton {α : Type} (l : List α) (x : α) :
    (l ++ [x]).getLast? = some x := by
  induction l with
  | nil => simp
  | cons a l ih =>
    cases l with
    | nil => simp
    | cons b l => simpa using ih

private theorem last_name_cons (i : Nat) (t r : Name) (rest : List (Nat × Name)) :
    ((((i, t) :: rest).getLast?.map (·.2)).getD r) = ((rest.getLast?.map (·.2)).getD t) := by
  cases rest with
  | nil => simp
  | cons x xs =>
    have h : ((i, t) :: x :: xs).getLast? = (x :: xs).getLast? := by simp
    obtain ⟨p, hp⟩ := getLast?_some_of_ne_nil (l := x :: xs) (fun hc => by cases hc)
    rw [h, hp]
    simp

private theorem nodup_append_singleton {α : Type} : ∀ {l : List α} {x : α},
    l.Nodup → x ∉ l → (l ++ [x]).Nodup
  | [], _, _, _ => by simp
  | a :: l, x, hnd, hx => by
    simp only [List.nodup_cons] at hnd
    have hax : a ≠ x := fun h => hx (h ▸ List.mem_cons_self ..)
    have hxl : x ∉ l := fun h => hx (List.mem_cons_of_mem _ h)
    have ih := nodup_append_singleton hnd.2 hxl
    change (a :: (l ++ [x])).Nodup
    rw [List.nodup_cons]
    refine ⟨fun hm => ?_, ih⟩
    rcases List.mem_append.mp hm with hm | hm
    · exact hnd.1 hm
    · simp only [List.mem_singleton] at hm
      exact hax hm

private theorem getElem?_append_singleton_cases {α : Type} {l : List α} {x y : α} {k : Nat}
    (h : (l ++ [x])[k]? = some y) :
    (k < l.length ∧ l[k]? = some y) ∨ (k = l.length ∧ y = x) := by
  by_cases hk : k < l.length
  · rw [List.getElem?_append_left hk] at h
    exact Or.inl ⟨hk, h⟩
  · rw [List.getElem?_append_right (by omega)] at h
    cases hd : k - l.length with
    | zero =>
      rw [hd] at h
      simp at h
      exact Or.inr ⟨by omega, h.symm⟩
    | succ _ =>
      rw [hd] at h
      simp at h

private theorem sublist_pick {α β : Type} {R seen : List α} (hsub : R.Sublist seen) :
    ∀ {ms : List β}, ms.length = seen.length →
      ∃ (g : List β) (idx : Nat → Nat),
        g.length = R.length ∧
        (∀ i j : Nat, i < j → idx i < idx j) ∧
        (∀ (i : Nat) (r : α), R[i]? = some r → seen[idx i]? = some r) ∧
        (∀ (i : Nat) (a : β), g[i]? = some a → ms[idx i]? = some a) := by
  induction hsub with
  | slnil =>
    intro ms hlen
    cases ms with
    | nil =>
      exact ⟨[], fun i => i, rfl, fun _ _ h => h,
        fun (i : Nat) _ hr => (by simp at hr),
        fun (i : Nat) _ ha => (by simp at ha)⟩
    | cons _ _ => simp at hlen
  | cons _ _ ih =>
    intro ms hlen
    cases ms with
    | nil => simp at hlen
    | cons _ _ =>
      obtain ⟨g, idx, hlg, hmono, hR, hg⟩ := ih (by simp at hlen; omega)
      refine ⟨g, fun i => idx i + 1, hlg, ?_, ?_, ?_⟩
      · intro i j hij
        have := hmono i j hij
        exact Nat.add_lt_add_right this 1
      · intro i r hr
        simpa using hR i r hr
      · intro i a ha
        simpa using hg i a ha
  | cons_cons _ _ ih =>
    intro ms hlen
    cases ms with
    | nil => simp at hlen
    | cons m _ =>
      obtain ⟨g, idx, hlg, hmono, hR, hg⟩ := ih (by simp at hlen; omega)
      refine ⟨m :: g, fun i => match i with | 0 => 0 | k + 1 => idx k + 1, by simp [hlg], ?_, ?_, ?_⟩
      · intro i j hij
        cases i with
        | zero =>
          cases j with
          | zero => omega
          | succ _ => dsimp only; omega
        | succ i =>
          cases j with
          | zero => omega
          | succ j =>
            dsimp only
            have := hmono i j (by omega)
            omega
      · intro i r hr
        cases i with
        | zero =>
          dsimp only
          simp at hr ⊢
          exact hr
        | succ i =>
          dsimp only
          simpa using hR i r (by simpa using hr)
      · intro i a ha
        cases i with
        | zero =>
          dsimp only
          simp at ha ⊢
          exact ha
        | succ i =>
          dsimp only
          simpa using hg i a (by simpa using ha)

private structure Trail (L : Log V) (m₀ : Nat) (prev : Name) (seen : List Name) (ms : List Nat) : Prop where
  nd : seen.Nodup
  ne : seen ≠ []
  len : ms.length = seen.length
  head : ms[0]? = some m₀
  named : ∀ (k : Nat) (r : Name) (m : Nat), seen[k]? = some r → ms[k]? = some m → named L r m = true
  last_author : ∀ (m : Nat) (e : Entry V), ms.getLast? = some m → L[m]? = some e → e.author = prev
  lt : ∀ (k l : Nat) (a b : Nat), k < l → ms[k]? = some a → ms[l]? = some b → a < b
  back : ∀ (k l : Nat) (a b : Nat), k ≤ l → ms[k]? = some a → ms[l]? = some b → Back L b a
  past : ∀ (k a b x : Nat), ms[k]? = some a → ms[k + 1]? = some b → Back L b x → x = b ∨ Back L a x

private theorem Trail.ms_ne {L : Log V} {m₀ : Nat} {prev : Name} {seen : List Name} {ms : List Nat}
    (tr : Trail L m₀ prev seen ms) : ms ≠ [] := by
  intro hnil
  have hlen := tr.len
  rw [hnil] at hlen
  cases h : seen with
  | nil => exact tr.ne h
  | cons _ _ => rw [h] at hlen; simp at hlen

private theorem Trail.start {L : Log V} {m₀ : Nat} {e₀ : Entry V} (hm₀ : L[m₀]? = some e₀) :
    Trail L m₀ e₀.author [e₀.name] [m₀] where
  nd := by simp
  ne := by simp
  len := rfl
  head := by simp
  named := fun (k : Nat) r m hr hm => by
    cases k with
    | zero =>
      simp at hr hm
      rw [← hr, ← hm]
      exact named_iff.mpr ⟨e₀, hm₀, rfl⟩
    | succ _ => simp at hr
  last_author := fun m e hm he => by
    simp at hm
    rw [← hm] at he
    rw [hm₀] at he
    cases he
    rfl
  lt := fun (k l : Nat) _ _ hkl _ hl => by
    cases l with
    | zero => omega
    | succ _ => simp at hl
  back := fun (k l : Nat) a b hkl ha hb => by
    cases l with
    | zero =>
      cases k with
      | zero =>
        simp at ha hb
        rw [← ha, ← hb]
        exact .self hm₀
      | succ _ => omega
    | succ _ => simp at hb
  past := fun (k : Nat) _ _ _ _ hb _ => by simp at hb

private theorem Trail.past_down {L : Log V} {m₀ : Nat} {prev : Name} {seen : List Name} {ms : List Nat}
    (tr : Trail L m₀ prev seen ms) :
    ∀ (l k a b x : Nat), k ≤ l → ms[k]? = some a → ms[l]? = some b → Back L b x →
      (∃ t : Nat, k < t ∧ t ≤ l ∧ ms[t]? = some x) ∨ Back L a x := by
  intro l
  induction l with
  | zero =>
    intro k a b x hkl ha hb hbx
    have hk0 : k = 0 := by omega
    rw [hk0] at ha
    rw [ha] at hb
    cases hb
    exact Or.inr hbx
  | succ l ih =>
    intro k a b x hkl ha hb hbx
    by_cases e : k = l + 1
    · rw [e] at ha
      rw [ha] at hb
      cases hb
      exact Or.inr hbx
    · have hllt : l < ms.length := by have := lt_of_getElem?_some hb; omega
      obtain ⟨c, hc⟩ := getElem?_some_of_lt hllt
      rcases tr.past l c b x hc hb hbx with rfl | hcx
      · exact Or.inl ⟨l + 1, by omega, Nat.le_refl _, hb⟩
      · rcases ih k a c x (by omega) ha hc hcx with ⟨t, hkt, htl, ht⟩ | hax
        · exact Or.inl ⟨t, hkt, by omega, ht⟩
        · exact Or.inr hax

private theorem Trail.latest {L : Log V} {m₀ : Nat} {prev : Name} {seen : List Name} {ms : List Nat}
    (tr : Trail L m₀ prev seen ms) {k l : Nat} {r : Name} {a b : Nat}
    (hkl : k ≤ l) (hr : seen[k]? = some r) (ha : ms[k]? = some a) (hb : ms[l]? = some b) :
    Latest L b r a := by
  refine ⟨tr.back k l a b hkl ha hb, tr.named k r a hr ha, fun x hbx hnx hxa => ?_⟩
  rcases tr.past_down l k a b x hkl ha hb hbx with ⟨t, hkt, _, ht⟩ | hax
  · have htlt : t < seen.length := by have := lt_of_getElem?_some ht; have := tr.len; omega
    obtain ⟨rt, hrt⟩ := getElem?_some_of_lt htlt
    have hreq : r = rt := named_eq hnx (tr.named t rt x hrt ht)
    rw [← hreq] at hrt
    have heq : k = t := nodup_getElem?_inj tr.nd hr hrt
    omega
  · have h1 : x ≤ a := back_le hax
    have h2 : a ≤ x := back_le hxa
    omega

private theorem Trail.extend {L : Log V} {m₀ : Nat} {prev : Name} {seen : List Name} {ms : List Nat}
    (tr : Trail L m₀ prev seen ms) {t author : Name} {m_new : Nat} {e_new : Entry V}
    (htn : t ∉ seen) (hm_new : L[m_new]? = some e_new) (hauth : e_new.author = author)
    (hname : e_new.name = t) (hearlier : ∀ a ∈ e_new.about, a < m_new)
    (hsub_about : ∀ a ∈ e_new.about, a ∈ ms)
    (hlast_about : ∀ m, ms.getLast? = some m → m ∈ e_new.about) :
    Trail L m₀ author (seen ++ [t]) (ms ++ [m_new]) := by
  have hms_ne : ms ≠ [] := tr.ms_ne
  obtain ⟨m_last, hm_last⟩ := getLast?_some_of_ne_nil hms_ne
  have hm_last_idx : ms[ms.length - 1]? = some m_last := by
    rw [← getLast?_eq_getElem? hms_ne]; exact hm_last
  have hlast_in : m_last ∈ e_new.about := hlast_about m_last hm_last
  have hlast_lt : m_last < m_new := hearlier m_last hlast_in
  refine ⟨nodup_append_singleton tr.nd htn, by simp, by simp [tr.len], ?_, ?_, ?_, ?_, ?_, ?_⟩
  · have h0 : 0 < ms.length := by
      cases ms with | nil => exact absurd rfl hms_ne | cons _ _ => simp
    rw [List.getElem?_append_left h0]
    exact tr.head
  · intro k r m hr hm
    rcases getElem?_append_singleton_cases hr with ⟨hk1, hr'⟩ | ⟨hk1, rfl⟩
    · rcases getElem?_append_singleton_cases hm with ⟨_, hm'⟩ | ⟨hk2, _⟩
      · exact tr.named k r m hr' hm'
      · have := tr.len; omega
    · rcases getElem?_append_singleton_cases hm with ⟨hk2, _⟩ | ⟨_, rfl⟩
      · have := tr.len; omega
      · exact named_iff.mpr ⟨e_new, hm_new, hname⟩
  · intro m e hm he
    rw [getLast?_append_singleton] at hm
    cases hm
    rw [hm_new] at he
    cases he
    exact hauth
  · intro k l a b hkl ha hb
    rcases getElem?_append_singleton_cases hb with ⟨hl, hb'⟩ | ⟨hl, rfl⟩
    · have hk : k < ms.length := by omega
      rw [List.getElem?_append_left hk] at ha
      exact tr.lt k l a b hkl ha hb'
    · have hk : k < ms.length := by omega
      rw [List.getElem?_append_left hk] at ha
      by_cases ek : k = ms.length - 1
      · rw [ek, hm_last_idx] at ha; cases ha; exact hlast_lt
      · have := tr.lt k (ms.length - 1) a m_last (by omega) ha hm_last_idx
        omega
  · intro k l a b hkl ha hb
    rcases getElem?_append_singleton_cases hb with ⟨hl, hb'⟩ | ⟨hl, rfl⟩
    · have hk : k < ms.length := by omega
      rw [List.getElem?_append_left hk] at ha
      exact tr.back k l a b hkl ha hb'
    · rcases getElem?_append_singleton_cases ha with ⟨hk, ha'⟩ | ⟨_, rfl⟩
      · have hbl : Back L m_last a := tr.back k (ms.length - 1) a m_last (by omega) ha' hm_last_idx
        exact .step hm_new hlast_in hlast_lt hbl
      · exact .self hm_new
  · intro k a b x ha hb hbx
    rcases getElem?_append_singleton_cases hb with ⟨hl, hb'⟩ | ⟨hl, rfl⟩
    · have hk : k < ms.length := by omega
      rw [List.getElem?_append_left hk] at ha
      exact tr.past k a b x ha hb' hbx
    · have hk : k = ms.length - 1 := by omega
      have hklt : k < ms.length := by omega
      rw [List.getElem?_append_left hklt, hk, hm_last_idx] at ha
      cases ha
      cases hbx with
      | self _ => exact Or.inl rfl
      | step he hq _ hqx =>
        rw [hm_new] at he; cases he
        obtain ⟨r, hr⟩ := exists_getElem?_of_mem (hsub_about _ hq)
        have hrle : r ≤ ms.length - 1 := by have := lt_of_getElem?_some hr; omega
        exact Or.inr (back_trans (tr.back r (ms.length - 1) _ m_last hrle hr hm_last_idx) hqx)

private theorem chain_go {K : List Live} (hK : Named K) {w : World V} (h : Reach K w) (hs : Still K w)
    {m₀ : Nat} {hops : List (Nat × Name)} :
    ∀ {prev : Name} {seen : List Name} {ms : List Nat} {r_last : Name},
      Trail w.log m₀ prev seen ms →
      seen.getLast? = some r_last →
      Chain K prev seen hops →
      (∃ m, named w.log ((hops.getLast?.map (·.2)).getD r_last) m = true ∧ Back w.log m m₀) ∨
      ∃ i t u g p, (i, t) ∈ hops ∧ K[i]? = some u ∧ w.pass i g = some p ∧ (∀ a ∈ g, Back w.log a m₀) ∧
        ((∃ s, p.run.held s = true) ∨ ∃ σ ∈ sites u.body [] [], ∃ a, p.run.ended σ.id = some a ∧
          (a.skipped ∨ ∃ x ∈ σ.Pc, x ∉ a.data)) := by
  induction hops with
  | nil =>
    intro prev seen ms r_last tr hr_last _
    have hms_ne : ms ≠ [] := tr.ms_ne
    obtain ⟨m_last, hm_last⟩ := getLast?_some_of_ne_nil hms_ne
    have hs_idx : seen[seen.length - 1]? = some r_last := by
      rw [← getLast?_eq_getElem? tr.ne]; exact hr_last
    have hm_idx : ms[seen.length - 1]? = some m_last := by
      rw [← tr.len, ← getLast?_eq_getElem? hms_ne]; exact hm_last
    refine Or.inl ⟨m_last, tr.named (seen.length - 1) r_last m_last hs_idx hm_idx, ?_⟩
    exact tr.back 0 (seen.length - 1) m₀ m_last (Nat.zero_le _) tr.head hm_idx
  | cons hop rest ih =>
    rcases hop with ⟨i, t⟩
    intro prev seen ms r_last tr hr_last hc
    obtain ⟨u, hu, hne, hchk, hsub, hlast, htP, htn, hrest⟩ := hc
    obtain ⟨g, idx, hlg, hmono, hidx_R, hidx_g⟩ := sublist_pick hsub tr.len
    have huR_last : u.R.getLast? = some r_last := by rw [hlast, hr_last]
    have huR_ne : u.R ≠ [] := by
      intro hnil; rw [hnil] at huR_last; simp at huR_last
    have hg_ne : g ≠ [] := by
      intro hnil; rw [hnil] at hlg
      cases h' : u.R with
      | nil => exact huR_ne h'
      | cons _ _ => rw [h'] at hlg; simp at hlg
    have hms_ne : ms ≠ [] := tr.ms_ne
    have hidx_mono_le : ∀ p q : Nat, p ≤ q → idx p ≤ idx q := by
      intro p q hpq
      by_cases e : p = q
      · subst e; exact Nat.le_refl _
      · have := hmono p q (by omega); omega
    have hru_last : u.R[u.R.length - 1]? = some r_last := by
      rw [← getLast?_eq_getElem? huR_ne]; exact huR_last
    have hlast_idx : idx (u.R.length - 1) = seen.length - 1 := by
      have h2 : seen[idx (u.R.length - 1)]? = some r_last := hidx_R (u.R.length - 1) r_last hru_last
      have h3 : seen[seen.length - 1]? = some r_last := by
        rw [← getLast?_eq_getElem? tr.ne]; exact hr_last
      exact nodup_getElem?_inj tr.nd h2 h3
    have hg_last : g.getLast? = ms.getLast? := by
      obtain ⟨g_last, hg_l⟩ := getLast?_some_of_ne_nil hg_ne
      obtain ⟨m_last, hm_l⟩ := getLast?_some_of_ne_nil hms_ne
      have h1 : g[u.R.length - 1]? = some g_last := by
        rw [← hlg, ← getLast?_eq_getElem? hg_ne]; exact hg_l
      have h2 : ms[seen.length - 1]? = some g_last := by
        rw [← hlast_idx]; exact hidx_g (u.R.length - 1) g_last h1
      have h3 : ms[seen.length - 1]? = some m_last := by
        rw [← tr.len, ← getLast?_eq_getElem? hms_ne]; exact hm_l
      rw [h2] at h3; cases h3
      rw [hg_l, hm_l]
    have hg_work : g ∈ work u w.log := by
      refine picked_up huR_ne hlg ?_ ?_ ?_ ?_ ?_
      · intro p r a hr ha
        exact tr.named (idx p) r a (hidx_R p r hr) (hidx_g p a ha)
      · intro r a m hr ha hm
        obtain ⟨q, hq⟩ := exists_getElem?_of_mem hm
        exact tr.latest (hidx_mono_le 0 q (Nat.zero_le _))
          (hidx_R 0 r hr) (hidx_g 0 a ha) (hidx_g q m hq)
      · intro p q r a m _ hpq hr ha hm _
        exact tr.latest (hidx_mono_le p q (by omega))
          (hidx_R p r hr) (hidx_g p a ha) (hidx_g q m hm)
      · intro p q s a m _ hpq _ ha hm hno _
        exact absurd (tr.back (idx p) (idx q) a m (hidx_mono_le p q (by omega))
          (hidx_g p a ha) (hidx_g q m hm)) hno
      · intro m hm hmax
        obtain ⟨g_last, hg_l⟩ := getLast?_some_of_ne_nil hg_ne
        have hgl_idx : g[g.length - 1]? = some g_last := by
          rw [← getLast?_eq_getElem? hg_ne]; exact hg_l
        have hle1 : g_last ≤ m := hmax g_last (List.mem_of_getElem? hgl_idx)
        obtain ⟨q, hq⟩ := exists_getElem?_of_mem hm
        have hqle : q ≤ g.length - 1 := by have := lt_of_getElem?_some hq; omega
        have hle2 : m ≤ g_last := by
          by_cases e : q = g.length - 1
          · rw [e, hgl_idx] at hq; cases hq; exact Nat.le_refl _
          · have hlt := tr.lt (idx q) (idx (g.length - 1)) m g_last (hmono q (g.length - 1) (by omega))
              (hidx_g q m hq) (hidx_g (g.length - 1) g_last hgl_idx)
            omega
        have heq : m = g_last := by omega
        rw [heq]
        have hml : ms.getLast? = some g_last := by rw [← hg_last]; exact hg_l
        have hnamed_gl : named w.log r_last g_last = true :=
          tr.named (idx (u.R.length - 1)) r_last g_last (hidx_R (u.R.length - 1) r_last hru_last)
            (hidx_g (u.R.length - 1) g_last (by rw [← hlg]; exact hgl_idx))
        obtain ⟨e, he, _⟩ := named_iff.mp hnamed_gl
        have hauth : e.author = prev := tr.last_author g_last e hml he
        exact ⟨e, he, fun hc' => hne (hc'.symm.trans hauth)⟩
    have hg_back : ∀ a ∈ g, Back w.log a m₀ := by
      intro a ha
      obtain ⟨q, hq⟩ := exists_getElem?_of_mem ha
      exact tr.back 0 (idx q) m₀ a (Nat.zero_le _) tr.head (hidx_g q a hq)
    obtain ⟨p, hp, hst⟩ := answered hK h hs hu hg_work
    rcases hst with hheld | hfin
    · exact Or.inr ⟨i, t, u, g, p, List.mem_cons_self .., hu, hp, hg_back, Or.inl hheld⟩
    · rcases provides_or_why hK h hu hp hfin hchk with hprov | hwhy
      · obtain ⟨e_new, he_mem, hauth, hname, habout⟩ := hprov t htP
        obtain ⟨m_new, hm_new⟩ := exists_getElem?_of_mem he_mem
        have hholds := holds hK h
        have tr' : Trail w.log m₀ u.name (seen ++ [t]) (ms ++ [m_new]) :=
          tr.extend htn hm_new hauth hname
            (hholds.earlier m_new e_new hm_new)
            (fun a ha => by
              rw [habout] at ha
              obtain ⟨q, hq⟩ := exists_getElem?_of_mem ha
              exact List.mem_of_getElem? (hidx_g q a hq))
            (fun m hm => by
              rw [habout]
              rw [← hg_last] at hm
              have hgm : g[g.length - 1]? = some m := by
                rw [← getLast?_eq_getElem? hg_ne]; exact hm
              exact List.mem_of_getElem? hgm)
        have hr_last' : (seen ++ [t]).getLast? = some t := getLast?_append_singleton seen t
        rcases ih tr' hr_last' hrest with ⟨m, hnm, hbm⟩ | ⟨j, t', v, g', p', hmem, hv, hp', hgb, hwhy'⟩
        · rw [last_name_cons i t r_last rest]
          exact Or.inl ⟨m, hnm, hbm⟩
        · exact Or.inr ⟨j, t', v, g', p', List.mem_cons_of_mem _ hmem, hv, hp', hgb, hwhy'⟩
      · exact Or.inr ⟨i, t, u, g, p, List.mem_cons_self .., hu, hp, hg_back, Or.inr hwhy⟩

/-- **Work gets through.** Something is on the channel, a row of flows can take it on, and slick can do
nothing more by itself. Then the last name of the row is on the channel, going back to it; or some pass of
the row, given what goes back to it, has a step out with somebody, or had one skipped or leave out data it
declares. -/
theorem chain_delivers {K : List Live} (hK : Named K) {w : World V} (h : Reach K w) (hs : Still K w)
    {m₀ : Nat} {e₀ : Entry V} (hm₀ : w.log[m₀]? = some e₀) {hops : List (Nat × Name)}
    (hc : Chain K e₀.author [e₀.name] hops) :
    (∃ m, named w.log ((hops.getLast?.map (·.2)).getD e₀.name) m = true ∧ Back w.log m m₀) ∨
    ∃ i t u g p, (i, t) ∈ hops ∧ K[i]? = some u ∧ w.pass i g = some p ∧ (∀ a ∈ g, Back w.log a m₀) ∧
      ((∃ s, p.run.held s = true) ∨ ∃ σ ∈ sites u.body [] [], ∃ a, p.run.ended σ.id = some a ∧
        (a.skipped ∨ ∃ x ∈ σ.Pc, x ∉ a.data)) :=
  chain_go hK h hs (Trail.start hm₀) (by simp) hc

/-- **What people post is picked up.** A row of entries, each about the one before it and about nothing later than
that, of the names a flow requires in order, the last not the flow's own, is work for it. -/
theorem row_picked_up {u : Live} {L : Log V} {g : List Nat} (hR : u.R ≠ []) (hd : u.R.Nodup)
    (hl : g.length = u.R.length)
    (hn : ∀ (i : Nat) (r : Name) (a : Nat), u.R[i]? = some r → g[i]? = some a → named L r a = true)
    (row : ∀ (i a b : Nat) (e : Entry V), g[i]? = some a → g[i + 1]? = some b → L[b]? = some e →
      a < b ∧ a ∈ e.about ∧ ∀ k ∈ e.about, k ∈ g ∧ k ≤ a)
    (new : ∀ (b : Nat) (e : Entry V), g.getLast? = some b → L[b]? = some e → e.author ≠ u.name) :
    g ∈ work u L := by
  have g_entry : ∀ (i a : Nat), g[i]? = some a → ∃ e, L[a]? = some e := by
    intro i a ha
    have hilt : i < u.R.length := by have := lt_of_getElem?_some ha; omega
    obtain ⟨r, hr⟩ := getElem?_some_of_lt hilt
    obtain ⟨e, he, _⟩ := named_iff.mp (hn i r a hr ha)
    exact ⟨e, he⟩
  have adj : ∀ (i a b : Nat), g[i]? = some a → g[i + 1]? = some b →
      a < b ∧ Back L b a ∧ ∀ (e : Entry V), L[b]? = some e → ∀ k ∈ e.about, k ∈ g ∧ k ≤ a := by
    intro i a b ha hb
    obtain ⟨e, he⟩ := g_entry (i + 1) b hb
    obtain ⟨hlt, hmem, hsub⟩ := row i a b e ha hb he
    obtain ⟨ea, hea⟩ := g_entry i a ha
    refine ⟨hlt, .step he hmem hlt (.self hea), fun e' he' => ?_⟩
    rw [he] at he'; cases he'
    exact hsub
  have mono : ∀ (j i a b : Nat), i < j → g[i]? = some a → g[j]? = some b → a < b ∧ Back L b a := by
    intro j
    induction j with
    | zero => intro i _ _ hij _ _; omega
    | succ j ih =>
      intro i a b hij ha hb
      have hjlt : j < g.length := by have := lt_of_getElem?_some hb; omega
      obtain ⟨c, hc⟩ := getElem?_some_of_lt hjlt
      obtain ⟨hcb, hback_bc, _⟩ := adj j c b hc hb
      by_cases eij : i = j
      · rw [eij] at ha
        rw [ha] at hc; cases hc
        exact ⟨hcb, hback_bc⟩
      · obtain ⟨hac, hback_ca⟩ := ih i a c (by omega) ha hc
        exact ⟨by omega, back_trans hback_bc hback_ca⟩
  have mono_le : ∀ (i j a b : Nat), i ≤ j → g[i]? = some a → g[j]? = some b → a ≤ b ∧ Back L b a := by
    intro i j a b hij ha hb
    by_cases eij : i = j
    · rw [eij] at ha
      rw [ha] at hb; cases hb
      obtain ⟨ea, hea⟩ := g_entry j a ha
      exact ⟨Nat.le_refl _, .self hea⟩
    · obtain ⟨hlt, hbk⟩ := mono j i a b (by omega) ha hb
      exact ⟨by omega, hbk⟩
  have past_cases : ∀ (j : Nat) (m m₀ b : Nat),
      g[0]? = some m₀ → g[j]? = some m → Back L m b →
      (∃ t : Nat, t ≤ j ∧ g[t]? = some b) ∨ Back L m₀ b := by
    intro j
    induction j using Nat.strongRecOn with
    | _ j ih =>
      intro m m₀ b hm₀ hm hbk
      cases j with
      | zero =>
        rw [hm₀] at hm; cases hm
        exact Or.inr hbk
      | succ j =>
        cases hbk with
        | self _ => exact Or.inl ⟨j + 1, Nat.le_refl _, hm⟩
        | step he hk _ hb' =>
          have hjlt : j < g.length := by have := lt_of_getElem?_some hm; omega
          obtain ⟨a, ha⟩ := getElem?_some_of_lt hjlt
          obtain ⟨_, _, hsub⟩ := adj j a m ha hm
          obtain ⟨hkg, hka⟩ := hsub _ he _ hk
          obtain ⟨r, hr⟩ := exists_getElem?_of_mem hkg
          have hrj : r ≤ j := by
            by_cases hgt : j < r
            · obtain ⟨halt, _⟩ := mono r j a _ hgt ha hr
              omega
            · omega
          rcases ih r (by omega) _ m₀ b hm₀ hr hb' with ⟨t, htr, ht⟩ | h0
          · exact Or.inl ⟨t, by omega, ht⟩
          · exact Or.inr h0
  have hne_g : g ≠ [] := by
    intro hnil
    rw [hnil] at hl
    cases hRu : u.R with
    | nil => exact hR hRu
    | cons _ _ => rw [hRu] at hl; simp at hl
  obtain ⟨m₀, hm₀⟩ := getElem?_some_of_lt (l := g) (i := 0) (by
    cases g with | nil => exact absurd rfl hne_g | cons _ _ => simp)
  have latest_ij : ∀ (i j : Nat) (r : Name) (a m : Nat), i ≤ j →
      u.R[i]? = some r → g[i]? = some a → g[j]? = some m → Latest L m r a := by
    intro i j r a m hij hr ha hm
    refine ⟨(mono_le i j a m hij ha hm).2, hn i r a hr ha, fun b hmb hnb hba => ?_⟩
    rcases past_cases j m m₀ b hm₀ hm hmb with ⟨t, _, ht⟩ | h0
    · have htlt : t < u.R.length := by have := lt_of_getElem?_some ht; omega
      obtain ⟨rt, hrt⟩ := getElem?_some_of_lt htlt
      have hreq : r = rt := named_eq hnb (hn t rt b hrt ht)
      rw [← hreq] at hrt
      have heq : i = t := nodup_getElem?_inj hd hr hrt
      rw [heq] at ha
      rw [ha] at ht
      cases ht
      rfl
    · have hle1 : b ≤ m₀ := back_le h0
      have hle2 : m₀ ≤ a := (mono_le 0 i m₀ a (Nat.zero_le _) hm₀ ha).1
      have hle3 : a ≤ b := back_le hba
      omega
  refine picked_up hR hl hn ?_ ?_ ?_ ?_
  · intro r a m hr ha hm
    obtain ⟨j, hj⟩ := exists_getElem?_of_mem hm
    exact latest_ij 0 j r a m (Nat.zero_le _) hr ha hj
  · intro i j r a m _ hij hr ha hm _
    exact latest_ij i j r a m (by omega) hr ha hm
  · intro i j s a m _ hij _ ha hm hno _
    exact absurd (mono j i a m hij ha hm).2 hno
  · intro m hm hmax
    obtain ⟨b, hb⟩ := getLast?_some_of_ne_nil hne_g
    have hbg : g[g.length - 1]? = some b := by rw [← getLast?_eq_getElem? hne_g]; exact hb
    have hbm : b ≤ m := hmax b (List.mem_of_getElem? hbg)
    obtain ⟨j, hj⟩ := exists_getElem?_of_mem hm
    have hjle : j ≤ g.length - 1 := by have := lt_of_getElem?_some hj; omega
    have hmb : m ≤ b := (mono_le j (g.length - 1) m b hjle hj hbg).1
    have heq : m = b := by omega
    rw [heq]
    obtain ⟨e, he⟩ := g_entry (g.length - 1) b hbg
    exact ⟨e, he, new b e hb he⟩
end Slick
