/-! Model of `day7`, of `latest` and of the row rules in `import_file`, `stats`. A value is `none` for "missing", else a number
(equal numbers are equal here however they were typed). Not modelled: the checks on a single row, posts.csv, and the
rule that 0 may not follow a count. Those only refuse more files. -/

abbrev Reading := Int × Option Nat      -- days after publishing, value

def off (d : Int) : Nat := (d - 7).natAbs
def counts (x : Reading) : Bool := x.2.isSome && decide (5 ≤ x.1) && decide (x.1 ≤ 9)
/-- Nearer day 7, or as near and not earlier. -/
def beats (x y : Reading) : Prop := off x.1 < off y.1 ∨ (off x.1 = off y.1 ∧ y.1 ≤ x.1)
instance (x y) : Decidable (beats x y) := by unfold beats; infer_instance

def day7 : List Reading → Option Reading
  | [] => none
  | x :: rest => if counts x then
      match day7 rest with
      | none => some x
      | some y => if beats x y then some x else some y
    else day7 rest

/-- The answer is a real numeric reading from days 5 to 9, and none is nearer; of two as near, it is the later. -/
theorem day7_best (l : List Reading) : ∀ r, day7 l = some r →
    r ∈ l ∧ counts r = true ∧ ∀ x ∈ l, counts x = true → beats r x := by
  induction l with
  | nil => intro r h; simp [day7] at h
  | cons x t ih =>
    intro r h
    simp only [day7] at h
    split at h
    · rename_i cx
      split at h
      · rename_i n
        simp at h; subst h
        refine ⟨by simp, cx, ?_⟩
        intro z hz cz
        rcases List.mem_cons.1 hz with rfl | hz
        · exact .inr ⟨rfl, Int.le_refl _⟩
        · exfalso
          have : ∀ l : List Reading, day7 l = none → ∀ z ∈ l, counts z = true → False := by
            intro l
            induction l with
            | nil => intro _ z hz; simp at hz
            | cons w u ih2 =>
              intro h z hz cz
              simp only [day7] at h
              split at h
              · split at h
                · simp at h
                · split at h <;> simp at h
              · rename_i nw
                rcases List.mem_cons.1 hz with rfl | hz
                · exact nw cz
                · exact ih2 h z hz cz
          exact this t n z hz cz
      · rename_i y hy
        obtain ⟨m, cy, b⟩ := ih y hy
        split at h <;> (simp at h; subst h)
        · rename_i xy
          refine ⟨by simp, cx, ?_⟩
          intro z hz cz
          rcases List.mem_cons.1 hz with rfl | hz
          · exact .inr ⟨rfl, Int.le_refl _⟩
          · have := b z hz cz; unfold beats at *; omega
        · rename_i xy
          refine ⟨List.mem_cons_of_mem _ m, cy, ?_⟩
          intro z hz cz
          rcases List.mem_cons.1 hz with rfl | hz
          · unfold beats at *; omega
          · exact b z hz cz
    · rename_i nx
      obtain ⟨m, cy, b⟩ := ih r h
      refine ⟨List.mem_cons_of_mem _ m, cy, ?_⟩
      intro z hz cz
      rcases List.mem_cons.1 hz with rfl | hz
      · exact absurd cz nx
      · exact b z hz cz

/-- It answers whenever there is something to answer with. -/
theorem day7_answers (l : List Reading) (x) (h : x ∈ l) (c : counts x = true) : (day7 l).isSome := by
  induction l with
  | nil => simp at h
  | cons y t ih =>
    simp only [day7]
    split
    · split
      · rfl
      · split <;> rfl
    · rename_i ny
      rcases List.mem_cons.1 h with rfl | h
      · exact absurd c ny
      · exact ih h

/-- One number per day: two numeric readings of the same day are the same number. `stats` refuses a data file
where this fails, and an accepted import keeps it (`import_safe`). -/
def Agree (l : List Reading) : Prop :=
  ∀ x ∈ l, ∀ y ∈ l, x.1 = y.1 → x.2.isSome = true → y.2.isSome = true → x.2 = y.2

/-- The order of the rows does not matter: two files holding the same readings give the same day-7 number. -/
theorem day7_order (l₁ l₂ : List Reading) (same : ∀ x, x ∈ l₁ ↔ x ∈ l₂) (one : Agree l₁) : day7 l₁ = day7 l₂ := by
  cases h1 : day7 l₁ with
  | none =>
    cases h2 : day7 l₂ with
    | none => rfl
    | some r =>
      obtain ⟨m, c, _⟩ := day7_best _ _ h2
      have := day7_answers l₁ r ((same r).2 m) c
      simp [h1] at this
  | some r1 =>
    obtain ⟨m1, c1, b1⟩ := day7_best _ _ h1
    cases h2 : day7 l₂ with
    | none =>
      have := day7_answers l₂ r1 ((same r1).1 m1) c1
      simp [h2] at this
    | some r2 =>
      obtain ⟨m2, c2, b2⟩ := day7_best _ _ h2
      have a := b1 r2 ((same r2).2 m2) c2
      have b := b2 r1 ((same r1).1 m1) c1
      have d : r1.1 = r2.1 := by unfold beats at a b; omega
      have s1 : r1.2.isSome = true := by simp [counts] at c1; exact c1.1.1
      have s2 : r2.2.isSome = true := by simp [counts] at c2; exact c2.1.1
      exact congrArg some (Prod.ext d (one r1 m1 r2 ((same r2).2 m2) d s1 s2))

/-! ## Latest number and the one before it (`latest` in `stats`) -/

/-- `x` is not older than `y`, and on the same day a number is not passed over for "missing". -/
def newer (x y : Reading) : Prop := y.1 < x.1 ∨ (y.1 = x.1 ∧ (y.2.isSome = true → x.2.isSome = true))
instance (x y) : Decidable (newer x y) := by unfold newer; infer_instance

def latest : List Reading → Option Reading
  | [] => none
  | x :: rest => match latest rest with
    | none => some x
    | some y => if newer x y then some x else some y

/-- The reading the change is measured from: the latest one of an earlier day. -/
def previous (l : List Reading) : Option Reading :=
  (latest l).bind fun r => latest (l.filter fun x => decide (x.1 < r.1))

theorem newer_refl (x : Reading) : newer x x := .inr ⟨rfl, id⟩
theorem newer_total {x y : Reading} (h : ¬ newer x y) : newer y x := by
  unfold newer at *
  cases hx : x.2.isSome <;> cases hy : y.2.isSome <;> simp [hx, hy] at h ⊢ <;> omega
theorem newer_trans {x y z : Reading} (a : newer x y) (b : newer y z) : newer x z := by
  unfold newer at *
  cases hx : x.2.isSome <;> cases hy : y.2.isSome <;> cases hz : z.2.isSome <;> simp [hx, hy, hz] at a b ⊢ <;> omega

theorem latest_none {l : List Reading} (h : latest l = none) : l = [] := by
  cases l with
  | nil => rfl
  | cons x t =>
    simp only [latest] at h
    split at h
    · simp at h
    · split at h <;> simp at h

/-- The latest reading is a real row, no row is of a later day, and if its day has a number it is a number. -/
theorem latest_best (l : List Reading) : ∀ r, latest l = some r → r ∈ l ∧ ∀ x ∈ l, newer r x := by
  induction l with
  | nil => intro r h; simp [latest] at h
  | cons x t ih =>
    intro r h
    simp only [latest] at h
    split at h
    · rename_i n
      have e := latest_none n
      subst e
      simp at h; subst h
      exact ⟨by simp, fun z hz => by simp at hz; subst hz; exact newer_refl _⟩
    · rename_i y hy
      obtain ⟨m, b⟩ := ih y hy
      split at h <;> (simp at h; subst h)
      · rename_i xy
        refine ⟨by simp, ?_⟩
        intro z hz
        rcases List.mem_cons.1 hz with rfl | hz
        · exact newer_refl _
        · exact newer_trans xy (b z hz)
      · rename_i xy
        refine ⟨List.mem_cons_of_mem _ m, ?_⟩
        intro z hz
        rcases List.mem_cons.1 hz with rfl | hz
        · exact newer_total xy
        · exact b z hz

/-- The order of the rows does not matter for the latest number. -/
theorem latest_order (l₁ l₂ : List Reading) (same : ∀ x, x ∈ l₁ ↔ x ∈ l₂) (one : Agree l₁) : latest l₁ = latest l₂ := by
  cases h1 : latest l₁ with
  | none =>
    have e := latest_none h1
    subst e
    cases h2 : latest l₂ with
    | none => rfl
    | some r => have := (same r).2 (latest_best _ _ h2).1; simp at this
  | some r1 =>
    obtain ⟨m1, b1⟩ := latest_best _ _ h1
    cases h2 : latest l₂ with
    | none =>
      have e := latest_none h2
      subst e
      have := (same r1).1 m1; simp at this
    | some r2 =>
      obtain ⟨m2, b2⟩ := latest_best _ _ h2
      have a := b1 r2 ((same r2).2 m2)
      have b := b2 r1 ((same r1).1 m1)
      have d : r1.1 = r2.1 := by unfold newer at a b; omega
      have s : r1.2.isSome = r2.2.isSome := by
        unfold newer at a b
        cases hx : r1.2.isSome <;> cases hy : r2.2.isSome <;> simp [hx, hy] at a b ⊢ <;> omega
      refine congrArg some (Prod.ext d ?_)
      cases v1 : r1.2 with
      | none => cases v2 : r2.2 with
        | none => rfl
        | some _ => simp [v1, v2] at s
      | some _ =>
        rw [← v1]
        exact one r1 m1 r2 ((same r2).2 m2) d (by simp [v1]) (by rw [← s]; simp [v1])

/-- Nor for the number the change is measured from. So the change shown does not depend on the order of the rows. -/
theorem previous_order (l₁ l₂ : List Reading) (same : ∀ x, x ∈ l₁ ↔ x ∈ l₂) (one : Agree l₁) : previous l₁ = previous l₂ := by
  unfold previous
  rw [latest_order l₁ l₂ same one]
  cases latest l₂ with
  | none => rfl
  | some r =>
    simp only [Option.bind]
    apply latest_order
    · intro x; simp [List.mem_filter, same x]
    · intro x hx y hy
      exact one x (List.mem_filter.1 hx).1 y (List.mem_filter.1 hy).1

/-- What the two answers are, without reference to any order: the previous reading is of an earlier day than the
latest, and no row lies between them (nor is a number of its own day passed over). -/
theorem previous_best (l : List Reading) (r p : Reading) (h : latest l = some r) (hp : previous l = some p) :
    p ∈ l ∧ p.1 < r.1 ∧ ∀ x ∈ l, x.1 < r.1 → newer p x := by
  unfold previous at hp
  simp only [h, Option.bind] at hp
  obtain ⟨m, b⟩ := latest_best _ _ hp
  have := List.mem_filter.1 m
  refine ⟨this.1, by simpa using this.2, ?_⟩
  intro x hx lt
  exact b x (List.mem_filter.2 ⟨hx, by simpa using lt⟩)

/-! ## Import -/

structure Row where
  key : Nat               -- date, post and metric together
  value : Option Nat
deriving DecidableEq

def clash (t : List Row) (r : Row) : Bool := t.any fun o => o.key == r.key && o.value.isSome

/-- `none` means the whole file is refused and nothing is written. -/
def imp (t : List Row) : List Row → Option (List Row)
  | [] => some t
  | r :: rest => if r ∈ t then imp t rest else if clash t r then none else imp (t ++ [r]) rest

def OneNumber (t : List Row) : Prop := t.Pairwise fun a b => a.key = b.key → a.value = none ∨ b.value = none

theorem again (u : List Row) (rs : List Row) (h : ∀ r ∈ rs, r ∈ u) : imp u rs = some u := by
  induction rs with
  | nil => rfl
  | cons r t ih => simp only [imp, h r (by simp), ite_true]; exact ih fun x hx => h x (by simp [hx])

theorem imp_ok (rs : List Row) : ∀ t u, imp t rs = some u →
    (∃ new, u = t ++ new ∧ ∀ r ∈ new, r ∈ rs) ∧ (∀ r ∈ rs, r ∈ u) ∧ (OneNumber t → OneNumber u) := by
  induction rs with
  | nil => intro t u h; simp [imp] at h; subst h; exact ⟨⟨[], by simp⟩, by simp, id⟩
  | cons r rest ih =>
    intro t u h
    simp only [imp] at h
    split at h
    · rename_i m
      obtain ⟨⟨new, e, n⟩, a, o⟩ := ih t u h
      refine ⟨⟨new, e, fun x hx => List.mem_cons_of_mem _ (n x hx)⟩, ?_, o⟩
      intro x hx
      rcases List.mem_cons.1 hx with rfl | hx
      · rw [e]; exact List.mem_append_left _ m
      · exact a x hx
    · split at h
      · simp at h
      · rename_i c
        obtain ⟨⟨new, e, n⟩, a, o⟩ := ih _ u h
        refine ⟨⟨r :: new, by simp [e], ?_⟩, ?_, ?_⟩
        · intro x hx
          rcases List.mem_cons.1 hx with rfl | hx
          · simp
          · exact List.mem_cons_of_mem _ (n x hx)
        · intro x hx
          rcases List.mem_cons.1 hx with rfl | hx
          · rw [e]; simp
          · exact a x hx
        · intro ot
          apply o
          unfold OneNumber
          rw [List.pairwise_append]
          refine ⟨ot, by simp, ?_⟩
          intro x hx y hy k
          simp at hy; subst hy
          left
          cases v : x.value with
          | none => rfl
          | some _ =>
            exfalso; apply c
            simp only [clash, List.any_eq_true]
            exact ⟨x, hx, by simp [k, v]⟩

/-- An accepted import only adds rows after the old ones, adds nothing that was not in the file, leaves out nothing,
never leaves two numbers for one thing, and does nothing the second time. -/
theorem import_safe {t rs u : List Row} (h : imp t rs = some u) :
    (∃ new, u = t ++ new ∧ ∀ r ∈ new, r ∈ rs) ∧ (∀ r ∈ rs, r ∈ u) ∧ (OneNumber t → OneNumber u) ∧ imp u rs = some u := by
  obtain ⟨a, b, c⟩ := imp_ok rs t u h
  exact ⟨a, b, c, again u rs b⟩

#print axioms day7_best
#print axioms day7_answers
#print axioms import_safe
#print axioms day7_order
#print axioms latest_best
#print axioms latest_order
#print axioms previous_order
#print axioms previous_best

def pairs : List String → List (Nat × Option Nat)
  | a :: b :: r => (a.toNat!, b.toNat?) :: pairs r
  | _ => []

def shown : Option Reading → String
  | none => "none"
  | some (d, v) => s!"{d} {match v with | none => "-" | some v => toString v}"

/-- "d" then day value pairs; "l" the same, for the latest number and the one before; "i" then old key value pairs,
"/" and the file's. A value of - is missing. -/
def main : IO Unit := do
  for line in (← (← IO.getStdin).readToEnd).splitOn "\n" do
    match (line.splitOn " ").filter (· ≠ "") with
    | "d" :: xs => match day7 ((pairs xs).map fun (d, v) => ((d : Int), v)) with
      | none => IO.println "= none"
      | some (d, v) => IO.println s!"= {d} {v.getD 0}"
    | "l" :: xs =>
      let l := (pairs xs).map fun (d, v) => ((d : Int), v)
      IO.println s!"= {shown (latest l)} / {shown (previous l)}"
    | "i" :: xs =>
      let rows := fun l => (pairs l).map fun (k, v) => Row.mk k v
      match imp (rows (xs.takeWhile (· ≠ "/"))) (rows (xs.dropWhile (· ≠ "/")).tail) with
      | none => IO.println "= refused"
      | some u => IO.println ("= " ++ " ".intercalate (u.map fun r => s!"{r.key} {match r.value with | none => "-" | some v => toString v}"))
    | _ => pure ()
