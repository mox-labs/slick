import Composition.Language
/-! Flows, and what the check says of them. `lake env lean Cases/language.lean` -/
open Slick
def sub : Flow := ⟨["draft"],["best"],["best"], .parallel "p" (.more (.use "r1" "Rev" [] [] .nil) (.more (.use "r2" "Rev" [] [] .nil) (.more (.use "r3" "Rev" [] [] .nil) .nil))) (.integrate "pick" .last ["review"] ["best"] .nil)⟩
def G : Catalog := ⟨[("Write",⟨["topic"],["draft"]⟩),("Rev",⟨["draft"],["review"]⟩),("Judge",⟨["review"],["verdict"]⟩)],[("Sub",sub),("Self",⟨["a"],["b"],[],.use "x" "Self" [] [] .nil⟩),
 ("A",⟨["a"],["a"],[],.use "x" "B" [] [] .nil⟩),("B",⟨["a"],["a"],[],.use "x" "A" [] [] .nil⟩)]⟩
def t (n : String) (f : Flow) := (n, (accepts G f).map (fun p => (p.code,p.step,p.names)), (read G f).picks.map (·.1))
def w (k : Steps) : Steps := .use "w" "Write" [] [] k
#eval t "whole" ⟨["topic"],["best"],[],w (.use "s" "Sub" [] [] .nil)⟩
#eval t "loop" ⟨["topic"],["fin"],["fin"],.loop "L" 3 (w .nil) (.integrate "i" .last ["draft"] ["fin"] .nil)⟩
#eval t "judge" ⟨["draft"],["verdict"],[],.parallel "p" (.more (.use "r" "Rev" [] [] .nil) .nil) (.integrate "i" (.command "Judge") [] [] .nil)⟩
#eval t "requires nothing" ⟨[],["fin"],["fin"],.integrate "i" .last [] ["fin"] .nil⟩
#eval t "two names" ⟨["a","b"],["fin"],["fin"],.integrate "i" .all ["a","b"] ["fin"] .nil⟩
#eval t "provides nothing" ⟨["a"],["a"],[],.integrate "i" .all ["a"] [] .nil⟩
#eval t "self" ⟨["a"],["b"],[],.use "x" "Self" [] [] .nil⟩
#eval t "circle" ⟨["a"],["a"],[],.use "x" "A" [] [] .nil⟩
#eval t "sees a branch" ⟨["topic"],["review"],[],.parallel "p" (.more (w .nil) (.more (.use "r" "Rev" [] [] .nil) .nil)) .nil⟩
#eval t "unknown" ⟨["a"],["a"],[],.use "x" "Nope" [] [] .nil⟩
#eval t "stated twice" ⟨["draft"],["best"],["c"],.use "x" "Sub" [] ["c"] .nil⟩
