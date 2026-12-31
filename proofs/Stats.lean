/-! Model of `day7` and of the row rules in `import_file`, `stats`. A value is `none` for "missing", else a number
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

def pairs : List String → List (Nat × Option Nat)
  | a :: b :: r => (a.toNat!, b.toNat?) :: pairs r
  | _ => []

/-- "d" then day value pairs; "i" then old key value pairs, "/" and the file's. A value of - is missing. -/
def main : IO Unit := do
  for line in (← (← IO.getStdin).readToEnd).splitOn "\n" do
    match (line.splitOn " ").filter (· ≠ "") with
    | "d" :: xs => match day7 ((pairs xs).map fun (d, v) => ((d : Int), v)) with
      | none => IO.println "= none"
      | some (d, v) => IO.println s!"= {d} {v.getD 0}"
    | "i" :: xs =>
      let rows := fun l => (pairs l).map fun (k, v) => Row.mk k v
      match imp (rows (xs.takeWhile (· ≠ "/"))) (rows (xs.dropWhile (· ≠ "/")).tail) with
      | none => IO.println "= refused"
      | some u => IO.println ("= " ++ " ".intercalate (u.map fun r => s!"{r.key} {match r.value with | none => "-" | some v => toString v}"))
    | _ => pure ()
